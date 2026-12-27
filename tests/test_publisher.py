#!/usr/bin/env python3
"""Tests for substack_publisher_script.sh.

    python3 tests/test_publisher.py

Needs what the script needs (/bin/bash, Python 3 with markdown) and openssl. The
script runs from a temporary folder with a made-up config, and sends to a small
mail server in this file, on this computer. Your own .substack-config is never
read. Python is set up here to refuse any connection that isn't to this
computer, so no mail can leave it. PUBLISHER=/some/script tests another copy.
"""
import base64
import email
import email.policy
import os
import re
import shutil
import socket
import ssl
import stat
import subprocess
import tempfile
import threading
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = Path(os.environ.get("PUBLISHER", ROOT / "substack_publisher_script.sh")).resolve()
PASSWORD = "it's-$HOME-`id`-\"made up\""
CONFIG = {
    "SUBSTACK_EMAIL": "example@substack.invalid", "FROM_EMAIL": "kim@example.invalid", "SMTP_SERVER": "localhost",
    "SMTP_PORT": "", "SMTP_USER": "kim", "SMTP_PASSWORD": PASSWORD, "PUBLISH_IMMEDIATELY": "false",
}
# Loaded by every Python the script starts.
GUARD = """import sys
def guard(event, args):
    if event == "socket.connect" and args[1][0] not in ("127.0.0.1", "::1"):
        raise SystemExit("TEST GUARD: a connection to " + str(args[1][0]))
    if event == "socket.getaddrinfo" and args[0] not in ("localhost", "127.0.0.1", "::1", "nowhere.invalid"):
        raise SystemExit("TEST GUARD: a look-up of " + str(args[0]))
sys.addaudithook(guard)
"""


class MailServer:
    """Takes mail on localhost. `fault` says what goes wrong."""

    def __init__(self, cert, fault=None):
        self.fault, self.mails, self.logins, self.plain_text = fault, [], [], b""
        self.tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        self.tls.load_cert_chain(cert)
        self.socket = socket.create_server(("127.0.0.1", 0))
        self.port = self.socket.getsockname()[1]
        threading.Thread(target=self.serve, daemon=True).start()

    def serve(self):
        while True:
            try:
                conn, _ = self.socket.accept()
            except OSError:
                return
            try:
                self.talk(conn)
            except OSError:
                pass
            finally:
                conn.close()

    def talk(self, conn, secure=False):
        f = conn.makefile("rwb")

        def say(text):
            f.write(text.encode() + b"\r\n")
            f.flush()

        if self.fault == "hangs up at once" and not secure:
            return
        if not secure:
            say("220 stand-in")
        while line := f.readline():
            if not secure:
                self.plain_text += line
            word = line.split()[0].upper() if line.split() else b""
            if word == b"EHLO":
                say("250-stand-in\r\n250 AUTH PLAIN" if secure else "250 stand-in" if self.fault == "no TLS" else "250-stand-in\r\n250 STARTTLS")
            elif word == b"STARTTLS":
                say("220 go on")
                with self.tls.wrap_socket(conn, server_side=True) as private:
                    self.talk(private, secure=True)
                return
            elif word == b"AUTH":
                _, user, password = base64.b64decode(line.split()[2]).decode().split("\0")
                self.logins.append((user, password))
                say("235 welcome" if password == PASSWORD else f"535 not with {password}")
            elif word == b"RCPT" and self.fault == "refuses the address":
                say("550 no such person")
            elif word == b"DATA":
                if self.fault == "hangs up at the email":
                    return
                say("354 send it")
                data = b""
                while (part := f.readline()) not in (b".\r\n", b""):
                    data += part[1:] if part.startswith(b".") else part
                self.mails.append(email.message_from_bytes(data, policy=email.policy.default))
                say("250 taken")
                if self.fault == "hangs up after the email":
                    return
            elif word == b"QUIT":
                say("221 bye")
                return
            else:
                say("250 fine")

    def close(self):
        try:
            self.socket.shutdown(socket.SHUT_RDWR)  # wakes the thread that waits in accept()
        except OSError:
            pass
        self.socket.close()


class Publisher(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.shared = tempfile.TemporaryDirectory(prefix="publisher-cert-")
        cls.addClassCleanup(cls.shared.cleanup)
        cls.cert = Path(cls.shared.name) / "cert.pem"
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=localhost",
                        "-addext", "subjectAltName=DNS:localhost", "-keyout", cls.cert, "-out", str(cls.cert) + ".crt"], check=True, capture_output=True)
        with open(cls.cert, "a") as f:
            f.write(Path(str(cls.cert) + ".crt").read_text())

    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="publisher-test-")
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name).resolve()
        self.log = self.dir / "publish.log"
        self.config = self.dir / ".substack-config"
        shutil.copy(SCRIPT, self.dir / "publish.sh")
        (self.dir / "python").mkdir()
        (self.dir / "python/sitecustomize.py").write_text(GUARD)
        self.server = None
        self.serve()
        self.configure()

    def serve(self, fault=None):
        if self.server:
            self.server.close()
        self.server = MailServer(self.cert, fault)
        self.addCleanup(self.server.close)

    def configure(self, **changes):
        values = {**CONFIG, "SMTP_PORT": str(self.server.port), **changes}
        if values["SMTP_SERVER"] not in ("localhost", "nowhere.invalid", None):
            raise SystemExit("These tests only use a mail server on localhost.")
        # Single quotes, as the config file asks for with such a password.
        self.config.write_text("".join(f"{k}='{v}'\n".replace("it's", "it'\\''s") for k, v in values.items() if v is not None))

    def post(self, text="# A title\n\nWords.\n", name="post.md"):
        (self.dir / name).write_bytes(text if isinstance(text, bytes) else text.encode())
        return name

    def run_script(self, *args, code=0, **env):
        r = subprocess.run(["/bin/bash", "./publish.sh", *args], cwd=self.dir, capture_output=True, timeout=100, stdin=subprocess.DEVNULL,
                           env={"PATH": os.environ["PATH"], "HOME": str(self.dir), "LANG": "C.UTF-8", "PYTHONDONTWRITEBYTECODE": "1",
                                "PYTHONPATH": str(self.dir / "python"), "SSL_CERT_FILE": str(self.cert), **env})
        out = (r.stdout + r.stderr).decode()
        self.assertNotIn("TEST GUARD", out)
        self.assertNotIn(PASSWORD, out)
        self.assertNotIn("Traceback", out)
        self.assertEqual(r.returncode, code, out)
        return out

    def sent(self, *args, title, name=None):
        """Publishes a post and returns its HTML, after checking the mail and the log."""
        before = len(self.server.mails)
        self.run_script(*args)
        self.assertEqual(len(self.server.mails), before + 1)
        mail = self.server.mails[-1]
        self.assertEqual((mail["Subject"], mail["From"], mail["To"]), (title, CONFIG["FROM_EMAIL"], CONFIG["SUBSTACK_EMAIL"]))
        self.assertEqual(mail.get_content_type(), "text/html")
        lines = self.log.read_text().splitlines()
        self.assertEqual(len(lines), before + 1)
        self.assertRegex(lines[-1], r"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\t")
        self.assertEqual(lines[-1].split("\t")[1:], [name or args[-1], title])
        return mail.get_content()

    def assertFails(self, *said, args=("post.md",), **env):
        out = self.run_script(*args, code=1, **env)
        for text in said:
            self.assertIn(text, out)
        self.assertFalse(self.log.exists(), "a failure was logged as published")
        self.assertEqual(self.server.mails, [])
        return out


class Sending(Publisher):
    def test_a_plain_post(self):
        html = self.sent(self.post(), title="A title")
        self.assertIn("<p>Words.</p>", html)
        self.assertNotIn("publish:now", html)
        self.assertEqual(self.server.logins, [("kim", PASSWORD)])

    def test_awkward_titles(self):
        for title in ("Don't Wait", 'Say "hello"', "Run `id` and $(id)", "$HOME costs $5", "Café, naïve, 日本 ✓", "Back\\slash \\n \\033[0m", "'); import os; os.abort() #x",
                      "'''", "EOF", "%s %d {title}", "A long one, " * 20 + "done"):
            with self.subTest(title):
                self.assertIn("<p>Words.</p>", self.sent(self.post(f"# {title}\n\nWords.\n"), title=title))

    def test_awkward_file_names(self):
        for name in ("don't wait.md", 'say "hi".md', "`id`.md", "$(id) $HOME.md", "café 日本.md", "a\\nb.md", "'); abort() #.md"):
            with self.subTest(name):
                self.sent(self.post(name=name), title="A title")

    def test_a_file_name_that_looks_like_an_option(self):
        self.sent(self.post("No title.\n", name="-n.md"), title="-n", name="./-n.md")

    def test_a_post_with_no_title_goes_by_its_file_name(self):
        self.sent(self.post("Only words.\n", name="don't wait.md"), title="don't wait")
        self.sent(self.post("", name="empty.md"), title="empty")

    def test_which_line_is_the_title(self):
        for text, title in {
            "## Not this\n\n# This\n": "This",
            "```bash\n# a comment\n```\n\n# This\n": "This",
            "~~~~\n```\n# a comment\n~~~\n~~~~\n# This\n": "This",
            "````\n```\n# a comment\n```\n````\n# This\n": "This",
            "    # indented code\n\n# This\n": "This",
            "#hashtag\n\n#\n\n# This\n": "This",
            "# This\n# Not this\n": "This",
            "\ufeff# This  \r\n\r\nWords.\r\n": "This",
            "# This ##\n": "This",
            "# C#\n": "C#",
            "#\tThis\tone\n": "This one",
            "```\n# only a comment\n```\n": "post",
        }.items():
            with self.subTest(text):
                self.sent(self.post(text), title=title)

    def test_tables_and_code(self):
        html = self.sent(self.post("# T\n\n| a | b |\n|---|---|\n| 1 | don't |\n\n```python\nprint('$HOME', \"\\n\")\n```\n\nA **bold** `x`.\n.\n"), title="T")
        for part in ("<table>", "<td>don't</td>", "print('$HOME', &quot;\\n&quot;)", "<strong>bold</strong>", "<code>x</code>"):
            self.assertIn(part, html)

    def test_the_posts_in_the_repo(self):
        for post in sorted(ROOT.glob("test-post*.md")):
            with self.subTest(post.name):
                self.sent(self.post(post.read_bytes(), name=post.name), title=post.read_text().splitlines()[0][2:])

    def test_publish_now_only_when_exactly_true(self):
        for value, now in {"true": True, "false": False, "True": False, "yes": False, "1": False, " true": False, "": False, None: False}.items():
            with self.subTest(value):
                self.configure(PUBLISH_IMMEDIATELY=value)
                self.assertEqual("publish:now" in self.sent(self.post(), title="A title"), now)
                self.assertIn("publish immediately" if now else "draft", self.run_script("--dry-run", "post.md"))

    def test_a_hang_up_after_the_email_was_taken_is_a_success(self):
        self.serve("hangs up after the email")
        self.configure()
        self.sent(self.post(), title="A title")

    def test_the_password_is_in_no_command_line_or_environment(self):
        seen = self.dir / "seen"
        (self.dir / "bin").mkdir()
        for tool in ("python3", "awk", "basename", "date", "head", "sed", "cat"):
            wrapper = self.dir / "bin" / tool
            wrapper.write_text(f'#!/bin/bash\n{{ printf "%s\\n" "$@"; env; }} >> "{seen}"\nexec "{shutil.which(tool)}" "$@"\n')
            wrapper.chmod(0o755)
        self.post()
        self.run_script("post.md", PATH=f"{self.dir / 'bin'}:{os.environ['PATH']}")
        self.assertEqual(len(self.server.mails), 1)
        self.assertIn("smtplib", seen.read_text())
        self.assertNotIn(PASSWORD, seen.read_text())

    def test_a_markdown_file_of_the_authors_is_not_run(self):
        self.post()
        for name in ("markdown.py", "smtplib.py"):
            (self.dir / name).write_text("raise SystemExit('ran the wrong file')\n")
        self.sent("post.md", title="A title")


class Failures(Publisher):
    def setUp(self):
        super().setUp()
        self.post()

    def test_a_wrong_password(self):
        self.configure(SMTP_PASSWORD="wrong-and-secret")
        out = self.assertFails("refused the user name or password", "Failed to publish")
        self.assertNotIn("wrong-and-secret", out)

    def test_no_connection(self):
        self.server.close()
        self.assertFails("No connection to localhost", "Failed to publish")

    def test_a_server_that_does_not_exist(self):
        self.configure(SMTP_SERVER="nowhere.invalid")
        self.assertFails("nowhere.invalid can't be found", "Failed to publish")

    def test_a_server_that_goes_wrong(self):
        for fault, said in {"hangs up at once": "closed the connection", "hangs up at the email": "closed the connection",
                            "refuses the address": "refused the email", "no TLS": "can't be used on port"}.items():
            with self.subTest(fault):
                self.serve(fault)
                self.configure()
                self.assertFails(said, "Failed to publish")

    def test_a_server_that_cannot_prove_who_it_is_gets_no_password(self):
        self.assertFails("couldn't prove who it is", SSL_CERT_FILE="/dev/null", SSL_CERT_DIR="/nonexistent")
        self.assertEqual(self.server.logins, [])

    def test_the_password_never_goes_unencrypted(self):
        self.run_script("post.md")
        self.assertNotIn(b"AUTH", self.server.plain_text)

    def test_no_markdown_package(self):
        (self.dir / "python/markdown.py").write_text("raise ImportError('none')\n")
        self.assertFails('"markdown" isn\'t installed', "pip install markdown")

    def test_a_post_that_is_not_utf8(self):
        self.post(b"# T\n\ncaf\xe9\n")
        self.assertFails("isn't UTF-8")

    def test_no_such_file_or_too_many(self):
        self.assertFails("'don't.md' not found", args=("don't.md",))
        self.assertFails("Usage", args=())
        self.assertFails("One article at a time", args=("post.md", "post.md"))

    def test_an_incomplete_config(self):
        for name in CONFIG:
            if name != "PUBLISH_IMMEDIATELY":
                with self.subTest(name):
                    self.configure(**{name: None})
                    # One left over in the environment doesn't stand in for it.
                    self.assertFails(f"{name} isn't set", **{name: "left over"})
        self.configure(SMTP_PORT="mail")
        self.assertFails("SMTP_PORT")
        self.configure(SUBSTACK_EMAIL="your-publication@substack.com")
        self.assertFails("configure your Substack email")


class Rest(Publisher):
    def test_a_dry_run_sends_and_writes_nothing(self):
        title = "Don't \"run\" $(id) `id` \\n é"
        self.post(f"# {title}\n\none\ntwo\nthree\nfour\n")
        before = sorted(p.name for p in self.dir.iterdir())
        out = self.run_script("--dry-run", "post.md")
        self.assertIn(f"Subject:  {title}\n", out)
        self.assertIn("  three\n", out)
        self.assertNotIn("four", out)
        self.assertEqual((self.server.mails, self.server.plain_text), ([], b""))
        self.assertEqual(sorted(p.name for p in self.dir.iterdir()), before)

    def test_the_new_config_is_for_its_owner_only(self):
        self.config.unlink()
        self.post()
        subprocess.run(["chmod", "755", self.dir], check=True)
        self.assertIn("please edit it", self.run_script("post.md", code=1))
        self.assertEqual(stat.S_IMODE(self.config.stat().st_mode), 0o600)
        self.assertIn("configure your Substack email", self.run_script("post.md", code=1))
        self.assertEqual(self.server.plain_text, b"")

    def test_git_ignores_the_config_and_the_log(self):
        ignored = (ROOT / ".gitignore").read_text().splitlines()
        self.assertIn(".substack-config", ignored)
        self.assertIn("publish.log", ignored)
        tracked = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True).stdout.splitlines()
        self.assertNotIn(".substack-config", tracked)

    def test_the_readme_has_the_same_settings(self):
        names = lambda text: re.findall(r"^\s*([A-Z_]+)=", text, re.M)
        self.assertEqual(names((ROOT / "README.md").read_text()), list(CONFIG))


if __name__ == "__main__":
    unittest.main()

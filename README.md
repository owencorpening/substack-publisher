# Substack Publisher

Publish any markdown file to Substack from the command line or VS Code — no browser required.

Sends your post as an HTML email to Substack's email-to-draft address. Substack creates a draft (or publishes immediately) and you're done.

---

## Requirements

- Bash 3.2 or later. The tests run on Linux. On a Mac, 25 of the 26 passed on 2026-12-27; the bug behind the other one is fixed, but not yet run on a Mac
- Python 3 with the `markdown` package (`python3 -m pip install markdown`, or `sudo apt install python3-markdown` on Debian and Ubuntu)
- A Gmail account with an [App Password](https://myaccount.google.com/apppasswords) (2FA must be enabled)
- Substack's publish-via-email address (Settings → Import → Email)

---

## Setup

1. Clone or download this repo anywhere on your machine.

2. Make the script executable:

   ```bash
   chmod +x substack_publisher_script.sh
   ```

3. Run it once to generate the config file:

   ```bash
   ./substack_publisher_script.sh some-post.md
   ```

4. Edit `.substack-config` (created next to the script, readable only by you):

   ```bash
   SUBSTACK_EMAIL="yourpublication@substack.com"   # from Substack settings
   FROM_EMAIL="you@gmail.com"
   SMTP_SERVER="smtp.gmail.com"
   SMTP_PORT="587"
   SMTP_USER="you@gmail.com"
   SMTP_PASSWORD="your-app-password"               # Gmail App Password, not your login password
   PUBLISH_IMMEDIATELY="false"                     # "true" to skip drafts; anything else is a draft
   ```

   If a value has a `$`, a backtick, a backslash or a `"` in it, use single quotes: `'pa$$word'`.

5. Keep `.substack-config` out of version control. This repo's `.gitignore` covers it; if you copy the script into another repo, add it there:

   ```bash
   echo ".substack-config" >> .gitignore
   ```

---

## Usage

**From the terminal** (works on any `.md` file, anywhere):
```bash
/path/to/substack_publisher_script.sh my-post.md
```

**Dry run** — preview what would be sent without sending:
```bash
/path/to/substack_publisher_script.sh --dry-run my-post.md
```

**From VS Code** — open any `.md` file, then:
`Ctrl+Shift+P` → `Tasks: Run Task` → `Publish to Substack`

> The VS Code task uses the file currently open in the editor. The `.vscode/tasks.json` in this repo assumes the script lives in the workspace root — adjust the path if you move it.

---

## Post format

Your markdown file should start with a `# Title` heading — that becomes the email subject and post title. It can have quotes, apostrophes and any other character in it. With no `# ` heading, the file's name is the title. Everything else is standard markdown (tables, code blocks, bold, links, etc.).

```markdown
# My Post Title

Content goes here...
```

---

## If it fails

It says why, exits with an error and adds nothing to `publish.log`. The password is only sent over an encrypted connection, to a server whose certificate is valid, and is never shown.

---

## Tests

```bash
python3 tests/test_publisher.py
```

They use a stand-in mail server on your own computer and a made-up config, so nothing is sent and your `.substack-config` isn't read. They need `openssl` and the `markdown` package.

GitHub runs them on Linux for every pull request and every push to `main`, with Python 3.11 and 3.15, and checks the script with [ShellCheck](https://www.shellcheck.net). To run them on a Mac too: Actions → Tests → Run workflow.

---

## Files

| File | Purpose |
| ---- | ------- |
| `substack_publisher_script.sh` | The publisher script |
| `.substack-config` | Your credentials — **never commit this** |
| `.vscode/tasks.json` | VS Code command palette integration |
| `tests/test_publisher.py` | The tests |
| `.github/workflows/tests.yml` | Runs the tests on GitHub |
| `publish.log` | Tab-separated publish history (timestamp, file, title) |

#!/bin/bash

# Substack Email Publisher
# Usage: ./substack_publisher_script.sh [--dry-run] article.md
# Tests: python3 tests/test_publisher.py

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/.substack-config"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# say <color> <text>: the text is printed as it is, whatever is in it.
say() { printf '%b%s%b\n' "$1" "$2" "$NC"; }
fail() { say "$RED" "$1" >&2; exit 1; }

# Parse arguments
DRY_RUN=false
ARTICLE_FILE=""
for arg in "$@"; do
    if [ "$arg" = "--dry-run" ]; then
        DRY_RUN=true
    elif [ -n "$ARTICLE_FILE" ]; then
        fail "Error: One article at a time, please. (A file name with spaces needs quotes.)"
    else
        ARTICLE_FILE="$arg"
    fi
done

# Check if article file exists
[ -n "$ARTICLE_FILE" ] || fail "Usage: $0 [--dry-run] article.md"
[ -f "$ARTICLE_FILE" ] || fail "Error: Article file '$ARTICLE_FILE' not found"
[ -r "$ARTICLE_FILE" ] || fail "Error: Article file '$ARTICLE_FILE' can't be read"
# A name that starts with a dash would be taken for an option below.
case "$ARTICLE_FILE" in -*) ARTICLE_FILE="./$ARTICLE_FILE" ;; esac

# Check for configuration file
if [ ! -f "$CONFIG_FILE" ]; then
    say "$YELLOW" "Configuration file not found. Creating $CONFIG_FILE..."
    # It will hold a password: readable by its owner only, from the start.
    (umask 077 && cat > "$CONFIG_FILE" << 'EOF'
# Substack Email Publishing Configuration
# Replace these values with your actual details.
# If a value has a $, a backtick, a backslash or a " in it, use single quotes: 'pa$$word'

SUBSTACK_EMAIL="your-publication@substack.com"
FROM_EMAIL="your-email@gmail.com"
SMTP_SERVER="smtp.gmail.com"
SMTP_PORT="587"
SMTP_USER="your-email@gmail.com"
SMTP_PASSWORD="your-app-password"

# Optional: Set to "true" to publish immediately, "false" for draft
PUBLISH_IMMEDIATELY="false"
EOF
    )
    say "$GREEN" "Created $CONFIG_FILE - please edit it with your details"
    exit 1
fi

# Load configuration
unset SUBSTACK_EMAIL FROM_EMAIL SMTP_SERVER SMTP_PORT SMTP_USER SMTP_PASSWORD PUBLISH_IMMEDIATELY
# shellcheck source=/dev/null  # The user's own file, made on their computer: there is none here to check.
source "$CONFIG_FILE"

# Validate configuration
if [[ "$SUBSTACK_EMAIL" == *"your-publication"* ]]; then
    fail "Error: Please configure your Substack email in $CONFIG_FILE"
fi
for name in SUBSTACK_EMAIL FROM_EMAIL SMTP_SERVER SMTP_PORT SMTP_USER SMTP_PASSWORD; do
    [ -n "${!name}" ] || fail "Error: $name isn't set in $CONFIG_FILE"
done

# The title is the first "# " heading. A # line in a fenced code block is a comment.
# LC_ALL=C: awk on a Mac otherwise reads the three bytes of a byte order mark as letters.
TITLE=$(LC_ALL=C awk '
    { sub(/\r$/, "") }
    NR == 1 { sub(/^\357\273\277/, "") }
    match($0, /^ ? ? ?(```+|~~~+)/) {
        mark = substr($0, RSTART, RLENGTH); gsub(/ /, "", mark)
        if (fence == "") fence = mark
        else if (index(mark, fence) == 1 && substr($0, RLENGTH + 1) ~ /^[ \t]*$/) fence = ""
        next
    }
    fence == "" && /^#[ \t]+[^ \t]/ { sub(/^#[ \t]+/, ""); sub(/[ \t]+#+[ \t]*$/, ""); sub(/[ \t]+$/, ""); print; exit }
' "$ARTICLE_FILE")
if [ -z "$TITLE" ]; then
    # Fallback to filename if no title found
    TITLE=$(basename "$ARTICLE_FILE" .md)
fi
# A subject, and a line in publish.log, can't hold a tab or a line break.
TITLE="${TITLE//[[:cntrl:]]/ }"

if [ "$PUBLISH_IMMEDIATELY" = "true" ]; then MODE="publish immediately"; else MODE="draft"; fi

say "$YELLOW" "Publishing article: $TITLE"
say "$YELLOW" "To: $SUBSTACK_EMAIL"

if [ "$DRY_RUN" = "true" ]; then
    say "$YELLOW" "--- DRY RUN (no email sent) ---"
    printf '%s\n' "Subject:  $TITLE" "From:     $FROM_EMAIL" "To:       $SUBSTACK_EMAIL" "Mode:     $MODE"
    printf '%s\n' "Body preview (first 5 lines):"
    head -n 5 "$ARTICLE_FILE" | sed 's/^/  /'
    exit 0
fi

command -v python3 > /dev/null || fail "Error: Python 3 is needed and isn't installed."

# Send email using Python (more reliable than sendmail in codespaces).
# This text is fixed. The values come in on standard input, each ended by a NUL,
# so none can run as code, and the password is in no command line.
SEND=$(cat << 'EOF'
import sys

# Not the folder it runs in: a markdown.py beside the article isn't the package.
sys.path[:] = [p for p in sys.path if p]

import smtplib
import socket
import ssl
from email.message import EmailMessage


def stop(text):
    text = " ".join(text.split())
    for secret in {password, password.strip()} - {""}:
        text = text.replace(secret, "***")
    sys.exit("❌ " + text)


values = sys.stdin.buffer.read().decode("utf-8", "surrogateescape").split("\0")
article, title, now, sender, to, host, port, user, password = values[:9]

try:
    import markdown
except ImportError:
    stop("The Python package \"markdown\" isn't installed. Install it with: python3 -m pip install markdown "
         "(on Debian or Ubuntu: sudo apt install python3-markdown)")

if not port.isdigit() or not 0 < int(port) < 65536:
    stop("SMTP_PORT in .substack-config must be a number, such as 587.")

try:
    with open(article, encoding="utf-8-sig") as f:
        html = markdown.markdown(f.read(), extensions=["extra", "nl2br"])
except UnicodeDecodeError:
    stop("The article isn't UTF-8 text. Save it as UTF-8 and try again.")
except OSError as e:
    stop(f"The article can't be read: {e.strerror}.")
if now == "true":
    html = "<p>publish:now</p>\n" + html

try:
    msg = EmailMessage()
    msg["Subject"] = title.encode("utf-8", "replace").decode("utf-8")
    msg["From"] = sender
    msg["To"] = to
    msg.set_content(html, subtype="html")
except ValueError as e:
    stop(f"The email can't be made: {e}. Check the addresses in .substack-config.")

server = None
try:
    # The name is what smtplib itself uses for a computer without a full one. Without it, it looks
    # up this computer's name first, which can take over a minute on a Mac.
    server = smtplib.SMTP(host, int(port), local_hostname="[127.0.0.1]", timeout=60)
    server.starttls(context=ssl.create_default_context())
    server.login(user, password)
    server.send_message(msg)
except smtplib.SMTPAuthenticationError:
    stop("The mail server refused the user name or password. Check SMTP_USER and SMTP_PASSWORD in .substack-config. "
         "Gmail needs an App Password, not your login password.")
except ssl.SSLCertVerificationError as e:
    stop(f"{host} couldn't prove who it is, so the password wasn't sent: {e.verify_message}.")
except smtplib.SMTPNotSupportedError as e:
    stop(f"{host} can't be used on port {port}: {e}")
except smtplib.SMTPServerDisconnected:
    stop(f"{host} closed the connection before it took the email.")
except smtplib.SMTPException as e:
    stop(f"The mail server refused the email: {e}")
except socket.gaierror:
    stop(f"{host} can't be found. Check SMTP_SERVER in .substack-config and your connection.")
except TimeoutError:
    stop(f"{host} didn't answer within a minute.")
except (OSError, UnicodeError) as e:
    stop(f"No connection to {host} on port {port}: {e}")

# The server has the email now, so trouble with saying goodbye doesn't matter.
try:
    server.quit()
except (smtplib.SMTPException, OSError):
    pass
print("✅ Successfully sent to Substack!")
EOF
)

if printf '%s\0' "$ARTICLE_FILE" "$TITLE" "$PUBLISH_IMMEDIATELY" "$FROM_EMAIL" "$SUBSTACK_EMAIL" \
        "$SMTP_SERVER" "$SMTP_PORT" "$SMTP_USER" "$SMTP_PASSWORD" | PYTHONIOENCODING=utf-8 python3 -c "$SEND"; then
    if [ "$MODE" = "draft" ]; then
        say "$GREEN" "🎉 Article '$TITLE' sent to Substack!"
        say "$YELLOW" "Note: Article sent as draft. Check your Substack drafts to publish."
    else
        say "$GREEN" "🎉 Article '$TITLE' published to Substack!"
    fi
    printf '%s\t%s\t%s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" "${ARTICLE_FILE//[[:cntrl:]]/ }" "$TITLE" >> "${SCRIPT_DIR}/publish.log" ||
        say "$YELLOW" "The article was sent, but publish.log couldn't be written."
else
    fail "❌ Failed to publish article"
fi

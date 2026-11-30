#!/bin/bash

# Substack Email Publisher
# Usage: ./publish-substack.sh [--dry-run] article.md

set -e

# Parse arguments
DRY_RUN=false
ARTICLE_FILE=""
for arg in "$@"; do
    if [ "$arg" = "--dry-run" ]; then
        DRY_RUN=true
    else
        ARTICLE_FILE="$arg"
    fi
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/.substack-config"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if article file exists
if [ ! -f "$ARTICLE_FILE" ]; then
    echo -e "${RED}Error: Article file '$ARTICLE_FILE' not found${NC}"
    exit 1
fi

# Check for configuration file 
if [ ! -f "$CONFIG_FILE" ]; then
    echo -e "${YELLOW}Configuration file not found. Creating $CONFIG_FILE...${NC}"
    cat > "$CONFIG_FILE" << 'EOF'
# Substack Email Publishing Configuration
# Replace these values with your actual details

SUBSTACK_EMAIL="your-publication@substack.com"
FROM_EMAIL="your-email@gmail.com"
SMTP_SERVER="smtp.gmail.com"
SMTP_PORT="587"
SMTP_USER="your-email@gmail.com"
SMTP_PASSWORD="your-app-password"

# Optional: Set to "true" to publish immediately, "false" for draft
PUBLISH_IMMEDIATELY="false"
EOF
    echo -e "${GREEN}Created $CONFIG_FILE - please edit it with your details${NC}"
    exit 1
fi

# Load configuration
source "$CONFIG_FILE"

# Validate configuration
if [[ "$SUBSTACK_EMAIL" == *"your-publication"* ]]; then
    echo -e "${RED}Error: Please configure your Substack email in $CONFIG_FILE${NC}"
    exit 1
fi

# Extract title from markdown (first # heading)
TITLE=$(grep -m 1 "^#" "$ARTICLE_FILE" | sed 's/^# *//' | sed 's/[[:space:]]*$//')
if [ -z "$TITLE" ]; then
    # Fallback to filename if no title found
    TITLE=$(basename "$ARTICLE_FILE" .md)
fi

echo -e "${YELLOW}Publishing article: $TITLE${NC}"
echo -e "${YELLOW}To: $SUBSTACK_EMAIL${NC}"

if [ "$DRY_RUN" = "true" ]; then
    echo -e "${YELLOW}--- DRY RUN (no email sent) ---${NC}"
    echo -e "Subject:  $TITLE"
    echo -e "From:     $FROM_EMAIL"
    echo -e "To:       $SUBSTACK_EMAIL"
    echo -e "Mode:     $([ "$PUBLISH_IMMEDIATELY" = "true" ] && echo "publish immediately" || echo "draft")"
    echo -e "Body preview (first 5 lines):"
    head -5 "$ARTICLE_FILE" | sed 's/^/  /'
    exit 0
fi

# Send email using Python (more reliable than sendmail in codespaces)
python3 << EOF
import smtplib
import sys
import markdown
from email.mime.text import MIMEText

def send_email():
    try:
        with open('$ARTICLE_FILE', 'r', encoding='utf-8') as f:
            md_content = f.read()

        html_body = markdown.markdown(md_content, extensions=['extra', 'nl2br'])

        if '$PUBLISH_IMMEDIATELY' == 'true':
            html_body = '<p>publish:now</p>\n' + html_body

        msg = MIMEText(html_body, 'html', 'utf-8')
        msg['Subject'] = '$TITLE'
        msg['From'] = '$FROM_EMAIL'
        msg['To'] = '$SUBSTACK_EMAIL'

        server = smtplib.SMTP('$SMTP_SERVER', $SMTP_PORT)
        server.starttls()
        server.login('$SMTP_USER', '$SMTP_PASSWORD')
        server.send_message(msg)
        server.quit()

        print("✅ Successfully sent to Substack!")
        return True

    except Exception as e:
        print(f"❌ Error sending email: {e}")
        return False

success = send_email()
sys.exit(0 if success else 1)
EOF

if [ $? -eq 0 ]; then
    echo -e "${GREEN}🎉 Article '$TITLE' published to Substack!${NC}"
    if [ "$PUBLISH_IMMEDIATELY" = "false" ]; then
        echo -e "${YELLOW}Note: Article sent as draft. Check your Substack drafts to publish.${NC}"
    fi
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ")	${ARTICLE_FILE}	${TITLE}" >> "${SCRIPT_DIR}/publish.log"
else
    echo -e "${RED}❌ Failed to publish article${NC}"
    exit 1
fi
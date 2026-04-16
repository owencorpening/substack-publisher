#!/bin/bash

# Substack Email Publisher
# Usage: ./publish-substack.sh article.md

set -e

# Configuration
ARTICLE_FILE="$1"
CONFIG_FILE=".substack-config"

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

# Create temporary email file
TEMP_EMAIL=$(mktemp)
trap "rm -f $TEMP_EMAIL" EXIT

# Build email content
{
    echo "Subject: $TITLE"
    echo "From: $FROM_EMAIL"
    echo "To: $SUBSTACK_EMAIL"
    echo "Content-Type: text/plain; charset=utf-8"
    echo ""
    
    # Add publication directive if set to publish immediately
    if [ "$PUBLISH_IMMEDIATELY" = "true" ]; then
        echo "publish:now"
        echo ""
    fi
    
    # Add article content
    cat "$ARTICLE_FILE"
} > "$TEMP_EMAIL"

echo -e "${YELLOW}Publishing article: $TITLE${NC}"
echo -e "${YELLOW}To: $SUBSTACK_EMAIL${NC}"

# Send email using Python (more reliable than sendmail in codespaces)
python3 << EOF
import smtplib
import sys
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart

def send_email():
    try:
        # Read the email content
        with open('$TEMP_EMAIL', 'r', encoding='utf-8') as f:
            content = f.read()
        
        # Parse headers and body
        lines = content.split('\n')
        headers = {}
        body_start = 0
        
        for i, line in enumerate(lines):
            if line.strip() == '':
                body_start = i + 1
                break
            if ':' in line:
                key, value = line.split(':', 1)
                headers[key.strip()] = value.strip()
        
        body = '\n'.join(lines[body_start:])
        
        # Create message
        msg = MIMEText(body, 'plain', 'utf-8')
        msg['Subject'] = headers.get('Subject', 'No Subject')
        msg['From'] = headers.get('From', '$FROM_EMAIL')
        msg['To'] = headers.get('To', '$SUBSTACK_EMAIL')
        
        # Send email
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
else
    echo -e "${RED}❌ Failed to publish article${NC}"
    exit 1
fi
#!/bin/bash
# publish.sh - Just send markdown to Substack

ARTICLE="$1"
TITLE=$(grep -m 1 "^#" "$ARTICLE" | sed 's/^# *//')

# Email it (using your existing config)
python3 -c "
import smtplib
from email.mime.text import MIMEText

with open('$ARTICLE', 'r') as f:
    content = f.read()

msg = MIMEText(content, 'plain')
msg['Subject'] = '$TITLE'
msg['To'] = 'your-publication@substack.com'
msg['From'] = 'your@email.com'

server = smtplib.SMTP('smtp.gmail.com', 587)
server.starttls()
server.login('your@email.com', 'your-app-password')
server.send_message(msg)
server.quit()
print('Sent to Substack!')
"
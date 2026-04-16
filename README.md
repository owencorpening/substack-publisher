# Substack Publisher

Publish any markdown file to Substack from the command line or VS Code — no browser required.

Sends your post as an HTML email to Substack's email-to-draft address. Substack creates a draft (or publishes immediately) and you're done.

---

## Requirements

- Bash
- Python 3 with the `markdown` package (`pip install markdown`)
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

4. Edit `.substack-config` (created next to the script):

   ```bash
   SUBSTACK_EMAIL="yourpublication@substack.com"   # from Substack settings
   FROM_EMAIL="you@gmail.com"
   SMTP_SERVER="smtp.gmail.com"
   SMTP_PORT="587"
   SMTP_USER="you@gmail.com"
   SMTP_PASSWORD="your-app-password"               # Gmail App Password, not your login password
   PUBLISH_IMMEDIATELY="false"                     # "true" to skip drafts
   ```

5. Keep `.substack-config` out of version control:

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

Your markdown file should start with a `# Title` heading — that becomes the email subject and post title. Everything else is standard markdown (tables, code blocks, bold, links, etc.).

```markdown
# My Post Title

Content goes here...
```

---

## Files

| File | Purpose |
| ---- | ------- |
| `substack_publisher_script.sh` | The publisher script |
| `.substack-config` | Your credentials — **never commit this** |
| `.vscode/tasks.json` | VS Code command palette integration |
| `publish.log` | Tab-separated publish history (timestamp, file, title) |

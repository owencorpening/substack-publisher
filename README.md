# VS Code → Substack Publisher  
*A reproducible workflow for Markdown-to-Substack publishing, with built-in policy & procedure.*

## 🎯 What This System Does
- **One-click publishing** from VS Code to Substack via email  
- **Auto-extracts titles** from the first `# Heading`  
- **Draft or live publishing**  
- **Runs in GitHub Codespaces** (Python SMTP—no sendmail required)  
- **Color-coded feedback** on success or errors  
- **UTF-8 safe** for multilingual articles

---

## 🏛 Policy & Procedure (Recommended Practice)

To keep every article legally safe and reproducible:

1. **Image & Media Policy**  
   - Use only public-domain, licensed, or self-created images.  
   - Every image caption includes a footnote with the exact source URL.  
   - Save the image, a screenshot/PDF of its rights statement, and the URL in the repo.

2. **Source Control**  
   - All markdown, images, and related docs live in a private GitHub repository.  
   - Commits serve as a permanent, time-stamped archive of the content and rights data.

3. **Credentials & Security**  
   - `.substack-config` is in `.gitignore`.  
   - File permission: `chmod 600 .substack-config`.  
   - Optionally load credentials from environment variables or Codespaces secrets.

4. **Proof of Publication**  
   - Each successful publish creates a log entry (`publish.log`) with date/time, file name, and Substack response.  
   - Keep this log under version control.

This SOP makes the system behave like a minimal CMS: it stores source, rights info, and deployment history.

---

## 🚀 Quick Start
1. Copy `publish-substack.sh` to your project root.  
2. Add `.vscode/tasks.json` (sample below).  
3. `chmod +x publish-substack.sh`  
4. Enable **Publish via Email** in Substack settings and copy the special email address.  
5. Run once to create the config:  
   ```bash
   ./publish-substack.sh test.md
   ```  
6. Edit `.substack-config` with:
   ```bash
   SUBSTACK_EMAIL="your-publication@substack.com"
   FROM_EMAIL="your-email@gmail.com"
   SMTP_SERVER="smtp.gmail.com"
   SMTP_PORT="587"
   SMTP_USER="your-email@gmail.com"
   SMTP_PASSWORD="your-app-password"
   PUBLISH_IMMEDIATELY="false"
   ```

*(See the full Quick Start and Troubleshooting sections from the original document for details.)*

---

## 🛠 Extra Enhancements
- **Verbose Mode**: `--verbose` flag shows SMTP conversation for debugging.  
- **Multipart Email**: Adds both plain text and HTML for better deliverability.  
- **Archive Link**: Optionally ping Wayback Machine or `archive.today` after each publish.

---

## 📦 System Files
- `publish-substack.sh` – main script  
- `.vscode/tasks.json` – VS Code task definitions  
- `.substack-config` – credentials (never commit)  
- `publish.log` – automatic history of published posts

---

## 🛤 Future Direction: Toward a Lightweight CMS
Because every post, image, and license record is version-controlled, you can later:
- Hook in a static-site generator or headless CMS front end.
- Add a database (SQLite/PostgreSQL) for metadata and analytics.
- Expose a REST API or GraphQL layer for mobile or web apps.

---

**License**: MIT (or your preferred OSS license)

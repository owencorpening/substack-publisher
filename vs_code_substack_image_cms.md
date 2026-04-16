# VS Code → Substack Publisher Plan (Updated with Image Management)

A complete solution for publishing markdown articles from VS Code/GitHub Codespaces directly to Substack via email automation, now including a primitive, file-based image management system.

## 🎯 Goals

1. Publish markdown articles from VS Code directly to Substack.
2. Include images with proper license tracking.
3. Maintain a fully file-based, primitive system with zero manual summary maintenance.
4. Automate attribution and metadata capture for images.

---

## 🎯 What This System Does
- 🔴 **One-click publishing** from VS Code to Substack via email  
- 🟢 **Auto-extracts titles** from the first `# Heading`  
- 🔵 **Draft or live publishing**  
- 🟡 **Runs in GitHub Codespaces** (Python SMTP—no sendmail required)  
- 🟠 **Color-coded feedback** on success or errors  
- 🟣 **UTF-8 safe** for multilingual articles

---

## Policy & Procedure (Recommended Practice)

- **Image Licensing**
  - Always retain the **URL, license text, and photographer info** for each image.
  - Store each image in its **own folder** under `images/` to keep metadata self-contained.

- **Summary / Index**
  - Automatically generate `images/INDEX.md` whenever a new image is added.
  - Do **not** manually edit the summary; treat it as read-only.

- **Captions & Attribution**
  - Include proper attribution in the article when appropriate.
  - If the platform allows, link to the source or Unsplash page.

- **Article Publishing**
  - Use VS Code → Substack workflow to maintain versioning.
  - Keep the system **primitive and file-based**; avoid complex database dependencies.

- **Automation**
  - Scripts should handle repetitive tasks (sending articles, generating summaries, resizing images).
  - Manual intervention should only be for content creation, not system maintenance.

---

## 1️⃣ Article Workflow

1. Write your article in markdown in VS Code.
2. Include references to images using relative paths from the `images/` folder.
3. Save and commit to GitHub Codespaces if using version control.
4. Automated script sends the markdown content via Substack-compatible email format or API (if available).

---

## 2️⃣ Image Management Workflow

### Folder Structure
- Each image used in an article resides in its **own folder** under `images/`:

```
images/
├── image_name_01/
│   ├── image.png          # screengrab or downloaded image
│   ├── url.txt            # URL of the source (e.g., Unsplash)
│   ├── license.txt        # License copy or notes
│   └── photographer.txt   # Optional, if known
```

- All metadata is **self-contained**, avoiding any single point of failure.

### Summary / Index Generation
- A small script (Python, Bash, Lua, etc.) scans all image folders and generates `images/INDEX.md` automatically:

```markdown
# Image Index

## image_name_01
- Image: images/image_name_01/image.png
- URL: (contents of url.txt)
- Photographer: (contents of photographer.txt)
- License: (contents of license.txt)

## image_name_02
...
```

- The summary is **auto-generated**, requires **no manual edits**, and ensures consistent attribution.

### Integration with VS Code → Substack Publishing
- Images can be referenced directly from their folders in your markdown articles.
- Generated `INDEX.md` provides quick access to URL, photographer, and license info for captions.
- The workflow remains **file-based and primitive**, fully compatible with your CMS philosophy.

---

## 3️⃣ Automation & Scripts

- Scripts handle:
  - Sending markdown articles to Substack.
  - Scanning `images/` and generating `INDEX.md`.
  - Optional resizing or processing of images for web delivery.

- All scripts can be run locally in VS Code or within GitHub Codespaces.

---

## 4️⃣ Notes & Best Practices

- Keep each image folder small and self-contained.
- Always include the URL and license info to avoid legal issues.
- Auto-generate `INDEX.md` frequently to ensure metadata accuracy.
- Maintain the primitive file-based philosophy: each artifact is a file, no complex databases.

---

*This document can be used as a reference for building a simple, robust Substack publishing pipeline with full image management and licensing compliance.*


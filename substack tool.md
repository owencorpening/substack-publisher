# Substack Markdown + Map Publishing Tool — Project Plan

## 🎯 Goal
Build and optionally monetize a tool that allows writers to:
- Compose in Markdown with embedded images/maps
- Export Substack-compatible output with image hosting handled automatically

---

## ✅ Phase 1: Manual Process (Practice)
Learn the steps to manually publish Markdown with images to Substack.

### Tasks:
- [ ] Write a `.md` post
- [ ] Add local image placeholders like `![Map](#upload-in-editor)`
- [ ] Upload post in Substack editor
- [ ] Insert images manually using the "+" image button
- [ ] Embed interactive maps via iframe (Google Maps → Share → Embed)
- [ ] Publish test post

---

## 🛠 Phase 2: MVP Tool (Solo Use or Alpha)
Create a basic web or desktop app that:
- Accepts Markdown input
- Lets user drag and drop images
- Uploads images to a free host (e.g. Imgur or Cloudinary)
- Rewrites image links in Markdown to hosted URLs
- Exports final Markdown to clipboard or file

### Stack Suggestions:
- Web: SvelteKit / Next.js
- Desktop: Tauri (Rust + JS/TS)
- Image Hosting: Cloudinary, Imgur API
- Markdown Parser: `markdown-it`, `remark`, or `showdown.js`

---

## 💳 Phase 3: Monetization Options

### Gumroad or LemonSqueezy
- [ ] Offer download of desktop app (one-time fee)
- [ ] Generate license keys if needed

### Web App (SaaS)
- [ ] Use Firebase Auth + Stripe
- [ ] Lock exports or image hosting behind paywall
- [ ] Offer free tier with limits (e.g., watermarked image URLs)

---

## 🌍 Phase 4: Marketing + Outreach

### Substack Users:
- [ ] Reach out on Reddit (`/r/SideProject`, `/r/Substack`)
- [ ] Find pain points in Substack Writers Forum or Discord
- [ ] Share on X/Twitter using hashtags like `#Substack`, `#Markdown`

### Creators & Writers:
- [ ] Blog post or landing page: "Finally — Markdown + Images for Substack"
- [ ] Email micro-influencers who write tutorials or use Obsidian/VS Code

---

## 💰 Revenue Goals (Realistic)

| Goal             | Monthly Revenue | Net Income |
|------------------|------------------|------------|
| Small side tool  | $100 – $500      | Mostly profit |
| Indie SaaS       | $500 – $5,000    | Profit with light ops |
| Breakout niche   | $5,000+          | Depends on support costs |

---

## 📬 Optional: Partner With Substack

- [ ] Build polished MVP or stable v1
- [ ] Show traction (users, testimonials)
- [ ] Reach out to Substack via contact for

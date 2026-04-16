# Test Post — Inline HTML

A remote image with 50% opacity via inline HTML. If it renders, Substack preserves inline styles.

<img src="https://picsum.photos/800/400" style="opacity:0.5" alt="faded image">

If the image appears faded, opacity works. If it appears at full opacity, the style was stripped but the image still rendered. If nothing appears, Substack stripped the img tag entirely.

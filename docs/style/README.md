# docs/style

The style of the docs site, for the key `style` of `site.fm`. Flight Manual uses `page.html` and `head.html` as the templates of each page, and copies each other file of this folder to `assets/` of the site.

## Files

| File | What it holds |
|---|---|
| `page.html` | The body of each page: the header of the beetlebug site kit, the menu, the page, and the footer. |
| `head.html` | The theme script of the kit (`bb-head.html`) and the link to `bb.js`. |
| `bb.css`, `bb.js`, `fonts/` | Copies of the beetlebug site kit, from `sync.sh` of the kit. |
| `site.css`, `fm.css` | The look of the docs pages, from the style `beetlebug` of Flight Manual, with no header rules. |
| `favicon.svg` | The icon of the site. |

## Rules

- The header of `page.html` is the markup of `bb-header.html` of the kit (https://beetlebug.org/kit/), with the placeholders filled. A new version of the kit replaces the header and the copies of `sync.sh`.
- Do not change `bb.css`, `bb.js`, or `fonts/` here. A change of the colors goes in the color tokens, in `site.css`.

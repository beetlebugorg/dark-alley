# brand

The source mark of Dark Alley. The mark is an alley in perspective, drawn as SVG: two walls and a lit doorway at the end, in the ink blue `#1f3a6e` of `assets/app.css`, on a transparent background. It has no text. `brand/mark.svg` is source text and stays in git.

## Files

| File | Ticket | What it holds |
|---|---|---|
| `mark.svg` | 2 | The mark, in a view box of 1024 x 1024. |

## Rules

- No binary file goes in this folder. `tools/icon.tcl` makes the PNG icon of 1024 x 1024 pixels from `mark.svg` at build time (ticket 41).
- A change of the mark stays a change of the SVG source. The build makes each size.
- The mark uses one color and no gradient. The doorway is a hole in the back wall, so the background shows through it as the light.

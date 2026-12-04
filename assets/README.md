# assets

The style of the app. `ui/tk/theme.tcl` loads the stylesheet into ztk and reads its tokens for the canvas charts.

## Files

| File | Ticket | What it holds |
|---|---|---|
| `app.css` | 25 | The tokens of light and dark, and the flex layout of the window. The tokens and the layout come from the observe mock-up of ztk. |

## Rules

- The two `:root` blocks of `app.css` are the only place of the colors: the light set, and the dark set in the media query of the dark scheme.
- The spacing is a multiple of 4 px, and the type has five sizes: 10, 11, 12, 13, and 20 px.
- The stylesheet is source text. No image, no icon, and no font file goes here.
- A generated file, such as a PNG icon or a screenshot, stays out of git.

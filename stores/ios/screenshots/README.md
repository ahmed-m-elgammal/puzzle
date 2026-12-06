# Screenshots

App Store screenshots for the listing, captured from the live web build
(`https://ahmed-m-elgammal.github.io/puzzle/`) at exact device pixel sizes. No frame is
upscaled, re-encoded or resized after capture.

Apple's current requirements (checked against App Store Connect Help, "Screenshot specifications"):
.jpeg/.jpg/.png, no alpha channel, up to 10 screenshots per device size. Both sizes below are
Apple-accepted landscape sizes: iPhone with Dynamic Island (medium display), and iPad 13-inch.

> **Status: captured from the build before the responsive-layout fix.** Two frames show the
> wide-screen clipping bug (the workbench columns overflow the bottom edge at 2.17:1 on iPhone,
> and the order card text is cut at the right edge at 4:3 on iPad). The whole set is re-shot on
> the fixed build and replaced. Do not ship these as final.

## iPhone 6.3-inch — `iphone-6.3-inch/`

2622 x 1206 px, landscape, RGB PNG.

| Order | File | Caption |
|---|---|---|
| 1 | `01-garden.png` | none (no text at all; this is the search-result frame) |
| 2 | `02-sort.png` | Sort the lost things |
| 3 | `03-merge.png` | Merge what you find |
| 4 | `04-restore.png` | Bring the garden back |
| 5 | `05-keep.png` | Keep every keepsake |
| 6 | `06-fresh.png` | A fresh puzzle every time |

Frames: 01 the garden (Quiet Garden, job cards); 02 the sorting board mid-play; 03 the workbench
(merge board, satchel, current order); 04 the "Clear the garden path" job dialog; 05 the
collection screen; 06 the sorting board in play with two objects placed.

## iPad 13-inch — `ipad-13-inch/`

2752 x 2064 px, landscape, RGB PNG.

| Order | File | Caption |
|---|---|---|
| 1 | `01-garden.png` | none (no text at all; this is the search-result frame) |
| 2 | `02-sort.png` | Sort the lost things |
| 3 | `03-merge.png` | Merge what you find |
| 4 | `04-restore.png` | Bring the garden back |

Frames: 01 the garden (full sky, gate and all six job cards); 02 the sorting board mid-play;
03 the workbench; 04 the "Clear the garden path" job dialog.

The iOS export preset is iPhone-only today (`targeted_device_family=0`), so the iPad set is only
needed if iPad support is switched on.

## How these were captured

Headless Chrome against the live build, viewport set to the CSS size at a device scale factor
that makes the Godot canvas render natively at the target pixels: 874 x 402 CSS at DSF 3 for
iPhone (2622 x 1206), 1376 x 1032 CSS at DSF 2 for iPad (2752 x 2064). Clicks and drags drive
the real game; frames are screenshots of the canvas. Captions are drawn over the real frame in
Patrick Hand, the game's own UI font, in the game's ink and paper colours. No image model was
used and no interface element was invented. No app name appears in any frame or caption.

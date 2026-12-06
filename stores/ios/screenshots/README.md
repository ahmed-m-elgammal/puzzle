# Screenshots

App Store screenshots for the listing, captured from the live web build
(`https://ahmed-m-elgammal.github.io/puzzle/`, gh-pages `26dba27`) at exact device pixel sizes.
No frame is upscaled, re-encoded or resized after capture.

Apple's current requirements (checked against App Store Connect Help, "Screenshot specifications"):
.jpeg/.jpg/.png, no alpha channel, up to 10 screenshots per device size. Both sizes below are
Apple-accepted landscape sizes: iPhone with Dynamic Island (medium display), and iPad 13-inch.

Each frame is a banner layout: a paper band across the top with the headline, and the real game
frame underneath, uncropped. Headlines are set in Patrick Hand, the game's own UI font, in the
game's ink and paper colours, with one accent word in leaf green where the headline has one.
No image model was used, no interface element was invented, and the app name appears in no frame.

## iPhone 6.3-inch — `iphone-6.3-inch/`

2622 x 1206 px, landscape, RGB PNG. Band 300 px, headline 210 px on every frame.

| Order | File | Headline |
|---|---|---|
| 1 | `01-garden.png` | Bring a garden back to life |
| 2 | `02-sort.png` | Every little thing has a place |
| 3 | `03-merge.png` | Two become something new |
| 4 | `04-restore.png` | Watch your garden bloom |
| 5 | `05-keep.png` | Keep the little treasures |
| 6 | `06-variety.png` | Sixteen kinds of puzzle |

Frames: 01 Quiet Garden with three jobs restored; 02 the sorting board mid-play; 03 the workbench
with the merge board, satchel and current order; 04 the bench job just delivered, sparkle ring
still up; 05 the collection screen; 06 Picture by numbers half solved.

**Save provenance.** Frames 01, 03, 04 and 05 come from a prepared save in the game's own save
format, so they show real progress rather than an empty garden. 02 is real play. 06 is real play
on the prepared progress: the game dealt the puzzle and every cell was tapped in the live build.

## iPad 13-inch — `ipad-13-inch/`

2752 x 2064 px, landscape, RGB PNG. Band 300 px, headline 220 px on every frame.

Four frames: the two iPhone frames that do not hold up at 4:3 (`02-sort`, `04-restore`) are left
out here. File names keep the iPhone frame numbers so the two sets line up frame for frame.

| Order | File | Headline |
|---|---|---|
| 1 | `01-garden.png` | Bring a garden back to life |
| 2 | `03-merge.png` | Two become something new |
| 3 | `05-keep.png` | Keep the little treasures |
| 4 | `06-variety.png` | Sixteen kinds of puzzle |

Frames: 01 Quiet Garden with three jobs restored; 03 the workbench with the merge board, satchel
and current order; 05 the collection screen; 06 Picture by numbers at 8 of 12 filled.

**Save provenance.** Frames 01, 03 and 05 come from a prepared save in the game's own save format,
so they show real progress rather than an empty garden. 06 is real play on the prepared progress:
the game dealt the puzzle and every cell was tapped in the live build.

## How these were captured

Headless Chrome against the live build, viewport set to the CSS size at a device scale factor
that makes the Godot canvas render natively at the target pixels: 874 x 302 CSS at DSF 3 for the
iPhone frames (2622 x 906 of game under the band), and 2752 x 1764 CSS at DSF 1 for iPad
(2752 x 1764 of game under the band, the canvas rendered at native pixels; at DSF 2 on that
viewport the game's click targets stopped registering). Clicks and drags drive the real game; frames are
screenshots of the canvas.

The iOS export preset is iPhone-only today (`targeted_device_family=0`), so the iPad set is only
needed if iPad support is switched on.

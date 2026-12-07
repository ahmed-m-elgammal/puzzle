# Screenshots

App Store screenshots for the listing, captured from the running game build. No image model, no
invented interface, no added headline: every frame is the game's own art or the game's own play
screen.

Apple's requirements, checked against App Store Connect Help, "Screenshot specifications"
(December 2026): `.jpeg` / `.jpg` / `.png`, no alpha channel, at least one and up to 10 screenshots
per device size. Required sizes: iPhone with Dynamic Island (medium display) and iPad 13-inch. The
iOS export preset ships as a universal build (`application/targeted_device_family=2`), so both sets
are required and both are in this directory.

Both sets are the same eight frames in the same order, so the listing reads as one product on
either device.

| Order | Frame | iPhone file | iPad file |
|---|---|---|---|
| 1 | Split garden | `iphone-6.3-inch/01-split.png` | `ipad-13-inch/01-split.png` |
| 2 | Bookshop | `iphone-6.3-inch/02-bookshop.png` | `ipad-13-inch/02-bookshop.png` |
| 3 | Play screen | `iphone-6.3-inch/03-play.png` | `ipad-13-inch/03-play.png` |
| 4 | Payoff | `iphone-6.3-inch/04-payoff.png` | `ipad-13-inch/04-payoff.png` |
| 5 | Visitor | `iphone-6.3-inch/05-visitor.png` | `ipad-13-inch/05-visitor.png` |
| 6 | Beds | `iphone-6.3-inch/06-beds.png` | `ipad-13-inch/06-beds.png` |
| 7 | Night | `iphone-6.3-inch/07-night.png` | `ipad-13-inch/07-night.png` |
| 8 | Workbench | `iphone-6.3-inch/08-workbench.png` | `ipad-13-inch/08-workbench.png` |

The order is deliberate: the first three are the hook, the cozy frame and the game itself, because
those are the three a person deciding whether to download needs to see.

## iPhone 6.3-inch — `iphone-6.3-inch/`

2622 x 1206 px, landscape, RGB PNG, eight frames. Apple's iPhone with Dynamic Island (medium
display) size.

| Order | File | Frame |
|---|---|---|
| 1 | `01-split.png` | The garden half faded and half restored, joined down a soft vertical seam |
| 2 | `02-bookshop.png` | The bookshop interior: shelves, the window and the cat on the counter |
| 3 | `03-play.png` | The sorting puzzle mid-play: Puzzle 10 at move 6, a pebble heart picked up and its drawer lit |
| 4 | `04-payoff.png` | The restored garden: greenhouse, flower bed, pots, the visitor |
| 5 | `05-visitor.png` | The visitor whole among the pots, greenhouse flowers behind him |
| 6 | `06-beds.png` | The tree, fence, bench and flower bed in bloom |
| 7 | `07-night.png` | The same garden at night, fireflies over the grass |
| 8 | `08-workbench.png` | The merge bench: the board with a merge just made, the satchel and the current order |

## iPad 13-inch — `ipad-13-inch/`

2752 x 2064 px, landscape, RGB PNG, eight frames, the same eight in the same order.

Frames 1, 2, 4, 5, 6 and 7 are art cropped 4:3 inside the art, so they show the game's own
illustration edge to edge and none of the margin band the app draws on a 4:3 screen. Frames 3 and 8
are the interface captured full screen and uncropped, because on iPad those screens are laid out
differently from iPhone (the workbench board runs four columns instead of five) and a crop would
misrepresent the layout.

## Capture provenance

No frame carries an added headline or caption. Frames 3 and 8 are the only frames with the
interface in them, and both are unmodified screens: Back, the level title, the move counter,
Restart, the drawers, the tray, Hint and Undo on the play screen; Atlas, the board, the satchel and
the current order on the workbench. They are in the set so the listing shows the app in use, which
Apple's guideline 2.3.3 asks for.

Every art frame is a crop of a full-resolution capture (7094 x 2718 px). Nothing is drawn in or
in-painted, no character is cut by a frame edge, and the app name appears in no frame. The largest
enlargement anywhere in the set is 1.14x; the iPad art frames are downscales of the same captures.

**Save provenance.** The art frames show the garden and the bookshop in their restored state, set by
the capture script's world state rather than by playing through it. The play frame is real play
state: the game's own solver played six moves of the real level and the frame shows that position.
The workbench frame shows a real merge performed through the game's own board code.

## Known and accepted imperfections

Two things in these frames are the app's real behaviour, not capture artifacts, and both were
raised with the owner rather than hidden:

- The workbench current-order card cannot fit two requirement rows in the 810 px design height, so
  it always clips its last row behind a fade and a scrollbar. Visible in frame 8 on both sizes.
- The play screen leaves an empty band below the board. It is the real layout; no captured state
  filled it.

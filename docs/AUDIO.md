# Audio

All audio is original and generated from scratch by `tools/gen_audio.py` (sine waves, noise, filters and a synthetic reverb). No samples, no recordings, no third-party assets, so there is nothing to attribute. Licence for every file: **CC0 1.0** (public domain dedication). Re-run `python3 tools/gen_audio.py` (needs numpy and ffmpeg) to rebuild. Total size about 0.7 MB, mono, 22.05 kHz Ogg Vorbis.

## How it plays
- `Music` autoload: one music loop per place and time of day, plus an ambience loop. Crossfades take 3 s. Dawn uses the day loop. It starts only after the first tap or key press (web autoplay rule) and each loop starts at a random offset.
- Music (32 s) and ambience (20 s) have different lengths, so the combined sound does not repeat in step.
- `Sfx` autoload plays the short files, with a code-made tone as a fallback.
- Settings: Music on/off, Sound effects on/off, Music volume and Effects volume sliders. Reduced motion makes the ambience layer a little quieter. Volumes are saved.
- Chime puzzle tones reuse `sfx_select` with pitch changes.

## Files
| File | What | Source | Licence |
|---|---|---|---|
| music_garden_day | Garden, day: music-box notes over a warm pad, C major pentatonic | generated | CC0 |
| music_garden_dusk | Garden, dusk: lower, slower, felt-piano notes | generated | CC0 |
| music_garden_night | Garden, night: sparse low bell notes, soft pad | generated | CC0 |
| music_bookshop_day | Bookshop, day: felt-piano notes, D dorian | generated | CC0 |
| music_bookshop_dusk | Bookshop, dusk: lower and slower | generated | CC0 |
| music_bookshop_night | Bookshop, night: sparse bell notes | generated | CC0 |
| amb_day | Breeze with many bird chirps | generated | CC0 |
| amb_dusk | Breeze with a few chirps | generated | CC0 |
| amb_night | Quiet breeze with crickets | generated | CC0 |
| sfx_button | UI tap | generated | CC0 |
| sfx_select | Pick up / chime tone | generated | CC0 |
| sfx_place | Place an item | generated | CC0 |
| sfx_invalid | Gentle "not that one" (low, soft, no buzz) | generated | CC0 |
| sfx_reveal | Two-note reveal | generated | CC0 |
| sfx_merge | Three-note rising merge | generated | CC0 |
| sfx_discover | Four-note discovery | generated | CC0 |
| sfx_restore | Five-note spot restored | generated | CC0 |
| sfx_complete | Puzzle solved, soft rising sparkle | generated | CC0 |

## Honest limits
The author of this audio cannot listen to it. It was checked by numbers only: no clipping, seams of the loops are clean, loudness is even. Whether it sounds good is for a human to judge. Real devices, mobile browsers and iOS silent-switch behaviour are untested.

# Audio

All audio is original and generated from scratch by `tools/gen_audio.py` (sine waves, noise, filters and a synthetic reverb). No samples, no recordings, no third-party assets, so there is nothing to attribute. Licence for every file: **CC0 1.0** (public domain dedication). Re-run `python3 tools/gen_audio.py` (needs numpy and ffmpeg) to rebuild. Total size about 0.7 MB, mono, 22.05 kHz Ogg Vorbis.

## How it plays
- `Music` autoload: one music loop per place and time of day, plus an ambience loop for that place and time (garden: breeze, birds, crickets; bookshop: room tone, fireplace, night rain). Crossfades take 3 s. Dawn uses the day loop. It starts only after the first tap or key press (web autoplay rule) and each loop starts at a random offset.
- Music (32 s) and ambience (20 s) have different lengths, so the combined sound does not repeat in step.
- `Sfx` autoload plays the short files, with a code-made tone as a fallback.
- Settings: Music on/off, Sound effects on/off, Music volume and Effects volume sliders. Reduced motion makes the ambience layer a little quieter. Volumes are saved.
- Chime puzzle tones reuse `sfx_select` with pitch changes.

## Files and mood (retuned for calm, cosy and soft)
Retune notes: slower and sparser melodies (one soft note every 3 to 10 seconds), rounder voices with a slower attack, no bright bell partials, warm low-passed pads, long gentle reverb, everything rolled off above about 2 kHz, overall level about 5 dB lower than the first version. Measured: music has almost no energy above 2 kHz, spectral centre around 350 to 550 Hz, peaks 0.26 to 0.35, loop seams clean.

| File | Mood | Source | Licence |
|---|---|---|---|
| music_garden_day | Morning light: a few warm music-box notes drifting over a soft pad, C major pentatonic | generated | CC0 |
| music_garden_dusk | Golden hour: felt-piano notes, slower, wider reverb | generated | CC0 |
| music_garden_night | Sleepy: hollow, very soft bell notes far apart, dark pad | generated | CC0 |
| music_bookshop_day | Quiet afternoon read: felt piano, D dorian, a little wistful | generated | CC0 |
| music_bookshop_dusk | Lamp-lit: slower felt piano, warm | generated | CC0 |
| music_bookshop_night | Late and hushed: sparse soft bells | generated | CC0 |
| amb_garden_day | Warm low breeze with a few soft, distant birds | generated | CC0 |
| amb_garden_dusk | Breeze with one or two birds | generated | CC0 |
| amb_garden_night | Breeze with gentle crickets | generated | CC0 |
| amb_bookshop_day | Room tone with a faint fireplace crackle | generated | CC0 |
| amb_bookshop_dusk | Room tone with a warmer fireplace crackle | generated | CC0 |
| amb_bookshop_night | Fireplace with soft rain on the window | generated | CC0 |
| sfx_button | UI tap, soft | generated | CC0 |
| sfx_select | Pick up / chime tone | generated | CC0 |
| sfx_place | Place an item | generated | CC0 |
| sfx_invalid | Gentle "not that one" (low, soft, no buzz) | generated | CC0 |
| sfx_reveal | Two-note reveal | generated | CC0 |
| sfx_merge | Three-note rising merge | generated | CC0 |
| sfx_discover | Four-note discovery | generated | CC0 |
| sfx_restore | Five-note spot restored | generated | CC0 |
| sfx_complete | Puzzle solved, soft rising sparkle | generated | CC0 |

Default music volume is 50% (effects 90%).

## Honest limits
The author of this audio cannot listen to it. It was checked by numbers only: no clipping, seams of the loops are clean, loudness is even. Whether it sounds good is for a human to judge. Real devices, mobile browsers and iOS silent-switch behaviour are untested.

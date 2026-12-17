# Google Play Store Listing Metadata

Draft metadata for the current Android product identity. This file records the requested title and subtitle; it is not a completed or published store listing.

| Field | Draft |
| --- | --- |
| Title | Exit Vector |
| Subtitle / short description | Exit Vector: Arrow Puzzle 3D |
| Android application ID | `com.mohamedjebahi.exitvector` |

| Full description (draft) | Rotate a white cube covered in bent arrows and tap them to slide them off, one at a time. Each arrow only leaves along the way its head points, so pick an order that opens a path. 100 levels across 5 worlds, a new puzzle every day, three hints per level, and cube skins to unlock with your stars. Fully offline. No ads, no accounts. |
| Category | Puzzle (game) |
| Contact email | mohamed.jebahi21@gmail.com |
| Privacy policy | https://exit-vector-privacy-guide.lovable.app |

## Graphics

| Asset | File | Play requirement |
| --- | --- | --- |
| App icon | `assets/store/play_icon_512.png` | 512 × 512 PNG, full square (Play rounds the corners) |
| Feature graphic | `assets/store/feature_graphic_1024x500.png` | 1024 × 500, no transparency |
| Phone screenshots | `docs/store/screenshots/01…06-*-1080x1920.png` | 2–8 images, 9:16, long side at most 2× the short side |

All of these are rebuilt by `python tools/store_art/make_store_art.py`. The screenshots frame the desktop captures in `docs/design/implemented/`; before the public launch, replace those captures with phone screenshots of the release build (same file names) and rerun the script, so the store shows exactly what players get. The captions only describe features that exist: Arrow Hunt removal, the daily puzzle, 100 levels in 5 worlds, mistake stars, skins, offline with no ads.

Complete the remaining listing fields with publisher contact details, verified feature descriptions, genuine screenshots from the release build, and policy-compliant declarations. Do not describe analytics, accounts, cloud saves, or active ads; those are not implemented in the current source.

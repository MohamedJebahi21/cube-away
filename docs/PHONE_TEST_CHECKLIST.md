# Phone test checklist

Run this on at least one real Android phone before the first Play upload, and again on any build that changes input, saving or the board renderer. Desktop captures and headless tests cannot check touch, Back, vibration, speed or TalkBack.

**Build to test:** the debug APK from GitHub Releases (or `--export-debug "Android APK (Debug)"`) for everything below, then the signed release AAB through a Play **Internal testing** track for the "Release build only" section.

**Record for each phone:** model, Android version, screen size, and pass / fail with a short note. A screen recording of anything that fails is the most useful report.

## 1. Install and first launch

- [ ] App installs and the launcher shows the coral Exit Vector cube icon (not a blank or old navy icon), on a round-icon launcher too.
- [ ] Splash shows, then Home, with no black flash longer than a second.
- [ ] First Arrow Hunt level shows the tutorial hint; it can be dismissed.

## 2. Touch on the board

- [ ] Tapping an arrow with a clear path slides it off the cube; the counter goes up.
- [ ] Tapping anywhere along an arrow's body (not only the head) picks that arrow.
- [ ] Tapping a blocked arrow flashes it red, costs one mistake star, and vibrates (Haptics on).
- [ ] Third blocked tap opens "Out of stars".
- [ ] One-finger drag rotates the cube without removing an arrow at the end of the drag.
- [ ] Two-finger pinch zooms, if supported, without removing arrows.
- [ ] On the densest levels (World 5, 8×8 and up) you can hit the arrow you aim for at least 9 times out of 10.
- [ ] Hint highlights a removable arrow; the label counts down from 3 and stops at 0.
- [ ] Reset restores the level and the mistake stars.

## 3. Android Back button and gesture

Test with both 3-button navigation and gesture navigation (Settings → System → Gestures).

- [ ] From Home: Back closes the app.
- [ ] From Level map, Daily, Journal, Skins, Settings: Back returns to Home (does not close the app).
- [ ] During a level: Back opens Pause. Back again closes Pause and returns to the level.
- [ ] On Level complete and Out of stars: Back does something sensible (Home or close the card), never a blank screen.
- [ ] Classic mode: Back closes any open panel first, then returns to Home.
- [ ] One Back press never acts twice (for example, opening and instantly closing Pause).

## 4. Saving and interruptions

- [ ] Mid-level, press Home, reopen the app: same level, same removed arrows, same mistake stars.
- [ ] Mid-level, swipe the app away from Recents, reopen: progress is resumed or the level restarts cleanly; earned stars and unlocks are kept.
- [ ] Take a phone call or pull down notifications mid-level: no arrow is removed by the interruption.
- [ ] Rotate the phone (auto-rotate on): the game stays in portrait.
- [ ] Clear a level, force-stop the app, reopen: the next level is unlocked and the stars show on the Level map.
- [ ] Daily puzzle: complete it, reopen the app: the streak shows 1 and the puzzle is marked done.

## 5. Settings

- [ ] Haptics off: blocked taps no longer vibrate. On: they vibrate again.
- [ ] Sound effects off: silent. Master volume slider changes loudness.
- [ ] Larger text: Home, Settings and the level HUD stay readable with no text cut off.
- [ ] Reduce motion: World selector jumps instantly; no spinning Home cube.
- [ ] Assist: remove an arrow, when on: the level earns no stars (as designed).
- [ ] Privacy policy opens https://exit-vector-privacy-guide.lovable.app in the browser.
- [ ] Debug APK only: Settings shows Testing → Playtest. Release build: it does not.

## 6. Speed and battery

- [ ] Board rotation feels smooth (no visible stutter) on the largest level you have unlocked.
- [ ] Opening the Level map and scrolling all 100 levels is smooth; World 1–5 buttons jump correctly and the highlight follows.
- [ ] Opening a level takes under about 2 seconds.
- [ ] Ten minutes of play: phone is no more than warm, battery drop is reasonable (note the %).
- [ ] Test at least one lower-end phone (3–4 GB RAM) if you can borrow one.

## 7. Screen shapes

- [ ] Nothing important is hidden under the camera notch / punch-hole or the bottom gesture bar.
- [ ] Tall phone (20:9) and a shorter or wider phone (16:9 or a small tablet) both look right.
- [ ] Phone font size and display size set to Largest in Android settings: still usable.

## 8. TalkBack (accessibility)

- [ ] Turn on TalkBack. Home buttons read their names ("Play level …", "Daily puzzle", "Level map", "Settings").
- [ ] Settings toggles read their name and On / Off.
- [ ] Note anything that reads as "Button" with no name; the 3D board itself is not expected to be TalkBack-playable.

## 9. Release build only (Play Internal testing)

- [ ] Installs from the Play internal testing link under the final package `com.mohamedjebahi.exitvector`.
- [ ] No Playtest section in Settings.
- [ ] Version shown in Play matches `export_presets.cfg` (currently 0.3.0, code 3).
- [ ] Only the Vibrate permission is listed in the Play Console's App bundle explorer.
- [ ] Installing over a debug build is not possible (different signature); uninstall the debug build first. That is expected.

## Reporting

Send failures with the phone model, the step number above, and a screen recording. Fix, rebuild, and repeat the failed sections plus section 4 (saving).

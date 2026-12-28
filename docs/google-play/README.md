# Google Play

What the store page needs. The rules change: check them in the Play Console.

## Steps

1. Open a developer account in the [Play Console](https://play.google.com/console)
   (a one-time fee and an identity check).
2. Create the app: game, free, package `org.koijump.game` (it can never change).
3. Under *App signing*, use **the project's own key**, not a new one from Google.
   Otherwise players with the APK from GitHub cannot update from Play.
4. Upload the `.aab` from the release run's artifact `android-play` (see
   [EXPORTING.md](../EXPORTING.md)) to a **closed test**. Personal accounts opened
   after 13 November 2023 need
   [12 testers for 14 days in a row](https://support.google.com/googleplay/android-developer/answer/14151465)
   before they can publish.
5. Fill in the page and the forms below, then apply for production.

## Page

- **Name:** Koi Jump
- **Short description:** Leap up an endless waterfall and become a dragon. No ads.
- **Category:** Game, Arcade
- **Privacy policy:** <https://github.com/filobus97/koi-jump/blob/main/PRIVACY.md>
  (the repository must be public)
- **Icon (512 x 512):** `assets/art/brand/icon.png`
- **Feature graphic (1024 x 500):** [feature-graphic.png](feature-graphic.png),
  made by `tools/art/brand/make_store.py`
- **Phone screenshots:** from the `screenshots` build artifact, for example 01, 04,
  07, 09 and 55. Leave out the hidden characters.

**Full description:**

> A legend says that a koi strong enough to climb the great waterfall becomes a
> dragon. How high can yours leap?
>
> Bounce from rock to rock, from a quiet pond up to deep space. Collect golden
> scales, watch your koi change on the way up, and beat your own record.
>
> - Tilt, drag or use buttons: play the way you like
> - Nine places, each with its own look and mood
> - Collect fish with your golden scales and watch them swim in your own pond
> - Achievements, a leaderboard on your device, and a few secrets
> - Comfort options: larger text, high contrast, color blindness marks, reduced motion, game speed
>
> No ads. No purchases. No internet needed. No data collected. Free and open source.

## Forms

| Form | Answer |
|---|---|
| Ads | No |
| App access | Everything is available without a login |
| Data safety | No data collected, no data shared |
| Content rating | No violence, gambling, user content or purchases with money. Golden scales are earned by playing and cannot be bought. |
| Target audience | The owner's choice. Including children under 13 brings Google's Families rules. |

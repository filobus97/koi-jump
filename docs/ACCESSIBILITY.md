# Accessibility

Koi Jump needs one thing from the player: left or right. That makes it easy to
offer several ways to do it. Open **Settings** to change any option. Changes
apply at once and are saved in `user://settings.json`.

## Options

| Option | Choices | Helps with |
|---|---|---|
| Controls | Auto, Tilt, Drag, Buttons | Holding or moving the phone, fine finger movement |
| Keyboard and gamepad | Always on, in every mode | Adaptive controllers, desktop |
| Tilt sensitivity | 50% to 200% | Small range of motion, tremor |
| Invert tilt | On / off | Lying down, personal preference |
| Game speed | 60% to 100% | Reaction time |
| High contrast | On / off | Low vision, bright sunlight |
| Landing line | On / off (off at first) | Judging where the fish lands, above all with the larger forms |
| Reduced motion | On / off | Motion sickness, attention |
| Text size | 100%, 115%, 130% | Low vision |
| Music volume, effects volume, all sound | 0% to 100%, on / off | Hearing, sensory load |
| Vibration | On / off (phones) | Sensory load |
| Break reminder | On / off (on at first) | Long sittings, tired eyes and hands |

The **Buttons** mode shows two large left and right buttons at the bottom of the
screen. It needs no tilting and no dragging. Runs with any option count the same
for records and achievements.

High contrast, reduced motion and text size only work where a screen or sprite
reads the setting (see "Rules for new content").

The evolution meter tells progress by length and filled or hollow marks, never by
colour alone; with reduced motion it is still. The break reminder ignores presses
for a moment, so a tap or the Android back button meant for something else cannot
dismiss it.

The Tilt choice needs a tilt sensor. Where there is none (desktops, browsers),
dragging steers as well. With reduced motion the koi and other fish still move a
little in a run (less wobble, not none); the Fish Pond preview stands still.

The gamepad's B (or Esc) closes screens, resumes from the pause menu and leaves
the results for the main menu, though not in the first moment after they appear.
The Android back button with the initials showing confirms them and stays.

Cat mode (in your pond) locks the screen on purpose. It is left by holding the
paw for 0.8 seconds and then dragging it, without lifting, into the circle; the
keyboard and gamepad alternative is to hold Esc or B for 1.5 seconds. A ring
shows the hold, and the circle and its dotted track differ by shape, not only
colour. The note before it says how to leave. With reduced motion the fish are
slower and do not dart; nothing flashes. On a phone the system's Home gesture
still works; app pinning (Android) or Guided Access (iOS) blocks it.

## How this maps to the guidelines

| Guideline | What we do |
|---|---|
| [WCAG 2.5.4 Motion Actuation](https://www.w3.org/WAI/WCAG22/Understanding/motion-actuation) | Drag and Buttons modes replace tilt and switch it off |
| [WCAG 2.5.7 Dragging Movements](https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/) | Buttons mode and the settings screen need no dragging |
| [WCAG 2.5.8 Target Size](https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/), [Android 48 dp](https://support.google.com/accessibility/android/answer/7101858) | Settings buttons are at least 92 px in a 720 px wide layout (about 48 dp on a common phone); steering buttons are about 320 x 200 px |
| [WCAG 2.3.1 Three Flashes](https://www.w3.org/TR/WCAG22/#three-flashes-or-below-threshold) | Rule: never more than three flashes per second |
| [WCAG 2.3.3 Animation from Interactions](https://w3.org/WAI/WCAG21/Understanding/animation-from-interactions) | Reduced motion option |
| [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/) | Game speed, separate volumes, alternative controls, sensitivity, no information by colour alone |
| [Xbox Accessibility Guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/guidelines) | Text size (101), contrast (102), input (107), motion (117) |
| [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/accessibility) | Vibration and motion can be turned off |

The mapping is based on search summaries of these pages, not on a full audit.
The game has not been certified against any of them.

## Rules for new content

- Do not show anything by colour alone: add a shape, pattern, icon or text.
- Aim for a contrast of 4.5:1 for text and 3:1 for platforms, pickups and the koi
  against every background, including space.
- No more than three flashes per second, and no full-screen flashes.
- High contrast: clear dark and light outlines, calmer background.
- Reduced motion: less wobble, no flashes, screen shake, parallax drift or
  screen-wide fades. Keep the motion that is needed to play.
- Text size: multiply font sizes by `Settings.text_scale` and check the largest.
- Touch targets: at least 92 px high.
- Sound and vibration are never the only signal.

## Known gaps

- **Screen readers:** not tested. The engine supports them since Godot
  [4.5](https://godotengine.org/releases/4.5/), but the game's own drawings and
  the climb itself are not described to TalkBack or VoiceOver.
- The game does not read the phone's own "remove animations" or font size
  settings. Set the options in the game.
- No key remapping (the system or adaptive controller software can remap).
- No pause-free assist such as auto-steering or "no falling".
- English only.
- Not yet tested with disabled players or on a range of devices.

## Next steps

1. Play each control mode on real phones; adjust button size and position.
2. Check contrast on screenshots of every biome, with a colour-blindness filter.
3. Let players move or resize the steering buttons.
4. Consider an assist option that returns the koi to a platform after a fall.
5. Re-check screen reader support when moving to Godot 4.5 or later.

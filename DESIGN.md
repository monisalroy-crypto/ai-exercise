# DESIGN.md: how AI Exercise looks, reads and behaves

The single source of truth for the app's look and feel. Every new or changed screen follows it.
The code side lives in `lib/core/theme.dart`. If this file and the theme disagree, fix one of them in the same change.

Style name: **fresh and bright** (chosen by the user in December 2026, replacing "calm and clean"). The app is for a whole family, from a 7-year-old to a grandparent, used
with sweaty hands, tired eyes and sometimes pain. Calm, clear and kind beats clever.

## 1. Principles (in priority order)

1. **Safe first.** Safety messages are calm, short and firm. The "Stop and get help" path is always one tap away during a workout.
2. **One main job per screen.** Each screen has one obvious main action, a filled button at the bottom or top. Everything else is quieter.
3. **Plain words.** Write for a 12-year-old reader. No jargon on first view (see section 6).
4. **Show the next step, hide the rest.** Advanced options (full macros, plate maths, coach tools, numbers) start hidden and are switched on in Settings or behind "More".
5. **Forgiving.** Save automatically. Prefer undo to "Are you sure?". Confirm only for things that delete data, send data off the phone, or can't be undone.
6. **Hands-free during exercise.** Big timer, voice cues, large controls. Nothing during a set needs precise tapping.
7. **Same pattern everywhere.** The same action looks the same and sits in the same place on every screen.
8. **Teach in context.** A one-line tip the first time a feature appears. No long tours.
9. **Kind and honest.** Explain *why* the app suggests something. No shame, no guilt streaks, no "You're crushing it!" filler. Body-positive: never comment on looks.
10. **Private by default.** Nothing leaves the phone unless the person taps a clearly named button that says where it goes.

## 2. Colour

- Seed colour: **clear blue `#1E4FD8`**, Material 3 `ColorScheme.fromSeed`, `DynamicSchemeVariant.fidelity`. The
  `tertiary` roles come from a **teal `#0E7C8C`** seed, so blue and teal sit together like the exercise demos.
- The big "today" card on Today is the one place with a gradient: blue to teal, white words, a white main button
  (`HeroColors` in `theme.dart`, fixed values checked for 4.5:1). Easy-to-read and high contrast use solid deep blue;
  kids get a sunny yellow button.
- Use only `ColorScheme` roles, never hard-coded colours (exceptions: white behind QR codes; white, black and the green/orange
  skeleton drawn over the live camera picture, which must stay readable whatever the camera shows; the food-group colours
  on the kids' plate, which always sit next to their names; and the exercise demos, which use the fixed blue
  `DemoPalette` in `theme.dart`: a see-through glowing body with skeleton and joint dots on a dark blue grid, the same in
  light and dark mode, chosen by the user in December 2026).
- Background `surface`; cards `surfaceContainerLowest` (white) with a 1 dp `outlineVariant` edge in light mode,
  `surfaceContainerLow` in dark mode; navigation bar the same as cards, with a `secondaryContainer` pill.
- `primary` for the one main action. `secondaryContainer` for helpful status cards (illness, programs).
  `tertiaryContainer` for "today is different" states (flare-up, travel). `error` / `errorContainer` only for safety and real problems.
- Dark mode follows the phone by default. High contrast uses `contrastLevel: 1.0`; the easy-to-read look uses 0.5.
- **Never use colour alone** to carry meaning: pair it with an icon or words (for example a red icon *and* "Stop").

## 3. Type

- Material 3 default type scale (Roboto on Android). Headings `w600`; `headlineMedium` letter spacing -0.5.
- Text follows the phone's font size and the app's own text size setting (1.0 to 2.0). Layouts must not clip at 2.0: use `Wrap`, scrolling and `maxLines` with ellipsis only for secondary text.
- Body text is at least `bodyLarge` on workout and safety screens.
- Sentence case everywhere. No ALL CAPS.

## 4. Shape, spacing and size

| Token | Value |
| --- | --- |
| Card corner radius | 24 |
| Button corner radius | 18 |
| List tile and text field radius | 16 |
| Chip radius | 12 |
| Spacing scale | 4, 8, 12, 16, 20, 24, 32 |
| Screen padding | 16 (lists), 20 (sheets and focused screens) |
| Filled button min height | 56 |
| Outlined button min height | 52 |
| Smallest touch target | 48 × 48 dp |
| Navigation bar height | 72 |

- No shadows (elevation 0). Separate things with surface tone, a thin card edge and spacing.
- Kids' look: card radius 32, button radius 30, chip radius 20. Easy-to-read look: 2 dp card edges in `outline`.
- Bottom sheets: drag handle on, wrapped in `SafeArea`, padding `20, 0, 20, 20`.
- Lists leave 96 dp at the bottom when a floating button is present.

## 5. Components and patterns

- **Main action:** `FilledButton` (full width on focused screens). **Second action:** `OutlinedButton` or `FilledButton.tonal`. **Low-key:** `TextButton`.
- **Danger action** (call emergency, delete): `FilledButton` with `error` / `onError`, and the words say exactly what happens ("Call emergency (911)", "Delete Sam's data").
- **Choices of 2 to 3:** `SegmentedButton`. More: list with radio or chips.
- **Status cards** on Today: icon + title + one sentence + at most two buttons.
- **Confirm dialogs:** title is a question ("Remove your coach's plan?"), body says the result, buttons are "Cancel" and the verb.
- **Sharing:** always show what will be sent before the share sheet opens, with switches to leave parts out.
- **Empty states:** one sentence on what goes here and one button to add the first item.
- **Icons:** Material Symbols, outlined style. Every icon-only button has a `tooltip`.
- **App icon** (phone and watch): a white heart outline with a pulse line on a blue-to-teal gradient (`#2A5BE8` to
  `#0E8C9C`), picked by the user in December 2026. The white layer doubles as the themed (monochrome) icon.
- **Images and charts:** every one has a `semanticsLabel` or a text summary next to it.
- **Finding things:** Today shows only what matters now (safety and check-in cards when due, today's workout, the
  week, the goal, two picks for the person's goal) and ends with a link to **Explore**. Explore (5th tab,
  `lib/domain/explore.dart`) lists every feature in plain groups with a search box. A new feature gets an Explore item
  (with search words and age limits) rather than another card on Today.
- **Section headers:** sentence case, `titleSmall` in `primary`, marked as headers for TalkBack.

## 6. Words

| Say | Don't say |
| --- | --- |
| How hard did that feel? (0 to 10) | RPE |
| Warm-up sets | Ramp, feeder sets |
| Pain check | Pain-monitoring model |
| Talk to your doctor | Abnormal, diagnose, treat |
| Your coach's plan | Prescription |
| Make a backup | Export database |

- Lead with the action or answer. One idea per sentence. Numbers as digits.
- Medical-device boundary: describe, don't diagnose. Never pair a disease name with a threshold as a verdict. Use "talk to your doctor" instead of "abnormal".
- Kids' mode (under 13): shorter sentences, "a grown-up" instead of "a parent or guardian", no calories or body numbers.
- No-numbers mode: hide calories, weight and body measurements everywhere, including charts and reports.

## 7. Modes

- **Look by age** (`AppLook`, per profile, changeable in Settings > Display > Look; "Match my age" is the default):
  under 13 the kids' look, 65 and over the easy-to-read look (text at least 1.3x, stronger contrast, simple mode
  ticked at setup), everyone else the standard look. Every screen must pass the design audit in all of them.

- **Simple mode:** bigger text, fewer choices, read-aloud on, one exercise per screen.
- **Seated only:** only chair versions are offered.
- **Kids (under 13):** playful but not childish, capped sets, no streak pressure, parent-managed settings.
- **Senior (65+):** balance support reminders, chair options visible, slower pacing in voice cues.

## 8. Accessibility checklist (WCAG 2.2 AA)

- Text contrast at least 4.5:1 (3:1 for large text and icons). Use theme roles and it holds in both themes.
- Touch targets at least 48 dp, with 8 dp between them.
- Works with TalkBack: every control has a label; reading order matches the visual order.
- Works at 200% text size and in landscape.
- No timing that can't be paused. Timers can be paused or extended.
- Motion: respect "Remove animations" in phone settings.

## 9. Done means

A screen is done when it passes the checklist in `.claude/skills/design-check/SKILL.md`, its widget test covers
the main action, and `flutter analyze` is clean.

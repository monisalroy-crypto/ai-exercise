---
name: design-check
description: Use when building, changing or reviewing any screen, widget, dialog or user-facing text in this Flutter app, to keep the fresh-and-bright look and plain language consistent with DESIGN.md.
---

# Design check for AI Exercise

The rules live in `DESIGN.md` at the repository root, and the code side in `lib/core/theme.dart`.
Read `DESIGN.md` before writing UI. This skill is the checklist to run against it.

## When building a screen

1. Name the screen's one main action. Make it the only `FilledButton` (danger actions excepted).
2. Use theme roles (`Theme.of(context).colorScheme`, `textTheme`) and the theme's shapes. Never hard-code colours,
   radii or font sizes; if a new token is needed, add it to `theme.dart` and `DESIGN.md` together.
3. Write the words with section 6 of `DESIGN.md`: plain, short, sentence case, no jargon, no medical verdicts.
4. Decide what's hidden by default (advanced options, numbers in no-numbers mode, kids' mode differences).
5. Add a widget test for the main action.

## Review checklist (go through every item for each changed screen)

- [ ] One obvious main action; no second filled button competing with it.
- [ ] Only `ColorScheme` roles; meaning never carried by colour alone.
- [ ] Touch targets at least 48 dp; icon-only buttons have a `tooltip`.
- [ ] Every image, chart and QR code has a `semanticsLabel` or nearby text summary.
- [ ] Layout survives text size 2.0 and a 360 dp wide phone (no overflow; use `Wrap` and scrolling).
- [ ] Words: plain language, sentence case, says what happens; no "abnormal", "diagnose", "prescribe".
- [ ] Confirm only for delete, send-off-phone or irreversible actions; the dialog says the result.
- [ ] Anything that leaves the phone shows what is sent first and names where it goes.
- [ ] Kids (under 13), seniors (65+), simple mode, seated-only and no-numbers mode still make sense.
- [ ] Safety path ("Stop and get help") still reachable where exercise happens.
- [ ] Works in light, dark and high-contrast themes.

## How to check quickly

- Search the diff for `Color(0x`, `fontSize:`, `BorderRadius.circular(` outside `theme.dart`: each hit needs a reason.
- Search new strings for jargon from section 6 of `DESIGN.md`.
- Run `flutter analyze` and the widget tests for the changed screens.

Report findings as a short list: screen, problem, fix. Fix what's in scope; add the rest to `docs/PLAN.md`.

# AI Exercise

Personal and family fitness coach for Android.

- **Install:** [docs/INSTALL.md](docs/INSTALL.md)
- **Plan and roadmap:** [docs/PLAN.md](docs/PLAN.md)

## What works now (Phase 1, first build)

- Profile setup with a health safety check, conditions and physiotherapy areas
- Weekly plan that adapts to age (children, adults, seniors), goal, equipment and conditions
- 40+ exercises: strength, cardio, balance, physiotherapy (knee, hip, back, shoulder, neck, ankle, wrist) and stretches
- Guided workout session with timers
- Live camera form check with rep counting and spoken cues for squat, push-up, lunge, plank, sit-to-stand, glute bridge and front arm raise
- Food log with calorie and protein targets (no calorie targets for under-18s)
- Streaks, badges and progress
- Material 3 with light and dark mode, large text option, encrypted on-phone storage

Not medical advice. Follow your doctor's or physiotherapist's advice first.

## Development

Flutter 3.50 / Dart 3.14. `flutter test` runs the tests. Pushing to `main` builds the APK on GitHub Actions.

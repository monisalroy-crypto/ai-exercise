# AI Exercise: plan and roadmap

A personal and family fitness coach for Android. It estimates body type from photos,
takes each person's conditions into account, builds an exercise and physiotherapy plan,
watches exercises through the camera to check form, tracks food, and keeps people motivated.

> **Not medical advice.** The app gives general fitness guidance. Anyone with an injury,
> a health condition, or a physiotherapy programme should follow their doctor's or
> physiotherapist's advice first.

## Confirmed requirements

| Topic | Decision |
|---|---|
| Platform | Android phone |
| Users | You plus family members, all ages, each on their own phone |
| Conditions | Both: injuries and health issues typed in, plus what the app measures (form, mobility, Health Connect data) |
| Standard | Modern: Material 3, dark mode, accessibility, privacy-first, current Android target SDK, tests |
| Code | Private GitHub repository `ai-exercise`; Claude builds it, you install it |
| Motivation and all ages | All of: personal why, small wins, habit anchors, choice, positive feedback, forgiving streaks, mood check-ins, family encouragement, age safety limits, chair/bed versions, simple mode, languages and captions, kid mode, healthy body image |
| Extras | All of: safety screen, pain check, adaptive plan, voice coaching, rep replay, progress photos, Health Connect, meal suggestions, recovery routines, offline, weekly summary, physiotherapy |

## Assumptions (please correct if wrong)

- Each family member uses the app on **their own phone** (confirmed). Optional family
  sharing comes in Phase 3. A parent can add a child profile on their own phone.
- Children's profiles are managed by a parent, and nothing is uploaded.
- Camera video is processed on the phone and is never saved or uploaded. Rep replay saves
  only skeleton points, not video.

## Technical approach

- **Flutter** (Dart), latest stable at build time, Material 3 with light and dark themes.
- **Pose detection on the phone** with Google ML Kit / MediaPipe Pose (33 body points).
  Form rules are joint-angle checks per exercise (for example knee angle, hip sag, knee over toe).
- **Local encrypted database** (SQLite with SQLCipher) per profile. Works offline.
- **Health Connect** for steps, sleep and water.
- **Text-to-speech** for voice coaching, local notifications for reminders.
- Target the Android API level Google Play currently requires (API 36 / Android 16 as of 2026).
- Clean architecture (features split into data, domain, UI), unit tests for form rules and
  plan logic, widget tests for key screens, GitHub Actions build.
- Accessibility: large text, high contrast, screen reader labels, a "simple mode" for seniors
  and children.

## Roadmap

### Phase 1: core app (first usable version)
1. Profiles: name, age, height, weight, goal, parent-managed child profiles. **(done)**
2. Safety screen: short questionnaire (based on PAR-Q+ style questions) that flags when to see a doctor first. **(done)**
3. Conditions: pick or type injuries and health issues; they filter out unsafe exercises. **(done)**
4. Body scan: front and side photo, rough proportions and posture estimate (approximate). *(next)*
5. Exercise library with age-appropriate options: strength, cardio, low impact, balance and
   fall prevention for seniors, and physiotherapy exercises for knee, hip, back, shoulder,
   neck, ankle and wrist. **(done)**
6. Plan builder: weekly plan from goal, age, conditions and equipment, with rest days and
   mobility/recovery routines. **(done)**
7. Live form check with voice cues for a first set of moves: squat, push-up, lunge, plank,
   sit-to-stand, glute bridge, shoulder raise. Rep counting and form score. **(done, needs testing on your phone)**
8. Food log: typed entries, daily calorie and protein targets. **(done)**
9. Motivation: streaks and badges **(done)**, daily reminders *(next)*.
10. Home equipment checklist: dumbbells, kettlebell, water bottles or a loaded backpack, resistance band,
    pull-up bar, stairs or a step, skipping rope, chair, mat. The plan picks exercises for what you have,
    and conditions always win over equipment. **(done)**

### Phase 1b: motivation and all ages (next up)
Motivation, based on habit and behaviour-change research:
- **Personal "why":** ask each person their reason at setup and remind them of it on the Today screen and in reminders.
- **Small wins:** a "starter" 2 to 5 minute session for new or low-energy users, growing week by week.
- **Habit anchors:** reminders tied to a routine ("after I brush my teeth, I'll do 5 squats").
- **Choice and control:** swap any exercise for a safe alternative the plan allows.
- **Positive feedback:** praise effort and consistency, not only results.
- **Forgiving streaks:** one missed day a week does not reset the streak.
- **Mood check-in:** ask how you feel before a session and offer a lighter version on low-energy days.

All ages and accessibility:
- **Age-based safety limits:** already in the plan builder (no heavy weights or high intensity for children, low impact for seniors); add a **fall-risk check** for seniors at setup.
- **Chair and bed versions** of exercises for limited mobility, with a "seated only" option.
- **Full simple mode:** big buttons, large text, voice guidance for every step, fewer screens.
- **Kid-friendly mode:** game-style challenges and badges, no calorie counting and no body-weight focus.
- **Healthy body image:** language rules across the app: no shaming words, focus on strength, energy and mood, not looks. Weight is optional to show.

### Phase 2: smarter coaching
10. Pain check after each workout; eases or swaps exercises that hurt.
11. Adaptive difficulty from reps, form scores and missed days.
12. Rep replay: skeleton-only replay of bad reps.
13. Progress photos and measurements with monthly side-by-side.
14. Health Connect: steps, sleep, water.
15. Weekly summary: wins and one focus for next week.
16. Backup and export (local file).
17. **Multiple languages**, starting with the app text and voice cues; captions for any exercise videos we add.

### Phase 3: extras
18. Meal suggestions matching calorie and protein targets.
19. Food logging by photo or barcode.
20. More exercises with form checks.
20b. Camera equipment scan: point the phone at your room and the app suggests what equipment it sees (you confirm).
21. Optional family sharing between phones (each person keeps their own data).
22. **Family encouragement:** send cheers and join optional friendly challenges with family members.

## Honest limits

- Body type from photos is an estimate; it cannot measure body fat accurately.
- Form checking needs the whole body in frame, good light and the phone propped up 2 to 3 metres away.
- Physiotherapy content is general; it does not replace a physiotherapist's programme.

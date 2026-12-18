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
4. Body scan: front and side photo, rough proportions and posture estimate (approximate). Adults only, opt-in. *(moved to 1b)*
5. Exercise library with age-appropriate options: strength, cardio, low impact, balance and
   fall prevention for seniors, and physiotherapy exercises for knee, hip, back, shoulder,
   neck, ankle and wrist. **(done)**
6. Plan builder: weekly plan from goal, age, conditions and equipment, with rest days and
   mobility/recovery routines. **(done)**
7. Live form check with voice cues for a first set of moves: squat, push-up, lunge, plank,
   sit-to-stand, glute bridge, shoulder raise. Rep counting and form score. **(done, needs testing on your phone)**
8. Food log: typed entries, daily calorie and protein targets. **(done)**
9. Motivation: streaks and badges **(done)**, reminders *(1b)*.
10. Home equipment checklist: dumbbells, kettlebell, water bottles or a loaded backpack, resistance band,
    pull-up bar, stairs or a step, skipping rope, chair, mat. The plan picks exercises for what you have,
    and conditions always win over equipment. **(done)**

### Phase 1b: safety rails and staying power (in progress, first part shipped)
Research (see `research/Fitness app feature ideas.md` in project files) shows most people stop using
fitness apps within two weeks, so safety and staying power come before new extras.

Safety rails:
- **"Stop and get help" card + safe mode:** always-visible warning signs (chest pain or pressure, fainting,
  unusual breathlessness, palpitations, sudden severe headache, new numbness or weakness, calf pain or swelling). **(done)**
  Reporting one stops the session and keeps the profile in gentle mode until the person confirms they saw a clinician. **(done)**
- **Traffic-light pain rule** after each session: 0-3 fine; 4-5 OK if it settles in 24 hours; above 5 or worse next
  morning makes it easier; sharp, locking or nerve pain means stop and get checked. **(done)**
- **Fall-risk check for 65+** at setup ("have you fallen in the past year?", fear of falling, steadiness). **(done)**
- **Mood check-in** before sessions: lighter session on low-energy days; shows crisis resources if answers suggest
  persistent low mood or self-harm. **(done)**
- **Healthy body image rules:** no shaming words; behaviour-first dashboard (minutes, sessions, strength days).
  Weight, body estimate and photos are opt-in and hidden, and switched off for children.

Staying power:
- **Personal "why"**, shown on Today and in reminders, especially after week 4 when badges lose their effect. **(done on Today)**
- **If-then action plans:** day, time, place, anchor ("after coffee") and a backup ("if it rains, 10-minute chair routine"). **(done)**
- **Goals from each person's own baseline**, growing 10-20% at a time, plus a **starter 2-5 minute session**. **(starter session done)**
- **Exercise snacks:** 1-3 minute bursts (stairs, brisk walk, sit-to-stands) that count toward goals. **(done)**
- **"Could you do 2 more?" effort check** after each set, plus talk-test labels; adjusts next session. **(check done; auto-adjust in Phase 2)**
- **Forgiving streaks:** one missed day a week does not reset the streak. **(done)**
- **Smarter reminders:** at most one a day, timed to when the person usually exercises; "welcome back" lighter plan
  after 3+ missed sessions, never shaming. **(done: opt-in in Settings)**
- **Choice and control:** swap any exercise for a safe alternative **(done)**. **"Why this?"** line on every suggestion **(done)**.
- **Positive feedback** that praises effort and consistency.

Camera and logging:
- **No-camera mode** (permanent choice), a visible **camera on / paused** indicator, plain "processed on your phone,
  never uploaded" wording, and a **setup helper** ("step back", "more light"). Live cues shown as suggestions. **(no-camera mode and indicator done)**
- **Fast logging:** "same as last time", a rest timer with +30s/-30s that keeps running in the background,
  "log other activity" (walk, gardening, sport, physio visit), and a clear "Saved" summary after each session. **(done)**

All ages and accessibility:
- **Chair and bed versions** of exercises, with a "seated only" option. **(chair versions and seated-only done)**
- **Full simple mode:** big buttons, large text, voice guidance for every step, fewer screens.
- **Kid-friendly mode:** game-style challenges, no calories, weight or photos; no tracking for ages 5-8. **(done for under-13s: "mission" wording, stars, rainbow food game that keeps only today, no calories or body scan)**
- **Body scan** (from Phase 1, item 4): adults only, opt-in, neutral wording.

### Next up (approved order, December 2026)
Audit safety fixes are done: doctor's OK required after chest pain or "supervised only"; swaps can't exceed the
allowed level; sharp pain pauses that exercise until reviewed; storage never falls back to unencrypted and never
deletes data without asking; form score shows "not checked yet"; body scan says "not enough data"; watch data
can't load into the wrong profile; sessions saved to Health Connect by type; calories use workout days.

1. **Privacy and reliability:** encrypted backup and restore, a PIN for each profile, encrypted progress photos,
   full profile data deletion, data migrations. Then switch to a private signing key (key kept as a GitHub
   secret, never in the repo; one reinstall after backing up).
2. **Workout basics:** pause and resume, exercise history, personal records, difficulty progression.
3. **Accessibility:** text size and contrast, screen reader labels, instructions when the camera isn't used.
4. **Reports:** weekly and monthly summaries and a 1-page PDF for a doctor or physio.
5. **From the audit's section 4 (user approved):**
   - AI trainer: camera check for 30 to 50 exercises, rep quality, tempo, range of motion, calibration, live voice feedback.
   - Daily readiness from sleep, recent exercise, resting heart rate, fatigue and soreness (a wellness estimate).
   - Physio mode: exercises your clinician prescribes, rehab goals, pain history, movement measurements, reports.
   - Family: parent and child access, family challenges, shared goals.
   - Nutrition: regional and Indian food library, barcode, meal planning, grocery lists, portion help, meal photo.
   - Muscle coverage map.
6. **Also approved from the user's list:** symptom insights, real-life wins, weekly consistency counting recovery,
   more demos for physio and seated moves, hands-free voice commands.
7. **Later:** sleep, heart-rate zones and HRV once watch data is tested; food photo when kaggle.com and
   fdc.nal.usda.gov are allowed.

**Status (6 December 2026):** items 1 to 6 are built, except the signing key switch (ready; the user postponed it).
Shipped: backup/restore, PIN, encrypted photos, deletion; pause/resume, history, personal bests, progression, effort
rating; text size, contrast, read aloud; weekly/monthly reports and doctor/physio PDF; symptom patterns, real-life
wins, "weeks on goal"; daily readiness check; muscle map; physio mode (own programme, rehab goal, measurements);
15 more demos; Indian food library (239 foods from Katori CC BY 4.0 and IFCT 2017); family team challenges via shared
codes; camera check now covers 20 exercises (audit target 30 to 50, so more to add). Still to do from the list:
hands-free voice commands, barcode, meal planning and grocery lists, tempo and range-of-motion feedback.

### Phase 2: smarter coaching and family health
- **Shipped so far:** Health Connect link (opt-in, one profile per phone): steps today, resting heart rate and watch workouts
  count toward streaks and the weekly WHO guideline meter; app sessions are saved to Health Connect.
- Adaptive difficulty from effort ratings, reps, form scores, pain and missed days; automatic warm-up/cool-down
  and gradual volume increases; exercise rotation every 2-4 weeks; benchmark tests at start and end of each block.
- **Weekly guideline meter by age** (WHO): adults 150-300 active minutes + 2 strength days; 65+ add balance on 3 days;
  children about 60 minutes a day. Replaces a plain weekly summary.
- **12-week balance programme for 65+** with optional camera-timed tests (chair stand, Timed Up and Go, one-leg stand)
  shown as estimated trends, not clinical scores.
- **Condition pathways:** staged programmes with warning signs for knee/hip osteoarthritis, low back pain,
  type 2 diabetes and COPD, with "graduate or maintain" mode. Heart disease stays "see your clinician first".
- **Pelvic-floor module** and a **pregnancy/postpartum flag** with guideline stop signs and a staged return.
- **Blood-pressure-friendly wall-sit programme**, only when blood pressure is controlled, with "keep breathing" cues.
- **Estimated range of motion** (e.g. knee bend) as a weekly trend with a target band; adjustable depth thresholds
  for seniors and physio.
- **"Reschedule my week"** button (busy, sore, sick, travelling) and equipment/location profiles (home, gym, hotel, chair).
- Rep replay (skeleton only). Progress photos and measurements (adults, opt-in).
- **Google Health Connect:** read steps, sleep, water, heart rate, weight and workouts recorded by other apps
  and watches; write finished workouts back so they show up in other apps. Graded step goals from baseline.
  Any smartwatch whose own app syncs to Health Connect feeds in this way, without a separate watch app.
  **Your watch: Pixel Watch 5.** It syncs to the Google Health app on the phone. The plan is to read its data
  through Health Connect once Google Health shares it there (to be confirmed on your phone: which data types it shares).
  If a type is missing, fall back to reading it directly on the watch from the Wear OS app.
- Backup with visible "last backed up" date; export to CSV/JSON; import from other workout apps.
- Printable report for a physio or doctor (pain trend, range of motion, adherence).
- **Multiple languages** for app text and voice cues; captions for any exercise videos.

### Phase 3: extras
- **Food guardrails first:** "no-numbers" mode (plate model), calorie floor, "life happened" option, and an
  onboarding question that hides calories, weight and photos for anyone with eating-disorder history.
- Meal suggestions matching targets; offline food database (USDA subset) and barcode lookup.
- Photo food logging that shows a **range** and asks you to confirm the portion (photo estimates miss about a third).
- **Kids' camera mini-games** ("pop the bubbles", "freeze dance", "mirror me") with a parent-and-child two-person mode.
- More exercises with form checks; camera equipment scan of your room (you confirm what it finds).
- Optional family sharing between phones; **family team challenges** ("together we walk to Grandma's town")
  and cheers, plus "you vs your last week". No rankings between family members.
- **Wear OS watch app** (targets Pixel Watch 5 first): start a workout, see the current exercise, rep count and rest timer on the
  wrist, and live heart rate. Likely written natively because Flutter watch support is still early.
- Later, once the tools mature: on-device AI to phrase summaries and parse food text, home-screen widget,
  lock-screen workout progress, voice commands.

### Added December 2026 (from sites the owner shared, all in our own words)
- About 6,000 everyday foods (USDA SR Legacy via TempoLife, CC-BY-4.0) and meal plans across six cuisines.
- 44 more exercises (physio, home strength, stretches) with outline demos; 100 exercises in total.
- Library: tap a muscle on the body, filter by type, equipment and difficulty, "only moves that suit me".
- Coach and physio mode (Dec 12, owner chose file/QR, no server): Settings > Coach mode lets a coach on their own phone add clients, build a weekly plan (exercise, sets, reps or hold, notes), and send it as a QR code, message code or JSON file. Client: Progress > My coach or physio > scan, paste or open; preview warns about moves the app would avoid; coach days replace the app's days (warm-up, cool-down and safety rules stay; paused for pain or flare-ups; pain-paused moves left out). Client sends a progress file (sessions since the plan, set by set, effort, form, pain check-ins; no food or photos); coach opens it to see adherence and each exercise set by set.
- Tracking (Dec 12): reps and weight for every set (kg or lb), heaviest and progress per exercise (Progress > History), workout details per session; Food tab can go back to earlier days and log food on them, 7-day averages; Progress > Trends and charts: calories, protein, sessions and minutes per week, weights lifted, body weight log (updates the profile weight). No calorie or weight charts for children or no-numbers profiles.
- Chair exercises (Dec 12): 19 more moves done sitting on a chair (arms with dumbbells or a band, core, legs, seated cardio, seated stretches), each with an outline demo on a chair; 61 chair moves in all. Library has a "Sitting on a chair" filter. The Chair fitness program now has three sessions: arms and core, legs, cardio and stretch (dumbbell and band moves fall back to no-equipment versions).
- Food photo (build-66): Food > Add food > Take a photo. Google's free AIY food model (Apache 2.0, 2,023 dishes, downloaded and checksum-checked by CI, runs offline, photo not kept) guesses the dish; the person picks the closest match from the food list and sets the portion. The model lacks some common dishes (plain pizza, biryani, dosa) and leans North American; only about 1 in 4 of its dishes has a close match in the food list.
- Online food checks (opt-in, off by default, Settings > Online food checks): USDA FoodData Central search (public domain; only search words sent; shared DEMO_KEY allows about 10 searches an hour, or the person's own free key), and Google Gemini photo estimates with the person's own free AI Studio key (adults 18+ only per Google's terms; photo sent only on tap; free-tier data may be used by Google). Keys stay in encrypted app storage; never in the repo.
- Camera form check on 123 of 189 exercises (was 30). Not checked: hand, wrist, ankle and neck moves, holds with no visible movement, twists and spine curls, arm moves toward or away from the camera, small face-down lifts, some floor stretches, and rope skipping. New checks' thresholds are untested on real people.
- Real-video slots: `assets/videos/<exercise_id>.mp4` replaces the animation (docs/VIDEOS.md).
- Muscle pairing: 4 days = upper/lower, 5-6 days = three-way split; 1-3 days full body.
- Skill paths (11 ladders) and 8 ready-made programs; both go through the plan's safety checks.
- Tools: heart zones, water, one-rep max, calories/protein, BMI, body fat (adult-only; hidden in no-numbers mode).
- Tester guide (docs/TESTING.md) and Settings > Send feedback (share sheet only).
- Signing key switch: postponed by the owner until development is finished.

### Approved 12 December 2026: gaps from the "missing ideas" research
Source: /mnt/project-files/research/Missing fitness app ideas.md (owner said "plan all"). Build in this order.
Items marked (check) need a source or phone test before they ship.

**A. Safety, privacy and reliability first**
1. Gemini food photos: off (or paid key only) in the UK, EU and Switzerland; show Google's "human reviewers may
   read" sentence on the opt-in; blocked while a child profile is active; strip photo location and other hidden
   data before sending, and never send the original if resizing fails (check that location is removed).
2. Android developer verification (worldwide 2027): register a free limited-distribution account (up to 20
   devices). Timing of the signing key switch stays the owner's call.
3. Coach and physio files: preview of what is shared with per-item opt-out; optional password; check incoming
   plans (version, no unknown fields, volume caps); "last updated" date; "remove my coach"; on the coach's phone,
   PIN-locked client data, delete per client, auto clean-up of inactive clients. Under-18 coach links need a
   parent's OK and show the child a "your coach can see your progress" badge.
4. Children: never read or write Health Connect for a child profile (enforced in code).
5. Red flags: heat illness signs and a 30-minute recheck timer; hot-day reminder before outdoor or hard sessions;
   one-tap emergency call (opens the dialler); optional emergency info card readable without the PIN; child
   warning signs, "stop and tell an adult" (check wording).
6. Sick-day rule: wait 1 day after fever ends, rebuild over as many days as were missed, stop if fever or
   breathing problems return.
7. Pacing mode for people who crash after exertion: no automatic progression, capped sessions, "did you crash?"
   check 24 to 48 hours later.
8. Diabetes safety, type 1 and type 2: blood sugar range before exercise, fast sugar reminder, late lows, foot
   checks (check thresholds against current ADA standards).
9. Reliability: "reminder health" row in Settings; reschedule after updates and time-zone changes; background rest
   timer; "new version available" check against GitHub with a backup first; refuse to open data from a newer version.
10. Wording check for medical-device rules (no "abnormal", "diagnose", disease names next to numbers).
11. Clean tester feedback of health data before sharing.
12. Confirm whether the 4 to 6 weekly over-training and under-eating check from the first report was built.

**Status of A (12 December 2026):** built: 1 (Gemini region rule, hidden photo data removed, warning, adults
only), 3 (preview with opt-out, optional password, version and volume checks, plan age, remove coach, parent OK
and badge for under-18s, quiet-client clean-up; the coach's data sits behind the app PIN), 4, 5 (emergency call,
heat help with 30-minute recheck time, child signs, emergency info card optionally on the PIN screen),
6, 7, 8 (type 1 and 2, thresholds from ADA Standards of Care 2025), 9 (reminder health row, update check,
newer-data guard; reboot and app-update rescheduling already existed), 10 (no risky wording found), 11 (feedback
hint), 12 (energy check was not built before; now built). Still open: 2 (registration is the owner's step,
needs their Google account), automatic hot-day reminder (needs weather data; heat help is on the Stop card),
background rest timer that runs with the app closed, password-locked plan files (progress files can be locked).

**B. High-value features**
1. Bone-builder programme (osteoporosis and low bone density) and a "bone day" tag for kids (WHO: 3 days a week).
2. "Sitting less" line on the weekly meter with an optional stand-up nudge inside the one-reminder-a-day limit.
3. Coach upgrades: check-in questions (up to 10), adherence % with pain and low-engagement flags, comments per
   exercise, plan templates, weekly coach note on Today, daily physio reminder on by default.
4. Physio scores: Patient-Specific Functional Scale, grip strength (typed in), timed 5 chair rises, with "talk to
   your doctor" below published cut-offs; added to the doctor PDF.
5. Tendon programme (Achilles, kneecap, elbow, hip, shoulder) with its own pain allowance.
6. Gym logging: supersets and circuits, warm-up and drop sets, plate calculator, warm-up ramps, per-set rest
   times, exercise notes, favourite routines, fix the camera's rep count after a set, lighter weight suggestion
   when form slips.
7. "Goal reached, what next?" for every programme: maintain, new goal, or try a different style.
8. Nutrition: vitamins and minerals from bundled data, protein per meal, weekly calorie budget (adults), recipe
   builder, nutrition-label photo scan (check on-device feasibility).
9. Blood pressure pathway (home BP log, sodium in food log, breathing cues) and cancer-survivor pathway.
10. Breathing and wind-down sessions, saved to Health Connect as mindfulness.
11. Quick Settings tile, long-press app shortcuts, weekly plan export to calendar.
12. Caregiver mode: a relative sets up a parent's plan; the parent shares a weekly progress card back.

**D. Design consistency (DESIGN.md, approved 12 December 2026)**
DESIGN.md (repo root) is the rulebook; `.claude/skills/design-check/SKILL.md` is the checklist every new screen
must pass. First check (12 December): all 4 main tabs fit a 360 dp phone at 2x text (new test), every icon button
has a tooltip, tap targets pass. Fixed: photo labels for screen readers, "Show full macros" renamed to plain words.
To do:
1. Error screens in main.dart use fixed font sizes; switch to the theme's text styles.
2. Camera overlay colours (form check, photo compare) are fixed; keep (they sit on a live camera image) but add
   an icon or words wherever colour carries meaning (form check dot already has a cue line).
3. Kids' food colours are fixed food colours with labels; keep, check contrast in dark mode.
4. Extend the 2x text test to Settings, workout session, coach mode and the safety sheets.
5. Watch a grandparent and a child use the app once (owner's job), then fix what trips them up.
6. Replace remaining jargon on first view (search for "RPE", "1RM", "macros", "deficit" in visible text).

**C. Nice-to-haves**
Audio-story walks; spoken pep talks using real stats; companion pet for kids' mode (capped notifications, no shop);
fresh-start offers for lapsed users; shift-worker day rollover and travel week; training load and per-muscle
freshness; "make me a 20-minute session now"; minimum-dose and power options (ACSM 2026); period and menopause
symptom notes (no phase plans); Pixel Watch auto-detected activities and intensity minutes (check what Google
Health shares); planned workouts to Health Connect (check); per-type notification controls; adults-only supplement
evidence card; sleep target by age, hot-weather drinking, effort targets for people on beta-blockers, teen
head-knock flag (all check sources first).

**Status of B and C (12 December 2026, PR 2):**
B built: 1 bone builder and kids' bone days; 2 move-break counter on the weekly meter; 3 check-in questions,
adherence and flags, per-exercise comments, templates, reminder offer when a plan arrives; 4 physio scores (PSFS,
grip, 5 chair rises, BP, with cut-off notes; they go in the doctor PDF with other measurements); 5 tendon
programmes; 6 plate
calculator, warm-up ramp, favourite routines, exercise notes; 7 "what next" after a programme; 8 protein by meal,
weekly calorie budget (adults), recipes; 9 blood pressure and after-cancer programmes, BP log; 10 breathing and
wind-down; 11 Quick Settings tile, app shortcuts, plan to calendar (.ics); 12 caregiver mode (coach mode "family"
plans; the parent sends a short weekly message back).
C built: pick-your-time sessions (5 to 30 minutes); fresh-start wording; muscle freshness and training-load check;
spoken pep talk with real counts (read-aloud mode); kids' buddy (no notifications, no shop, never sad); symptom
notes (periods, menopause, other); travel week; power cue (adults, ACSM 2026) and a minimum-dose note; supplements
card (adults; NHS vitamin D); sleep target by age (AASM); head-knock sign for under-18s (CDC HEADS UP);
beta-blocker effort tip.
Still open from B: stand-up nudge (would be a second notification), coach note card on Today, supersets/circuits, warm-up and drop set types, per-set rest times, rep-count fix after a set,
lighter-weight suggestion when form slips; vitamins and minerals (bundled food data has none); sodium in the food
log; nutrition-label photo scan; breathing saved to Health Connect as mindfulness.
Still open from C: audio-story walks (needs recorded or written stories); shift-worker day rollover (changes how
every screen counts a day); Pixel Watch auto-detected activities and planned workouts to Health Connect (need a
phone to check what Google Health shares); per-type notification controls (the app has only one notification
today); hot-weather drinking reminder (needs weather data); creatine dose numbers (source not re-checked).

### Added 12 December 2026: stretches and mobility (owner chose "full package")

- 16 new moves, in our own words: warm-up drills (standing arm circles, leg swings, hip circles, standing trunk
  turns, standing knee hug) and stretches (thread the needle, open book, lying figure-4, wall lean, upper back,
  back-of-wrist, forearm prop/sphinx, kneeling and seated hip flexor, standing side reach, side lunge stretch).
  All have stick-figure demos except open book (side-lying is hard to draw clearly).
- 8 ready-made stretch routines on Today > "Stretch and loosen up": morning wake-up, desk break (all seated),
  bedtime wind-down, before a workout, after a workout, lower back and hips, neck and shoulders, legs after walking.
  Each move goes through the same safety checks as the plan (age, conditions, equipment, seated-only); chair
  versions stand in where needed; children hold for 15 seconds at most. Code: lib/domain/stretching.dart.
- Workout days now get a warm-up matched to the session (marching plus two moving drills for the muscles that day
  works) and a cool-down of stretches for those muscles. Rest and physio days get whole-body stretches.
- Not yet: real videos for these moves (expert videos later), a demo for open book.

### Fixed 12 December 2026: two outside audits checked against the code

Checked list: project files research/audit-check-2026-12-12.md. Fixed:
- Coach and physio plans now go through safety checks (lib/domain/plan_builder.dart `suitsPrescribed`): minimum
  age, equipment, seated-only, children's limits, gentle days, and the limits of "strict" conditions (heart, blood
  pressure, bones, pregnancy, asthma, balance, surgery, after birth, blood thinners). Pain-area limits are left to
  the professional. Left-out moves are named in the plan notes and in the import preview.
- Every health question needs a yes or no; a missing answer keeps the plan gentle (existing profiles included).
- Restore writes the backup before removing old entries; empty backups are refused; backup password-check
  setting must be 100,000 to 2,000,000.
- A workout is saved before its resume copy is deleted, even if the screen closes during the effort question.
- Camera: losing sight of the person resets the half-done rep.
- New stop-and-get-help items: back-pain emergency signs (stop list and sharp-pain advice), surgery warning signs.
- New conditions: operation or broken bone in 6 months, had a baby in 6 months (tummy gap check), blood thinner,
  insulin or low-sugar tablets.
- A blood pressure reading of 180 over 110 or more in the last 2 days makes the day gentle until a lower reading.
- Food photo screens say never to use estimates for insulin doses or allergies, and to add oil, ghee and sauces.
- Old plain progress photos are encrypted once on start-up.
Still open from the audits: screenshot blocking, two-people-in-frame warning, voice cue music ducking (test on a
phone first), and the feature list in the audit-check file. iPhone, app-store and child-privacy-law items only
matter if the app is published.

### Approved 13 December 2026: the 15 remaining audit features (owner said "All", built in phases)

**Phase 1, gym (done):**
- Settings > Gym > "Gym tools in workouts" (on by default for 13+ with dumbbells, a kettlebell or a strength goal;
  never for under-13s): after each strength set, "how many more could you have done?" (0 to 4+); if answered, the
  "could you do 2 more?" question is skipped. "Do a warm-up set first" (half weight) and "Add a drop set after
  this one" (about 20% lighter, no rest). Extra sets are saved apart and never count as bests.
- Workout style (session menu): one at a time, pairs (superset) or circuit. Only neighbouring strength moves are
  grouped; warm-up, physio, cardio and stretches stay in order. Rest comes after each round.
- Rest per exercise: suggested 90 s for weighted or hard moves, 60 s other strength, 30 s for the rest; -15 s and
  +15 s during the rest change it and the app keeps it for that exercise.
- My exercises (Library or Settings > Gym, 13+): name, steps, sets, reps or time, rest, difficulty, equipment,
  chair, and plain safety questions (jumping, deep knee bend, overhead, floor, etc.) so the usual safety checks
  apply. Start a workout with ticked ones. Not shareable in coach plans.
- Weight suggestion per exercise from last time: a small step up only when every rep was done with 2 or more to
  spare (16+, not in safe mode, pacing, gentle plans or lighter sessions); about 10% lighter when form was under
  70% or reps fell short; kettlebells add reps instead of weight.
- Plateau spotting: Progress > History shows "no progress for 3 weeks" (4+ sessions over 3+ weeks in the last
  8 weeks with no better best in the last 2 weeks) with ideas: change reps, harder version, easy week, sleep.
- Planned easy weeks: every 4th training week by default for 16+ (Off, 4th or 6th in Settings > Gym), half the
  strength sets and weights about 10% lighter, and no step up that week.

**Phase 2, cardio (done):** Today > "Walk, run and ride".
- Plans, 3 sessions a week, written for this app: walking up to 30 minutes (8 weeks, with faster-walking bursts),
  start running 5K in 9 weeks (run/walk intervals to 30 minutes), 5K to 10K in 8 weeks, cycling (6 weeks, outdoor
  or exercise bike), indoor cardio with no equipment and no jumping (6 weeks), chair cardio (6 weeks), gym cardio
  machines (6 weeks). Plans go through the usual safety checks: running counts as high impact (so not for 65+,
  gentle mode or conditions that avoid impact in this app), 5K is 13+, 10K is 16+; pacing mode allows only walking
  and indoor or chair cardio and shortens sessions to 15 minutes.
- Session screen: each part (warm up, run, walk, cool down) is timed with spoken cues, a buzz and a sound, so the
  phone can go in a pocket; pause, skip a part, finish, "Stop and get help", talk-test tip, hot-day tip. A session
  counts when it reaches the end or half its time. "Too hard" offers to repeat the week; walks and runs get the
  pain check. Saved as an activity with minutes (and distance), so it counts on the weekly meter.
- "Just go": open walk, run or ride with a timer.
- GPS distance (13+, off until turned on): only during a session, with a notification while counting; only the
  total distance and pace are kept, never the route. Inaccurate fixes, GPS jumps and standing-still wobble are
  ignored. Not tried on a phone yet. No map (map tiles would need an online service).

**Phase 3, food (done):**
- Vitamins, minerals and salt: Food > "Vitamins, minerals and salt" shows the day's salt, saturated fat, potassium,
  calcium, iron, magnesium, zinc, vitamins C, D, B12, A and folate against US Daily Values, and says how many foods
  had data. Data: USDA SR28 (public domain, via npm fda-nutrient-database) matched to the world food list by name,
  or by identical calories, protein and fat plus similar words (5,188 of 5,934 foods; 746 have only salt from
  TempoLife); IFCT 2017 for Indian fruits, nuts, milk and eggs (no B12 or vitamin D there); Open Food Facts
  barcodes; USDA online search. Katori dishes, typed foods and photo guesses have none. Regenerate with
  tool/add_micros.py and tool/make_indian_micros.py. Salt so far shows on the Food tab.
- Allergy filter (Food > "Allergies and foods to avoid"): milk, egg, peanut, tree nuts, soy, wheat and gluten,
  fish, shellfish, sesame. Search results and the amount sheet say "may contain"; meal plans leave such meals out.
  Works from food names (plus packet allergen and trace lists for barcodes), so it says to always read the label.
- Nutrition label photo (Add food > "Read a nutrition label"): ML Kit text recognition on the phone (Latin
  script), reads calories (kcal or kJ), protein, carbs, fat, saturated fat, fibre, sugars, salt or sodium, per
  100 g or per serving; the person checks every number and says how much they had. Photo is deleted after reading.
- Voice logging (Add food > "Say what you ate"): on-device speech, or type the sentence; splits foods, numbers,
  units (bowl, cup, slice, grams...) and the meal; matches the food list; the person ticks and adjusts each one.
- Calorie target that learns (adults, off until switched on): from 28 days, at least 14 fully logged days and 3
  weigh-ins over 2 weeks: needs = average intake minus weight change x 7,700 kcal/kg; then the goal's change,
  within 500 kcal of the formula, never under the floor, and never lower while losing over 1% of body weight a week.
- Not tested on a phone yet: label reading and voice logging.

**Phase 4, rehab (done):** Physio mode.
- Left and right: knee bend, knee straightening, shoulder lift, single-leg stand and grip can be saved for the left
  or right side; physio mode shows "left 95, right 125 degrees: the left side is 24% behind" (under 10% counts as
  about the same). Exercises done one side at a time (single-leg, one-arm, lunges, step-ups, clamshells, physio
  moves) offer "Log left and right separately" in the workout, remembered per exercise; history shows each side.
- Back questionnaire: Roland-Morris Disability Questionnaire, 24 sentences, public domain (no permission or fee),
  score 0 to 24 with "a change people notice" at 3 points or 30%; saved as a measurement, so it goes in the
  doctor or physio PDF.
- Knee and hip: KOOS, HOOS (and their short forms) need permission from Mapi Research Trust with fees for
  non-academic use, and the Oxford scores need a licence, so they are NOT included. Instead: "rate it as a
  percentage of normal" (Single Assessment Numeric Evaluation) for any joint, left and right; the existing
  activity ratings (Patient-Specific Functional Scale); and the OARSI tests as measurements: 30-second chair
  stand, 40 m fast walk, stair climb.

**Phase 5, camera (done):** Form check screen.
- Setup guide: before counting, a checklist of body in view (names the missing parts), distance (fills 35 to 92%
  of the picture, not cut off at the edges), light (camera sure of the joints) and side-on or facing, as the move
  needs. Counting starts once all are right for 1.5 seconds; "Skip" and "Check my setup again" are there.
- Personal range ("Find my range"): the person moves slowly through their comfortable range 3 times; the 5th to
  95th percentile of the measured angle is saved per person and move. Reps then count to their range, but only
  where they can't reach the standard one (it never asks for more). "Your range: 72° of movement (first time 50°
  on 1 Dec)" shows progress. "Use the standard range" clears it.
- Tempo ("Rep speed"): off, steady (2 s a rep, default) or slow (4 s). Times each rep from leaving the top to
  getting back; says "slow down" when quicker; shows the last rep's time. Jumping jacks, marching, high knees and
  leg swings are never timed. Does not lower the form score.
- Automatic recognition (Today > "Just move, it guesses"): watches about 4 seconds of joint angles and body angle
  and recognises squat, lunge, push-up, glute bridge, arm curl, shoulder press, side arm raise and jumping jacks.
  It asks "Looks like: Squat. Yes, count it?" and uses the person's own safe version (from their plan first);
  a move that isn't safe for them is named but not counted. Rule-based, not a trained model, so only these
  8 clearly different moves.
- Not tested on a phone yet: all four (tests use made-up skeletons).

**Phase 6, goal home screen (done) and languages (not built):**
- Today now has a "Your goal" card: lose weight (food today against the target, weight change over about 4 weeks,
  active minutes; weight and calories hidden for under-18s and with "hide numbers"), get stronger (active days,
  most improved lift over 8 weeks), move with less pain (pain after sessions this week against last week, a
  stretch routine that fits), stay active and steady (active days, steps from the watch, sit-to-stands or a
  seated session), get fitter (active minutes against the WHO target). The "More ways to move" cards are ordered
  by goal (lose weight: cardio first; pain: stretches first; strength: camera first). Hidden in simple mode.
- Other languages: not built. The app has about 800 screen texts plus 200 exercise descriptions and many safety
  warnings. Translating them without a native speaker checking the safety wording risks wrong medical advice, and
  half-translated screens are harder to use than English. Needs: which languages, and someone fluent to check.

**Phase 7, Pixel Watch app (done, not tested on a watch):** separate Flutter app in wear/, built by CI as
ai-exercise-watch.apk with the same app id and key as the phone app. The phone sends today's session (exercises,
sets, reps or hold time, rest per exercise, plan-on-hold) over the Wear OS data connection (watch_connectivity,
Google Wearable Data Layer, no internet); the watch steps through sets with a rest timer and buzz, keeps the
screen on during the session, and sends the finished session back, which the phone logs once to the right
family member. Must be installed with adb from a computer (docs/WATCH.md). No heart rate or Health Services yet.

### Not building (evidence argues against)
- Menstrual-cycle phase training plans (a symptom-based "lighter day" button instead).
- Ranked leaderboards between family members.
- Photo calorie numbers presented as accurate.
- Plans that depend on heart-rate variability.
- Cloud AI with a key inside the app (health data would leave the phone).
- Fasting timer (clashes with eating-disorder safeguards); peer comparison scores; coach chat (needs a server);
  Strava sync for now; machine weight-stack photo AI; glucose-monitor integration; generic "you're crushing it"
  praise; pet shops or in-app currency; sending symptoms to Gemini.

## Design audit, 13 December 2026

Every screen was checked against DESIGN.md on a 360 dp phone at the largest text size (2x), in light, dark
high-contrast and kids' mode. `test/design_audit_test.dart` now repeats this check for 38 screens on every build.

Fixed:
- Today: the streak line ran off the right edge at large text.
- Trends and coach screens: section titles with a button beside them ran off the edge; the button now wraps below.
- Settings: the Theme choice (Auto, Light, Dark) didn't fit and broke the screen; it now sits under its title.
- Welcome tour and slow breathing: text ran off the bottom at large text; both now scroll.
- 12 pop-up panels (mood check, pain check, how hard was it, time picker, diet, cardio feel and others) could hide
  their last options at large text, including "Really down" in the mood check. They now scroll.
- Pain check: "Sharp, shooting or locking" didn't fit as a segmented button; it is now two chips that wrap.
- Cardio session: leaving the screen without starting threw an error and could skip stopping GPS and the timer.

Still open:
- Kids' Today screen shows a day streak; DESIGN.md says no streak pressure for under-13s. Needs the owner's call.
- A few fixed text sizes (crash screen, "I'm OK" on the safety alarm, big rep counter, camera recording label).
  They still grow with the phone's text size; move to theme styles when those screens are next changed.
- Pop-up panels and the camera form check aren't in the automatic check yet; they were fixed by reading the code.
- Not yet checked on a real phone with TalkBack.

## Swap scrolling for moves, 18 December 2026

The user picked 3 of 7 ideas (1, 4 and 5) for swapping phone scrolling for movement:

- **Scroll-break nudge** (idea 1). Opt-in. With "Usage access" on, a check every 15 minutes (WorkManager,
  `ScrollNudge.kt`) sees whether social, video or news apps (or the person's own list) were on screen for 80% of the
  chosen time (10 to 60 minutes) and one is open now. Then one kind notification offers the 2-minute move or sofa moves.
  At most 1 to 5 a day, 45 minutes or more apart, never in quiet time, off while workouts are on hold. Only settings and
  the last nudge time are saved; nothing leaves the phone. Needs `PACKAGE_USAGE_STATS` and `QUERY_ALL_PACKAGES`
  (fine for a sideloaded app; Google Play would need a declaration for the second one).
- **One-tap micro workouts** (idea 4). Five 60 to 120 second timed routines (`lib/domain/micro_workouts.dart`): 1-minute
  wake-up, 2-minute body boost, 2-minute sofa moves, 1-minute phone-neck fix, 90-second in-bed stretch. Each move picks
  the first option that suits the person, so seated-only people get chair versions. Started from Today, Explore, a new
  home-screen widget (1 min / 2 min / Sofa), a "2-minute move" Quick Settings tile (reachable from the lock screen) and
  an app shortcut. Android phones have no lock-screen widgets for other apps, so the tile and the nudge notification are
  the lock-screen route.
- **Trigger swaps** (idea 5). "Swap moments": the person turns on the times they usually scroll (waking in bed, lunch,
  home on the sofa, after dinner, in bed at night) and can change each time. A daily reminder then offers a move that
  needs no getting up; tapping it opens that move. Quick moves started from a nudge, reminder, widget or tile count as
  "scroll swaps this week".

Screen: Explore or Settings > "Swap scrolling for moves". Phone checks: `docs/PHONE-TEST.md` section 12.

## Honest limits

- Body type from photos is an estimate; it cannot measure body fat accurately.
- Form checking needs the whole body in frame, good light and the phone propped up 2 to 3 metres away.
- Physiotherapy content is general; it does not replace a physiotherapist's programme.
- Camera range-of-motion and fall-test timing have no published validation on phones; they are shown as estimates.
- The app uses wellness wording, not diagnoses.

### Approved 13 December 2026: the 17 "still missing" ideas (owner said build all, in phases)

Source: project files research/still-missing-ideas-2026-12-13.md.

**Phase 1, safety and simple tests:**
- Exercising alone (Settings > Safety > Exercising alone, off until switched on): during an app workout or a walk,
  run or ride, if the session runs past its planned length plus 10, 15 or 30 minutes, the app shows a full-screen
  "Are you OK?" with a loud alert, voice and buzzing, and a "Call [contact]" button. Optionally (with Android's SMS
  permission) it texts the emergency contact from Emergency info after 60 seconds with no answer. "I'm OK" asks
  again later; ending the session stops it. Practice button. Works only while the app is running.
- Pocket counting: in a workout, squats, sit-to-stands, step-ups, lunges and marching can be counted with the phone in
  a front trouser pocket (thigh angle from the motion sensor; marching doubles the pocket leg). Push-ups can be
  counted with nose taps on the screen. The count fills the reps box and can be corrected.
- Balance sway test (Progress > Fitness check): phone flat on the chest for 30 seconds in three stances; a "sway
  score" saved as a measurement per stance; a step ends the test and saves seconds held. An estimate, not a medical
  test.
- Fitness check (Progress, 18+): the six Senior Fitness Test items (chair stand, arm curl, 2-minute step, chair sit and
  reach, back scratch, 8-foot up and go) with steps, safety notes, timers or stopwatch, pocket counting for the chair
  stand and step test, results saved as measurements (so they reach the doctor PDF), own trend only (no norm tables,
  whose licence was not checked), next check due after 12 weeks.

**Phase 2, programmes and lessons:**
- New conditions: "Use a wheelchair" (everything seated, like "seated only", with a wheelchair note) and "Lung
  condition (for example COPD)" (strict: no high-intensity or breath-holding moves; pulmonary rehab and pursed-lip
  breathing note).
- New programs (all go through the usual safety checks): Knee and hip arthritis (NICE: tailored exercise is a core
  treatment), Steady blood sugar (ACSM: 150 minutes plus strength on 2 days; walks after meals; 3 minutes every 30
  minutes of sitting), Easier breathing (lung conditions), Getting ready for an operation (prehab; evidence weak, said
  so), Steady for life (12 weeks, Otago-style strength and balance), Wheelchair fitness (spinal cord injury guidelines:
  20 minutes of cardio and 3 sets of strength twice a week; back-of-shoulder strength; weight shift every 15 minutes,
  Toronto Rehab).
- Sport warm-up (Today > Stretch and loosen up): running drills, strength, landing and balance in the style of FIFA
  11+ (about 30% fewer injuries in trials), written for this app; children get easier versions (no Nordic or squat
  jumps under the exercises' minimum ages); knee pain removes jumping and cutting.
- 11 new exercises: jogging drills, side shuffle, Nordic hamstring lower, squat jump, side hops, plant and change
  direction, wheelchair pushing, pressure relief, seated band outward turn, pursed-lip breathing, walking backwards and
  sideways. Stick-figure demos added 14 December 2026 (batch 6).
- Understand your pain (Progress and Physio mode, 13+): 8 short lessons (hurt and harm, back, joints, the traffic
  light, flare-ups, sleep and stress, pacing, when to get checked), read aloud on tap, marked when read.
- Fasting mode (Settings, 13+; for example Ramadan): until a chosen date, sessions are lighter, nothing steps up, a
  plan note gives the best times (2 to 3 hours after breaking the fast), tips, diabetes thresholds for breaking the fast
  (Johns Hopkins Aramco Healthcare), and "talk to your doctor first" for diabetes, pregnancy or heart conditions.
  Not a fasting timer.

**Phase 3, data and outside info:**
- Weather and air tips (Settings > Weather, off by default, 13+): rough location (rounded to about 11 km) or a typed
  town goes to Open-Meteo (free for non-commercial use, no key, CC BY 4.0, attributed on the card); fetched at most
  every 3 hours. Today shows a card for a hot day (feels like 27 °C or more; 32 °C or more says exercise early, late
  or indoors and avoid 11am to 3pm, NHS), strong sun (UV 6+, WHO), poor air (US EPA AQI 101+: indoor suggestion for
  children, over-65s, asthma, lung, heart or blood pressure conditions; 151+: indoors for everyone) and, for asthma,
  pollen of 50 grains per cubic metre or more (Europe only; the 50 cut-off is our judgement). This also covers the
  open "hot-day reminder" item as a Today card (no separate notification).
- More watch data (Progress > From your watch, phone owner 18+ with Health Connect on): last night's sleep, latest
  scale weight (with "Add to my log"), water from other apps, resting heart rate, and average and peak heart rate in
  each recent app session. Today's check-in pre-picks the sleep answer from the watch (AASM minimum by age). Breathing
  sessions of a minute or more are saved to Health Connect as mindfulness (an earlier open item). Older Health
  Connect versions fall back to fewer data types.
- Home-screen widget "AI Exercise today": greeting, today's session or "Done today", and this week's sessions and
  minutes; tapping it opens the app; a PIN-locked profile shows nothing personal.
- Lock-screen progress: while a workout runs, a quiet notification shows the exercise, set, progress bar and the rest
  countdown; walk, run and ride sessions show the current part with its countdown.
- Spreadsheets (Settings > Backup and restore > Spreadsheets): CSV files for workout sets, sessions, food, body weight
  and measurements, chosen with ticks, sent through the share sheet. Import: workout CSVs from Strong, Hevy or this app
  (columns found by name, comma or semicolon, several date styles, kg or lb), exercises matched by name, unknown ones
  become own exercises, a confirm step shows what will be added. Strong and Hevy file layouts were taken from public
  descriptions and not checked against real exports.

**Phase 4, camera and on-device AI:**
- Rep replay: during a camera form check the app keeps body points (never video) for the last 12 reps in memory only.
  "Watch rep N again" plays the rep with the most form cues as a slow skeleton, with what was said during it.
- Camera games (Progress > Camera games, and a "Play camera games" button on the kids' buddy card): pop the bubbles
  (hands and feet), freeze dance (the phone says dance and freeze; any music alongside) and copy the shape (eight arm
  shapes, hold one second). ML Kit follows one person, so players take turns. Nothing is recorded.
- Your week in plain words (Progress): the last 7 days as plain facts, and on phones with Google's on-device Gemini
  Nano (ML Kit GenAI Prompt API, for example recent Pixels) a friendly rewording, written on the phone with no
  internet. The model gets only the facts (no name), may not add advice, and answers with new numbers or over 700
  characters are thrown away. Phones without it show the facts only. Not yet tried on a real phone.

### Approved 14 December 2026: 28 new ideas (owner said "1 to 28 in small batches")

Ideas list: project files research thread "Build the 28 new app ideas". Built on branch `claude/project-thread-gh0p6q`
and released once at the very end (owner's choice). Each batch is its own commit(s), and every commit message starts
with "Batch N:", so any batch can be found (`git log --grep "Batch N:"`) and undone on its own (`git revert` those
commits). The last commit of each batch is listed below.

| Batch | Last commit | Items | Status |
|---|---|---|---|
| 1 | 1798de4 | 17 real-phone test checklist (docs/PHONE-TEST.md) | done |
| 2 | 63d8c0c | 19 adaptive + themed app icon (phone and watch), 20 one shared phone/watch message file, 21 watch tile | done |
| 3 | dd1b901 | 1 coming back after a break, 2 automatic weekly backup | done |
| 4 | 7da6d05 | 3 live heart rate on the watch, 14 watch buzz for camera reps and form tips | done |
| 5 | cd2b6ee | 4 pelvic floor training, 5 pregnancy and after-birth programmes | done |
| 6 | b10b7e4 | 18 stick-figure demos for the 11 newest exercises and open book | done |
| 7 | 161c988 | 11 extra ghee/oil/butter, 12 lookups saved for offline, 7 protein by weight and training day | done |
| 8 | 256dc36 | 13 PDF lift and range trends, 8 lifetime timeline, 6 physio check for the camera | done |
| 9 | 6fc7bb2 | 9 brisk-walk beat, 10 balance games for 65+, 22 bed versions of exercises | done |
| 10 | 2865a52 | 23 exercise rotation and block tests, 24 reschedule my week and equipment setups, 25 coach note on Today, 26 password on plan files, 27 rest timer with the app closed | done |
| 11 | d86f93b | 15 private-photo leak test, 16 build checks the food-data scripts, 28 split large code files | done |

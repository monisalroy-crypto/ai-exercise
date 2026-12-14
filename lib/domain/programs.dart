import 'models.dart';

class ProgramSession {
  const ProgramSession(this.title, this.chains);
  final String title;

  /// Each chain is exercise ids, hardest first; the plan picks the hardest
  /// one that suits the person today.
  final List<List<String>> chains;
}

class Program {
  const Program({
    required this.id,
    required this.title,
    required this.blurb,
    required this.weeks,
    required this.daysPerWeek,
    required this.level,
    required this.sessions,
    this.needs = const {},
    this.forWho = '',
  });
  final String id;
  final String title;
  final String blurb;
  final int weeks;
  final int daysPerWeek;

  /// 1 gentle, 2 moderate, 3 hard.
  final int level;
  final List<ProgramSession> sessions;

  /// Equipment that makes it work best (it still adapts without).
  final Set<Equipment> needs;
  final String forWho;
}

const _squat = ['goblet_squat', 'squat', 'mini_squat', 'sit_to_stand'];
const _push = ['pushup', 'knee_pushup', 'wall_pushup'];
const _row = ['db_row', 'band_row', 'superman'];
const _hinge = ['db_rdl', 'kb_swing', 'glute_bridge'];
const _lunge = ['lunge', 'reverse_lunge', 'split_squat', 'step_up'];
const _core = ['plank', 'dead_bug', 'bird_dog', 'core_brace'];

/// Ready-made programs, written for this app. Every move is still checked
/// against the person's age, conditions, equipment and safety answers.
const programs = <Program>[
  Program(
    id: 'first_steps',
    title: 'First steps',
    blurb: 'Three short full-body sessions a week to build the habit. No equipment.',
    forWho: 'New to exercise, or coming back after a long break.',
    weeks: 4,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Full body', [
        ['sit_to_stand'],
        ['wall_pushup'],
        ['glute_bridge'],
        ['bird_dog', 'core_brace'],
        ['calf_raise'],
      ]),
    ],
  ),
  Program(
    id: 'home_strength',
    title: 'Home strength',
    blurb: 'Two alternating full-body workouts, three days a week. Better with dumbbells or a band.',
    forWho: 'Ready for a bit more and want to get stronger at home.',
    weeks: 6,
    daysPerWeek: 3,
    level: 2,
    needs: {Equipment.dumbbells, Equipment.resistanceBand},
    sessions: [
      ProgramSession('Workout A', [
        _squat,
        _push,
        _row,
        ['glute_bridge'],
        _core,
      ]),
      ProgramSession('Workout B', [
        _hinge,
        _lunge,
        ['db_shoulder_press', 'wall_slide'],
        ['band_face_pull', 'band_pull_apart', 'superman'],
        ['side_plank', 'bird_dog'],
      ]),
    ],
  ),
  Program(
    id: 'upper_lower',
    title: 'Upper and lower',
    blurb: 'Four days a week: upper body, then lower body, so each half rests in between.',
    forWho: 'Comfortable with exercise and want steady strength gains.',
    weeks: 8,
    daysPerWeek: 4,
    level: 2,
    needs: {Equipment.dumbbells},
    sessions: [
      ProgramSession('Upper body', [
        _push,
        _row,
        ['db_shoulder_press', 'wall_slide'],
        ['pull_up', 'dead_hang', 'band_face_pull', 'band_pull_apart'],
        ['db_curl', 'db_hammer_curl'],
        ['db_overhead_triceps', 'chair_dip'],
      ]),
      ProgramSession('Lower body', [
        _squat,
        _hinge,
        _lunge,
        ['glute_bridge'],
        ['calf_raise'],
        _core,
      ]),
    ],
  ),
  Program(
    id: 'three_way',
    title: 'Three-way split',
    blurb: 'Five days: chest and shoulders, legs, then back and arms. Each group rests two days or more.',
    forWho: 'Experienced and want to train most days.',
    weeks: 8,
    daysPerWeek: 5,
    level: 3,
    needs: {Equipment.dumbbells, Equipment.pullUpBar},
    sessions: [
      ProgramSession('Chest, shoulders and triceps', [
        _push,
        ['db_floor_press'],
        ['db_shoulder_press'],
        ['db_lateral_raise'],
        ['db_overhead_triceps', 'chair_dip'],
      ]),
      ProgramSession('Legs and glutes', [
        _squat,
        _hinge,
        _lunge,
        ['glute_bridge'],
        ['calf_raise'],
      ]),
      ProgramSession('Back, core and arms', [
        _row,
        ['pull_up', 'dead_hang'],
        ['band_face_pull', 'band_pull_apart', 'superman'],
        ['db_curl', 'db_hammer_curl'],
        _core,
      ]),
    ],
  ),
  Program(
    id: 'circuits',
    title: 'Fat-burning circuits',
    blurb: 'Three days of moves done back to back with short cardio bursts. No equipment.',
    forWho: 'Want to lose weight and get fitter. Low-impact options are swapped in when needed.',
    weeks: 6,
    daysPerWeek: 3,
    level: 2,
    sessions: [
      ProgramSession('Circuit', [
        _squat,
        ['jumping_jacks', 'step_touch', 'march'],
        _push,
        ['mountain_climber', 'high_knees', 'march'],
        _lunge,
        ['jump_rope', 'jumping_jacks', 'step_touch'],
        _core,
      ]),
    ],
  ),
  Program(
    id: 'steady',
    title: 'Strong and steady',
    blurb: 'Strength and balance three days a week to keep you steady on your feet.',
    forWho: 'Older adults, or anyone who wants better balance. Keep a sturdy chair close.',
    weeks: 6,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Strength and balance', [
        ['sit_to_stand'],
        ['wall_pushup'],
        ['calf_raise', 'seated_heel_toe_raise'],
        ['single_leg_stand'],
        ['heel_toe_walk'],
        ['side_leg_raise'],
      ]),
    ],
  ),
  Program(
    id: 'back_care',
    title: 'Back care',
    blurb: 'Short daily-style sessions of gentle core and mobility for the lower back.',
    forWho: 'Stiff or achy lower back. See a clinician first for severe or new pain.',
    weeks: 4,
    daysPerWeek: 5,
    level: 1,
    sessions: [
      ProgramSession('Back care', [
        ['pelvic_tilt'],
        ['cat_cow'],
        ['bird_dog', 'core_brace'],
        ['glute_bridge'],
        ['knee_to_chest'],
      ]),
    ],
  ),
  Program(
    id: 'chair',
    title: 'Chair fitness',
    blurb: 'Every move done sitting on a sturdy chair: arms and core, legs, then cardio and stretching. Three days a week.',
    forWho: 'Limited mobility, balance worries, or when standing exercise isn\'t possible.',
    weeks: 4,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Chair: arms and core', [
        ['seated_march'],
        ['seated_db_press', 'seated_arm_press'],
        ['seated_db_row', 'seated_band_pull_apart', 'seated_row_squeeze'],
        ['seated_db_curl', 'seated_palm_press'],
        ['seated_lateral_raise', 'seated_front_raise'],
        ['seated_knee_tuck', 'seated_lean_back'],
        ['seated_bottle_twist', 'seated_elbow_to_knee'],
      ]),
      ProgramSession('Chair: legs', [
        ['seated_march'],
        ['seated_band_leg_press', 'seated_knee_extension'],
        ['seated_leg_raise'],
        ['seated_knee_pushout'],
        ['seated_heel_toe_raise'],
        ['seated_lean_back'],
        ['seated_forward_reach'],
      ]),
      ProgramSession('Chair: cardio and stretch', [
        ['seated_arm_circles'],
        ['seated_jacks', 'seated_punches'],
        ['seated_uppercuts'],
        ['seated_fast_feet', 'seated_march'],
        ['seated_cat_cow'],
        ['seated_chest_opener'],
        ['seated_neck_side_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'bone_builder',
    title: 'Bone builder',
    blurb:
        'Impact, strength and back-strengthening moves that load your bones, 3 days a week. Build up to 50 heel '
        'drops a session. If you have had a spinal (vertebral) fracture, pick that condition first: the app '
        'then swaps impact for brisk walking.',
    forWho: 'Osteoporosis or low bone density, after menopause, or anyone wanting stronger bones.',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Bones: impact and legs', [
        ['heel_thump', 'stomp_march', 'march'],
        ['goblet_squat', 'squat', 'sit_to_stand'],
        ['step_up', 'low_step_up'],
        ['wall_back_press'],
        ['single_leg_stand'],
      ]),
      ProgramSession('Bones: impact and upper body', [
        ['heel_thump', 'stomp_march', 'march'],
        ['band_row', 'seated_row_squeeze'],
        ['wall_pushup', 'incline_pushup'],
        ['prone_y_raise', 'wall_back_press'],
        ['heel_toe_walk'],
      ]),
    ],
  ),
  Program(
    id: 'tendon_achilles',
    title: 'Tendon care: Achilles',
    blurb:
        'Holds first, then slow heel lowering, 3 days a week. Pain up to 4 or 5 out of 10 during these is OK '
        'if it has settled by the next morning.',
    forWho: 'Achilles tendon pain at the back of the heel.',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Achilles loading', [
        ['heel_drop', 'calf_raise_hold'],
        ['bent_knee_calf_raise', 'calf_raise'],
        ['calf_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'tendon_knee',
    title: 'Tendon care: kneecap',
    blurb:
        'Wall-sit holds first, then slow squats, 3 days a week. Pain up to 4 or 5 out of 10 is OK if it has '
        'settled by the next morning.',
    forWho: 'Pain just below the kneecap (patellar tendon), common in jumping sports.',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Kneecap tendon loading', [
        ['wall_sit'],
        ['split_squat', 'mini_squat'],
        ['band_knee_extension', 'seated_knee_extension'],
        ['standing_quad_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'tendon_elbow',
    title: 'Tendon care: elbow',
    blurb:
        'Wrist holds first, then slow wrist lifts, 3 days a week. Pain up to 4 or 5 out of 10 is OK if it has '
        'settled by the next morning.',
    forWho: 'Pain on the outside of the elbow (tennis elbow).',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Elbow tendon loading', [
        ['wrist_extension_lift', 'wrist_extension_hold'],
        ['forearm_turns'],
        ['grip_squeeze'],
        ['wrist_flex_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'tendon_shoulder',
    title: 'Tendon care: shoulder',
    blurb:
        'Turn-out holds first, then band work, 3 days a week. Pain up to 4 or 5 out of 10 is OK if it has '
        'settled by the next morning.',
    forWho: 'Shoulder pain when lifting the arm (rotator cuff tendon).',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Shoulder tendon loading', [
        ['band_external_rotation', 'shoulder_turnout_hold'],
        ['band_row', 'scap_squeeze'],
        ['wall_slide', 'wall_finger_walk'],
        ['cross_body_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'tendon_hip',
    title: 'Tendon care: outer hip',
    blurb:
        'Standing holds first, then bridges and side steps, 3 days a week. Avoid crossing your legs and '
        'stretching the outer hip. Pain up to 4 or 5 out of 10 is OK if it has settled by the next morning.',
    forWho: 'Pain on the outside of the hip, often worse lying on that side.',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Outer hip tendon loading', [
        ['standing_hip_abduction', 'side_lying_hip_hold'],
        ['glute_bridge'],
        ['band_side_step', 'sit_to_stand'],
      ]),
    ],
  ),
  Program(
    id: 'blood_pressure',
    title: 'Blood pressure friendly',
    blurb:
        'Steady cardio, light strength and wall-sit holds, 4 days a week, about 150 minutes a week in all. '
        'Breathe out on the effort and never hold your breath. Log your home blood pressure in Progress.',
    forWho: 'High blood pressure, or wanting to keep it healthy (2025 AHA/ACC guideline).',
    weeks: 8,
    daysPerWeek: 4,
    level: 1,
    sessions: [
      ProgramSession('Steady cardio and holds', [
        ['march', 'step_touch'],
        ['wall_sit', 'mini_squat'],
        ['grip_squeeze'],
        ['calf_raise'],
      ]),
      ProgramSession('Light strength', [
        ['march'],
        ['sit_to_stand', 'squat'],
        ['wall_pushup', 'incline_pushup'],
        ['band_row', 'seated_row_squeeze'],
        ['glute_bridge'],
      ]),
    ],
  ),
  Program(
    id: 'after_cancer',
    title: 'After cancer treatment',
    blurb:
        'Gentle cardio 3 days a week and strength 2 days, building up slowly. Strength work does not raise the '
        'risk of arm swelling (lymphoedema). Check with your care team first, and rest on bad days.',
    forWho: 'Cancer survivors, to help with tiredness, mood and strength (ACSM 2019 roundtable).',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Cardio and balance', [
        ['march', 'seated_march'],
        ['step_touch', 'seated_jacks'],
        ['single_leg_stand', 'heel_toe_walk'],
        ['chest_stretch'],
      ]),
      ProgramSession('Strength', [
        ['sit_to_stand'],
        ['wall_pushup'],
        ['band_row', 'seated_row_squeeze'],
        ['glute_bridge'],
        ['calf_raise'],
      ]),
    ],
  ),
  Program(
    id: 'joint_care',
    title: 'Knee and hip arthritis',
    blurb:
        'Strength for the muscles around your knees and hips, balance, and steady movement, 3 days a week. '
        'NICE (UK) advises tailored exercise as a core treatment for osteoarthritis. Some ache during exercise is '
        'OK if it settles within a day: use the pain check after each session. Read "Joints like movement" in '
        'Understand your pain.',
    forWho: 'People with knee or hip osteoarthritis, or stiff, achy knees and hips.',
    weeks: 8,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Knees and hips', [
        ['march', 'seated_march'],
        ['squat', 'sit_to_stand', 'mini_squat'],
        ['step_up', 'low_step_up', 'seated_knee_extension'],
        ['standing_hip_abduction', 'side_leg_raise'],
        ['glute_bridge', 'quad_set'],
        ['single_leg_stand', 'heel_toe_walk'],
        ['calf_raise', 'seated_heel_toe_raise'],
      ]),
      ProgramSession('Strength and stretch', [
        ['march', 'seated_march'],
        ['sit_to_stand', 'mini_squat'],
        ['straight_leg_raise', 'short_arc_quad'],
        ['bridge_march', 'glute_bridge'],
        ['standing_hip_extension', 'clamshell'],
        ['hamstring_stretch', 'supine_hamstring_stretch'],
        ['calf_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'steady_sugar',
    title: 'Steady blood sugar',
    blurb:
        'Strength on 2 days and short cardio on 2 days. For type 2 diabetes the ACSM advises at least 150 minutes '
        'of moderate activity a week plus strength on 2 or more days. Activity after meals helps blood sugar most, '
        'so a 10 to 15 minute walk after a meal counts. Sitting a lot? Move for 3 minutes every 30 minutes.',
    forWho:
        'Type 2 diabetes or pre-diabetes. With insulin or tablets that can cause lows, the app\'s low-sugar '
        'checks apply.',
    weeks: 12,
    daysPerWeek: 4,
    level: 1,
    sessions: [
      ProgramSession('Strength', [
        ['goblet_squat', 'squat', 'sit_to_stand'],
        ['pushup', 'knee_pushup', 'wall_pushup'],
        ['db_row', 'band_row', 'seated_row_squeeze'],
        ['db_rdl', 'glute_bridge'],
        ['step_up', 'low_step_up', 'calf_raise'],
        ['plank', 'dead_bug', 'core_brace'],
      ]),
      ProgramSession('Cardio', [
        ['march', 'seated_march'],
        ['step_touch', 'seated_punches'],
        ['jumping_jacks', 'step_tap', 'seated_jacks'],
        ['march', 'seated_fast_feet'],
        ['calf_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'easier_breathing',
    title: 'Easier breathing',
    blurb:
        'Gentle cardio and strength 3 days a week with breathing practice. Getting out of breath when you exercise '
        'is normal and safe: rest before you are very short of breath, then carry on. Use pursed-lip breathing. '
        'Ask your doctor about pulmonary rehabilitation, a free exercise course for lung conditions in the UK.',
    forWho: 'People with COPD or another long-term lung condition. Keep your inhaler with you.',
    weeks: 8,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Breathe and move', [
        ['pursed_lip_breathing'],
        ['march', 'seated_march'],
        ['sit_to_stand', 'seated_knee_extension'],
        ['wall_pushup', 'seated_punches'],
        ['band_row', 'seated_row_squeeze'],
        ['step_touch', 'seated_march'],
        ['calf_raise', 'seated_heel_toe_raise'],
        ['pursed_lip_breathing'],
      ]),
    ],
  ),
  Program(
    id: 'prehab',
    title: 'Getting ready for an operation',
    blurb:
        'Gentle leg strength and movement in the weeks before a planned knee or hip operation, so getting up and '
        'about afterwards is a little easier. The evidence is weak: studies found shorter hospital stays and small '
        'gains, but no clear effect on pain. Check with your surgeon first. After the operation, tick "Operation '
        'in the last 6 months" so the plan follows your surgeon\'s limits.',
    forWho: 'Anyone waiting for a knee or hip replacement or similar operation.',
    weeks: 6,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Before surgery', [
        ['march', 'seated_march'],
        ['quad_set'],
        ['straight_leg_raise', 'short_arc_quad'],
        ['heel_slide'],
        ['sit_to_stand', 'seated_knee_extension'],
        ['glute_bridge'],
        ['standing_hip_abduction', 'side_leg_raise'],
        ['ankle_pumps'],
        ['wall_pushup', 'seated_arm_press'],
      ]),
    ],
  ),
  Program(
    id: 'balance_12',
    title: 'Steady for life (12 weeks)',
    blurb:
        'Leg strength and balance 3 times a week for 12 weeks, getting a little harder as you go. Inspired by home '
        'programmes like Otago, which cut falls by 35 to 40% in studies of older adults. Walk on other days too '
        '(Walk, run and ride). Do balance moves next to a kitchen counter.',
    forWho: 'Adults over 65, anyone who has fallen or feels unsteady.',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Strength for balance', [
        ['march', 'seated_march'],
        ['sit_to_stand', 'mini_squat'],
        ['seated_knee_extension', 'short_arc_quad'],
        ['standing_hip_abduction', 'side_leg_raise'],
        ['calf_raise', 'seated_heel_toe_raise'],
        ['heel_walk', 'seated_heel_toe_raise'],
        ['mini_squat', 'sit_to_stand'],
      ]),
      ProgramSession('Balance and walking', [
        ['march', 'seated_march'],
        ['heel_toe_walk'],
        ['backward_walk'],
        ['sideways_walk'],
        ['single_leg_stand'],
        ['sit_to_stand'],
        ['calf_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'think_and_balance',
    title: 'Think and balance',
    blurb:
        'Balance moves done while you count, name things or recall lists, 3 times a week for 8 weeks. Real life '
        'asks you to balance and think at once, and a review of 44 trials in older adults found this kind of '
        'training cut falls more than balance alone (moderate-quality evidence). Always next to a kitchen counter.',
    forWho: 'Adults over 65, or anyone who wobbles when distracted.',
    weeks: 8,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Balance and think', [
        ['march', 'seated_march'],
        ['dual_stand_count', 'single_leg_stand'],
        ['dual_march_names', 'march'],
        ['dual_heel_toe_months', 'heel_toe_walk'],
        ['sit_to_stand'],
        ['calf_raise', 'seated_heel_toe_raise'],
        ['calf_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'wheelchair',
    title: 'Wheelchair fitness',
    blurb:
        'Cardio from pushing (or seated cardio) and strength on 2 days each week. Guidelines for adults with a '
        'spinal cord injury advise at least 20 minutes of moderate to hard cardio twice a week and 3 sets of '
        'strength for each working muscle group twice a week. Back-of-shoulder strength and chest stretches '
        'protect your shoulders.',
    forWho: 'Wheelchair users, and anyone who exercises sitting down.',
    weeks: 8,
    daysPerWeek: 4,
    level: 1,
    sessions: [
      ProgramSession('Push and cardio', [
        ['wheelchair_push', 'seated_punches'],
        ['seated_uppercuts', 'seated_punches'],
        ['seated_arm_circles'],
        ['seated_chest_opener'],
        ['pressure_relief'],
      ]),
      ProgramSession('Strength', [
        ['seated_band_pull_apart', 'seated_row_squeeze'],
        ['seated_band_external_rotation', 'seated_row_squeeze'],
        ['seated_db_row', 'seated_row_squeeze'],
        ['seated_db_chest_press', 'seated_punches'],
        ['seated_db_curl', 'seated_punches'],
        ['seated_lean_back', 'seated_twist'],
        ['seated_chest_opener'],
        ['pressure_relief'],
      ]),
    ],
  ),
  Program(
    id: 'pregnancy',
    title: 'Active pregnancy',
    blurb:
        'Gentle strength, steady cardio and pelvic floor squeezes, 3 days a week. WHO advises at least 150 minutes '
        'of moderate activity a week in pregnancy plus strength exercise, if you have no reason not to. You should '
        'be able to talk while you exercise. No lying flat on your back, no jumping, and avoid getting hot. '
        'Stop and call your midwife for bleeding, fluid leaking, regular painful tightenings, dizziness or '
        'fainting, chest pain, a bad headache, calf pain or swelling, or breathlessness before you start.',
    forWho: 'Pregnant, with your midwife or doctor happy for you to exercise.',
    weeks: 12,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Strength and pelvic floor', [
        ['march', 'seated_march'],
        ['sit_to_stand', 'mini_squat'],
        ['wall_pushup', 'seated_arm_press'],
        ['band_row', 'seated_row_squeeze'],
        ['standing_hip_abduction', 'side_leg_raise'],
        ['calf_raise', 'seated_heel_toe_raise'],
        ['seated_tummy_brace'],
        ['pelvic_floor_slow'],
        ['pelvic_floor_quick'],
      ]),
      ProgramSession('Steady cardio', [
        ['march', 'seated_march'],
        ['step_touch', 'seated_punches'],
        ['march', 'seated_fast_feet'],
        ['seated_tummy_brace'],
        ['pelvic_floor_slow'],
        ['calf_stretch'],
      ]),
    ],
  ),
  Program(
    id: 'after_birth_early',
    title: 'After birth: first steps',
    blurb:
        'Pelvic floor, deep tummy and short walks while your body recovers, from the first days after birth '
        '(after a caesarean, follow your midwife\'s advice first). NICE advises pelvic floor exercises after '
        'birth for every woman. Leaking, heaviness or pain? Ask your GP about a women\'s health physio. When your '
        '6 to 8 week check says yes, move on to "After birth: back to strength".',
    forWho: 'The first 6 to 8 weeks after having a baby.',
    weeks: 6,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Gentle recovery', [
        ['pelvic_floor_slow'],
        ['pelvic_floor_quick'],
        ['seated_tummy_brace'],
        ['pelvic_tilt', 'seated_tummy_brace'],
        ['march', 'seated_march'],
        ['ankle_pumps'],
      ]),
    ],
  ),
  Program(
    id: 'after_birth_strength',
    title: 'After birth: back to strength',
    blurb:
        'Whole-body strength 3 days a week, plus pelvic floor squeezes every time, after your postnatal check. '
        'WHO advises 150 minutes of moderate activity a week after birth, built up slowly. A UK guide for '
        'returning to running advises waiting at least 12 weeks after birth, so this plan has no running or '
        'jumping. Leaking, heaviness or a tummy gap that doesn\'t close? See a women\'s health physio.',
    forWho: 'From your 6 to 8 week postnatal check, when you\'ve been told you can exercise.',
    weeks: 8,
    daysPerWeek: 3,
    level: 1,
    sessions: [
      ProgramSession('Strength', [
        ['march', 'seated_march'],
        ['squat', 'sit_to_stand'],
        ['glute_bridge', 'pelvic_tilt'],
        ['knee_pushup', 'wall_pushup'],
        ['band_row', 'seated_row_squeeze'],
        ['bird_dog', 'seated_tummy_brace'],
        ['side_leg_raise', 'standing_hip_abduction'],
        ['pelvic_floor_slow'],
        ['pelvic_floor_quick'],
      ]),
    ],
  ),
];
Program? programById(String id) => programs.where((p) => p.id == id).firstOrNull;

/// Which week of the program a date falls in (1-based), from its start.
int programWeek(DateTime start, DateTime now) {
  final s = DateTime(start.year, start.month, start.day);
  final n = DateTime(now.year, now.month, now.day);
  return n.difference(s).inDays ~/ 7 + 1;
}

import 'safety.dart';

/// Short "understand your pain" lessons, written for this app in plain words. General information, not
/// medical advice. NICE (UK) advises self-management advice and staying active for low back pain (NG59,
/// QS155) and tailored exercise as a core treatment for osteoarthritis (NG226, QS87).
class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.minutes,
    required this.forConditions,
    required this.paragraphs,
  });
  final String id;
  final String title;
  final int minutes;

  /// Shown first to people with these conditions. Empty: for everyone with pain.
  final Set<String> forConditions;
  final List<String> paragraphs;
}

const painConditions = {
  'low_back_pain',
  'knee_pain',
  'hip_pain',
  'neck_pain',
  'shoulder_pain',
  'arthritis',
  'ankle_injury',
  'wrist_pain',
};

final lessons = <Lesson>[
  const Lesson(
    id: 'hurt_harm',
    title: 'Hurt doesn\'t always mean harm',
    minutes: 3,
    forConditions: {},
    paragraphs: [
      'Pain is your body\'s alarm system. It is real, and it is there to protect you.',
      'When pain lasts for weeks or months, the alarm often becomes more sensitive than it needs to be. It can go '
          'off with movements that are actually safe, a bit like a car alarm that goes off when a leaf lands on it.',
      'So feeling some discomfort when you move does not usually mean you are damaging anything. Gentle, regular '
          'movement helps the alarm settle down over time.',
      'The aim is not "no pain at all" but activity that is a bit uncomfortable and settles within a day. The '
          'app\'s pain check after each session helps you find that level.',
    ],
  ),
  const Lesson(
    id: 'back_moving',
    title: 'Moving helps your back',
    minutes: 3,
    forConditions: {'low_back_pain'},
    paragraphs: [
      'Most back pain is not caused by anything serious and usually gets better, often within a few weeks.',
      'Health guidelines (NICE, UK) advise staying active and getting back to your normal activities, including '
          'work, as soon as you can. Long rest in bed tends to slow recovery.',
      'Walking, the Back care program and gentle stretches are good places to start. Little and often beats one '
          'big effort.',
      'Your back is strong. Bending and lifting are normal movements: start light and build up.',
    ],
  ),
  const Lesson(
    id: 'joints_movement',
    title: 'Joints like movement',
    minutes: 3,
    forConditions: {'arthritis', 'knee_pain', 'hip_pain', 'overweight_joints'},
    paragraphs: [
      'Osteoarthritis is very common, especially in knees and hips. It is not simply "wear and tear" that gets '
          'worse with use.',
      'NICE (UK) advises tailored exercise as a core treatment: strengthening the muscles around the joint, plus '
          'general fitness like walking or cycling. Stronger muscles take load off the joint.',
      'It is normal for joints to ache a little during and after exercise. That is OK if it settles within a day.',
      'Try the Knee and hip arthritis program. If a joint becomes hot, red and very swollen, see a doctor.',
    ],
  ),
  const Lesson(
    id: 'traffic_light',
    title: 'The traffic light for pain during exercise',
    minutes: 2,
    forConditions: {},
    paragraphs: [
      'Green, 0 to 3 out of 10: fine, keep going.',
      'Amber, 4 or 5: OK if it settles within 24 hours. If it is worse the next morning, the app makes your next '
          'sessions easier.',
      'Red, above 5, or worse the next morning: ease off for now. The app does this for you.',
      'Sharp, catching or locking pain, or shooting and tingling pain: stop that exercise and get it checked.',
    ],
  ),
  const Lesson(
    id: 'flare_ups',
    title: 'Flare-ups happen',
    minutes: 2,
    forConditions: {},
    paragraphs: [
      'Most people with long-lasting pain have flare-ups: days or weeks when it is worse. They pass, and they do '
          'not mean you have undone your progress.',
      'On a flare-up day, use the "Flare-up" button on Today. You still move, just gentler and shorter.',
      'Heat, a short walk, breathing exercises and good sleep often help. Go back to your usual plan step by step.',
      'See a doctor if a flare-up brings something new, like numbness, weakness or a fever.',
    ],
  ),
  const Lesson(
    id: 'sleep_stress',
    title: 'Sleep, stress and pain',
    minutes: 2,
    forConditions: {},
    paragraphs: [
      'Pain feels worse when you are tired, worried or low. That doesn\'t mean it is "in your head": your nervous '
          'system turns the volume up.',
      'Things that calm the system can turn it down: regular sleep times, gentle exercise, time outdoors, '
          'talking to people, and slow breathing.',
      'Try the breathing and wind-down sessions in the app, especially before bed.',
    ],
  ),
  const Lesson(
    id: 'pacing',
    title: 'Little and often: pacing',
    minutes: 2,
    forConditions: {},
    paragraphs: [
      'On good days it is tempting to do a lot, then pay for it for days. This "boom and bust" keeps pain going.',
      'Instead, find an amount you can do even on an average day, and do that regularly. Then add a little, about '
          'a tenth, every week or two.',
      'Break big jobs into pieces with short rests, like gardening for 15 minutes, then a cup of tea.',
    ],
  ),
  Lesson(
    id: 'get_checked',
    title: 'When to get checked',
    minutes: 2,
    forConditions: const {},
    paragraphs: [
      'Most aches from exercise are not serious. But get medical help straight away for any of these:',
      warningSigns.last,
      'See a doctor soon for: pain that keeps getting worse over weeks, pain at night that doesn\'t ease when you '
          'change position, a fever with back pain, weight loss you can\'t explain, or pain after a bad fall.',
      'If you are not sure, it is always fine to ask a doctor, physio or pharmacist.',
    ],
  ),
];

/// Lessons in the order to show them: ones that match the person's conditions first.
List<Lesson> lessonsFor(Set<String> conditionIds) {
  int rank(Lesson l) => l.forConditions.isEmpty ? 1 : (l.forConditions.any(conditionIds.contains) ? 0 : 2);
  final out = [...lessons]..sort((a, b) => rank(a).compareTo(rank(b)));
  return out;
}

/// Whether the person has a condition the lessons are written for.
bool lessonsSuit(Set<String> conditionIds) => conditionIds.any(painConditions.contains);

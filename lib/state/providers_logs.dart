part of 'providers.dart';

// Logs kept per person: food, weight, workouts, settings, scans, pain, symptoms, wins, measurements.

class FoodNotifier extends ProfileListNotifier<FoodEntry> {
  @override
  String get prefix => 'food';
  @override
  FoodEntry fromJson(Map<dynamic, dynamic> j) => FoodEntry.fromJson(j);
  @override
  Map<String, dynamic> toJson(FoodEntry item) => item.toJson();
  @override
  String idOf(FoodEntry item) => item.id;
}

final foodProvider = NotifierProvider<FoodNotifier, List<FoodEntry>>(FoodNotifier.new);

/// The day shown on the Food tab (midnight). Food added there is logged on that day.
class FoodDayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => dayOf(DateTime.now());

  void show(DateTime day) {
    final d = dayOf(day), today = dayOf(DateTime.now());
    state = d.isAfter(today) ? today : d;
  }
}

final foodDayProvider = NotifierProvider<FoodDayNotifier, DateTime>(FoodDayNotifier.new);

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// When to date food added while [day] is shown: now for today, otherwise that day at the meal's usual time.
DateTime foodTimeFor(DateTime day, String meal) {
  final now = DateTime.now();
  if (sameDay(day, now)) return now;
  final hour = switch (meal) {
    'Breakfast' => 8,
    'Lunch' => 13,
    'Dinner' => 19,
    _ => 16,
  };
  return DateTime(day.year, day.month, day.day, hour);
}

class WeightLogNotifier extends ProfileListNotifier<WeightEntry> {
  @override
  String get prefix => 'weights';
  @override
  WeightEntry fromJson(Map<dynamic, dynamic> j) => WeightEntry.fromJson(j);
  @override
  Map<String, dynamic> toJson(WeightEntry item) => item.toJson();
  @override
  String idOf(WeightEntry item) => item.id;
}

final weightLogProvider = NotifierProvider<WeightLogNotifier, List<WeightEntry>>(WeightLogNotifier.new);

class WorkoutLogNotifier extends ProfileListNotifier<WorkoutLog> {
  @override
  String get prefix => 'workouts';
  @override
  WorkoutLog fromJson(Map<dynamic, dynamic> j) => WorkoutLog.fromJson(j);
  @override
  Map<String, dynamic> toJson(WorkoutLog item) => item.toJson();
  @override
  String idOf(WorkoutLog item) => item.id;
}

final workoutLogProvider = NotifierProvider<WorkoutLogNotifier, List<WorkoutLog>>(WorkoutLogNotifier.new);

/// App-wide display settings.
class Settings {
  const Settings({
    this.darkMode,
    this.largeText = false,
    this.voiceCues = true,
    this.noCamera = false,
    this.remindersOn = false,
    this.reminderMinutes,
    this.healthProfileId,
    this.readAloud = false,
    this.fullMacros = false,
    this.textScale = 1.0,
    this.highContrast = false,
    this.onlineFoodSearch = false,
    this.usdaKey = '',
    this.onlinePhoto = false,
    this.geminiKey = '',
    this.geminiPaidKey = false,
    this.useLb = false,
  });

  /// Show weights in pounds instead of kilograms (stored in kg either way).
  final bool useLb;
  final bool noCamera;

  /// Food: search USDA FoodData Central online (only the search words are sent).
  final bool onlineFoodSearch;

  /// The person's own free FoodData Central key; empty = the shared DEMO_KEY (a few searches an hour).
  final String usdaKey;

  /// Food photo: also ask Google Gemini online (the photo leaves the phone). Adults only.
  final bool onlinePhoto;

  /// The person's own free Gemini API key, kept in the encrypted app storage on this phone.
  final String geminiKey;

  /// The person says their Gemini key has billing turned on (needed in the EEA, Switzerland and UK).
  final bool geminiPaidKey;
  final bool? darkMode; // null = follow the phone
  final bool largeText;
  final bool voiceCues;
  final bool remindersOn;

  /// Profile that connected Health Connect (Pixel Watch via Google Health).
  /// Only that person sees watch data, since it belongs to the phone's owner.
  final String? healthProfileId;

  /// Read each exercise aloud during a workout (always on in simple mode).
  final bool readAloud;

  /// Food: show carbs, fat, fibre and sugar too (simple view shows calories, protein and water).
  final bool fullMacros;

  /// Text size multiplier, 1.0 to 2.0.
  final double textScale;

  /// Stronger colours and edges for low vision.
  final bool highContrast;

  /// Minutes after midnight for the daily reminder; null = the person's usual time.
  final int? reminderMinutes;

  Settings copyWith({
    bool? Function()? darkMode,
    bool? largeText,
    bool? voiceCues,
    bool? noCamera,
    bool? remindersOn,
    int? Function()? reminderMinutes,
    String? Function()? healthProfileId,
    bool? readAloud,
    bool? fullMacros,
    double? textScale,
    bool? highContrast,
    bool? onlineFoodSearch,
    String? usdaKey,
    bool? onlinePhoto,
    String? geminiKey,
    bool? geminiPaidKey,
    bool? useLb,
  }) => Settings(
    darkMode: darkMode != null ? darkMode() : this.darkMode,
    largeText: largeText ?? this.largeText,
    voiceCues: voiceCues ?? this.voiceCues,
    noCamera: noCamera ?? this.noCamera,
    remindersOn: remindersOn ?? this.remindersOn,
    reminderMinutes: reminderMinutes != null ? reminderMinutes() : this.reminderMinutes,
    healthProfileId: healthProfileId != null ? healthProfileId() : this.healthProfileId,
    readAloud: readAloud ?? this.readAloud,
    fullMacros: fullMacros ?? this.fullMacros,
    textScale: textScale ?? this.textScale,
    highContrast: highContrast ?? this.highContrast,
    onlineFoodSearch: onlineFoodSearch ?? this.onlineFoodSearch,
    usdaKey: usdaKey ?? this.usdaKey,
    onlinePhoto: onlinePhoto ?? this.onlinePhoto,
    geminiKey: geminiKey ?? this.geminiKey,
    geminiPaidKey: geminiPaidKey ?? this.geminiPaidKey,
    useLb: useLb ?? this.useLb,
  );
}

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() {
    final s = ref.read(storageProvider);
    return Settings(
      darkMode: s.read<bool>('darkMode'),
      largeText: s.read<bool>('largeText') ?? false,
      voiceCues: s.read<bool>('voiceCues') ?? true,
      noCamera: s.read<bool>('noCamera') ?? false,
      remindersOn: s.read<bool>('remindersOn') ?? false,
      reminderMinutes: s.read<int>('reminderMinutes'),
      healthProfileId: s.read<String>('healthProfileId'),
      readAloud: s.read<bool>('readAloud') ?? false,
      fullMacros: s.read<bool>('fullMacros') ?? false,
      textScale: s.read<double>('textScale') ?? ((s.read<bool>('largeText') ?? false) ? 1.3 : 1.0),
      highContrast: s.read<bool>('highContrast') ?? false,
      onlineFoodSearch: s.read<bool>('onlineFoodSearch') ?? false,
      usdaKey: s.read<String>('usdaKey') ?? '',
      onlinePhoto: s.read<bool>('onlinePhoto') ?? false,
      geminiKey: s.read<String>('geminiKey') ?? '',
      geminiPaidKey: s.read<bool>('geminiPaidKey') ?? false,
      useLb: s.read<bool>('useLb') ?? false,
    );
  }

  Future<void> update(Settings next) async {
    state = next;
    final s = ref.read(storageProvider);
    await s.write('darkMode', next.darkMode);
    await s.write('largeText', next.largeText);
    await s.write('voiceCues', next.voiceCues);
    await s.write('noCamera', next.noCamera);
    await s.write('remindersOn', next.remindersOn);
    await s.write('reminderMinutes', next.reminderMinutes);
    await s.write('healthProfileId', next.healthProfileId);
    await s.write('readAloud', next.readAloud);
    await s.write('fullMacros', next.fullMacros);
    await s.write('textScale', next.textScale);
    await s.write('highContrast', next.highContrast);
    await s.write('onlineFoodSearch', next.onlineFoodSearch);
    await s.write('usdaKey', next.usdaKey);
    await s.write('onlinePhoto', next.onlinePhoto);
    await s.write('geminiKey', next.geminiKey);
    await s.write('geminiPaidKey', next.geminiPaidKey);
    await s.write('useLb', next.useLb);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

/// The phone's region (two-letter country code from the system locale), e.g. 'US', 'GB', 'IN'.
/// Used only on this phone, to apply rules that differ by country. Overridden in tests.
final regionCodeProvider = Provider<String?>((ref) => WidgetsBinding.instance.platformDispatcher.locale.countryCode);

class BodyScanNotifier extends ProfileListNotifier<BodyScanResult> {
  @override
  String get prefix => 'scans';
  @override
  BodyScanResult fromJson(Map<dynamic, dynamic> j) => BodyScanResult.fromJson(j);
  @override
  Map<String, dynamic> toJson(BodyScanResult item) => item.toJson();
  @override
  String idOf(BodyScanResult item) => item.date.toIso8601String();
}

final bodyScanProvider = NotifierProvider<BodyScanNotifier, List<BodyScanResult>>(BodyScanNotifier.new);

class PainNotifier extends ProfileListNotifier<PainCheck> {
  @override
  String get prefix => 'pain';
  @override
  PainCheck fromJson(Map<dynamic, dynamic> j) => PainCheck.fromJson(j);
  @override
  Map<String, dynamic> toJson(PainCheck item) => item.toJson();
  @override
  String idOf(PainCheck item) => item.date.toIso8601String();
}

final painProvider = NotifierProvider<PainNotifier, List<PainCheck>>(PainNotifier.new);

class SymptomNotifier extends ProfileListNotifier<SymptomNote> {
  @override
  String get prefix => 'symptoms';
  @override
  SymptomNote fromJson(Map<dynamic, dynamic> j) => SymptomNote.fromJson(j);
  @override
  Map<String, dynamic> toJson(SymptomNote item) => item.toJson();
  @override
  String idOf(SymptomNote item) => item.id;
}

/// Period, menopause and other symptom notes (kept on this phone, encrypted, never in coach reports).
final symptomProvider = NotifierProvider<SymptomNotifier, List<SymptomNote>>(SymptomNotifier.new);

class OtherActivityNotifier extends ProfileListNotifier<OtherActivity> {
  @override
  String get prefix => 'other';
  @override
  OtherActivity fromJson(Map<dynamic, dynamic> j) => OtherActivity.fromJson(j);
  @override
  Map<String, dynamic> toJson(OtherActivity item) => item.toJson();
  @override
  String idOf(OtherActivity item) => item.id;
}

final otherActivityProvider = NotifierProvider<OtherActivityNotifier, List<OtherActivity>>(OtherActivityNotifier.new);

class WinsNotifier extends ProfileListNotifier<RealWin> {
  @override
  String get prefix => 'wins';
  @override
  RealWin fromJson(Map<dynamic, dynamic> j) => RealWin.fromJson(j);
  @override
  Map<String, dynamic> toJson(RealWin item) => item.toJson();
  @override
  String idOf(RealWin item) => item.id;
}

final winsProvider = NotifierProvider<WinsNotifier, List<RealWin>>(WinsNotifier.new);

class MeasurementsNotifier extends ProfileListNotifier<Measurement> {
  @override
  String get prefix => 'measures';
  @override
  Measurement fromJson(Map<dynamic, dynamic> j) => Measurement.fromJson(j);
  @override
  Map<String, dynamic> toJson(Measurement item) => item.toJson();
  @override
  String idOf(Measurement item) => item.id;
}

final measurementsProvider = NotifierProvider<MeasurementsNotifier, List<Measurement>>(MeasurementsNotifier.new);

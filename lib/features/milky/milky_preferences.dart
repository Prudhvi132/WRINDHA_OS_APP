import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// User-scoped routine, reminder, tutorial progress, and behavior preferences for Milky.
/// Stored locally per user ID and resettable anytime.
class MilkyUserPreferences {
  bool hasCompletedOnboarding;
  String? userRole; // student, professional, entrepreneur, general
  String? improvementFocus;
  int wakeHour;
  int sleepHour;
  int workStartHour;
  int workEndHour;
  int preferredFocusMinutes;
  int breakMinutes;
  String productivityPeak; // morning, afternoon, evening
  List<int> workingDays; // 1 = Mon .. 7 = Sun

  // Reminder settings
  bool remindersEnabled;
  int quietHoursStart;
  int quietHoursEnd;
  Set<String> enabledReminderTypes;

  // Tutorial progress: moduleId -> not_started | in_progress | completed | skipped
  Map<String, String> tutorialProgress;

  // Transparent behavior counters for explainable recommendations
  int morningCompletions;
  int eveningCompletions;
  int completedFocusSessions;

  MilkyUserPreferences({
    this.hasCompletedOnboarding = false,
    this.userRole,
    this.improvementFocus,
    this.wakeHour = 7,
    this.sleepHour = 23,
    this.workStartHour = 9,
    this.workEndHour = 18,
    this.preferredFocusMinutes = 25,
    this.breakMinutes = 5,
    this.productivityPeak = 'morning',
    List<int>? workingDays,
    this.remindersEnabled = true,
    this.quietHoursStart = 22,
    this.quietHoursEnd = 7,
    Set<String>? enabledReminderTypes,
    Map<String, String>? tutorialProgress,
    this.morningCompletions = 0,
    this.eveningCompletions = 0,
    this.completedFocusSessions = 0,
  })  : workingDays = workingDays ?? [1, 2, 3, 4, 5],
        enabledReminderTypes = enabledReminderTypes ??
            {'task', 'habit', 'timetable', 'focus', 'goal', 'daily_plan', 'weekly_review'},
        tutorialProgress = tutorialProgress ?? {};

  Map<String, dynamic> toJson() => {
        'hasCompletedOnboarding': hasCompletedOnboarding,
        'userRole': userRole,
        'improvementFocus': improvementFocus,
        'wakeHour': wakeHour,
        'sleepHour': sleepHour,
        'workStartHour': workStartHour,
        'workEndHour': workEndHour,
        'preferredFocusMinutes': preferredFocusMinutes,
        'breakMinutes': breakMinutes,
        'productivityPeak': productivityPeak,
        'workingDays': workingDays,
        'remindersEnabled': remindersEnabled,
        'quietHoursStart': quietHoursStart,
        'quietHoursEnd': quietHoursEnd,
        'enabledReminderTypes': enabledReminderTypes.toList(),
        'tutorialProgress': tutorialProgress,
        'morningCompletions': morningCompletions,
        'eveningCompletions': eveningCompletions,
        'completedFocusSessions': completedFocusSessions,
      };

  factory MilkyUserPreferences.fromJson(Map<String, dynamic> json) {
    return MilkyUserPreferences(
      hasCompletedOnboarding: json['hasCompletedOnboarding'] == true,
      userRole: json['userRole']?.toString(),
      improvementFocus: json['improvementFocus']?.toString(),
      wakeHour: (json['wakeHour'] as num?)?.toInt() ?? 7,
      sleepHour: (json['sleepHour'] as num?)?.toInt() ?? 23,
      workStartHour: (json['workStartHour'] as num?)?.toInt() ?? 9,
      workEndHour: (json['workEndHour'] as num?)?.toInt() ?? 18,
      preferredFocusMinutes: (json['preferredFocusMinutes'] as num?)?.toInt() ?? 25,
      breakMinutes: (json['breakMinutes'] as num?)?.toInt() ?? 5,
      productivityPeak: json['productivityPeak']?.toString() ?? 'morning',
      workingDays: (json['workingDays'] as List?)?.map((e) => (e as num).toInt()).toList(),
      remindersEnabled: json['remindersEnabled'] != false,
      quietHoursStart: (json['quietHoursStart'] as num?)?.toInt() ?? 22,
      quietHoursEnd: (json['quietHoursEnd'] as num?)?.toInt() ?? 7,
      enabledReminderTypes: (json['enabledReminderTypes'] as List?)?.map((e) => e.toString()).toSet(),
      tutorialProgress: (json['tutorialProgress'] as Map?)?.map(
        (k, v) => MapEntry(k.toString(), v.toString()),
      ),
      morningCompletions: (json['morningCompletions'] as num?)?.toInt() ?? 0,
      eveningCompletions: (json['eveningCompletions'] as num?)?.toInt() ?? 0,
      completedFocusSessions: (json['completedFocusSessions'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Persists and manages [MilkyUserPreferences] safely per user ID.
class UserPreferenceManager {
  static String _keyFor(String userId) => 'milky_prefs_${userId.isEmpty ? "guest" : userId}';

  Future<MilkyUserPreferences> load(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyFor(userId));
      if (raw == null || raw.isEmpty) return MilkyUserPreferences();
      return MilkyUserPreferences.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return MilkyUserPreferences();
    }
  }

  Future<void> save(String userId, MilkyUserPreferences data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyFor(userId), jsonEncode(data.toJson()));
    } catch (_) {}
  }

  Future<MilkyUserPreferences> reset(String userId) async {
    final fresh = MilkyUserPreferences();
    await save(userId, fresh);
    return fresh;
  }
}

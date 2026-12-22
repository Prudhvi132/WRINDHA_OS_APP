/// Categories of conversation supported by Milky.
enum MilkyCategory {
  productivity,
  general,
  unsupported,
}

/// Structured intent identifiers for Milky's rule-based engine.
enum MilkyIntentId {
  greeting,
  smallTalk,
  generalKnowledge,
  createTask,
  showTasks,
  updateTask,
  deleteTask,
  showHabits,
  updateHabit,
  showTimetable,
  showGoals,
  showProgress,
  openScreen,
  focusAssistance,
  dailyPlanning,
  generalHelp,
  unsupportedRequest,
  unknownIntent,
}

/// Supported in-app navigation targets triggered by Milky.
enum MilkyNavigationTarget {
  focusCentre,
  todo,
  habits,
  timetable,
  goals,
  studies,
  analytics,
  expenses,
  notes,
  profile,
  plans,
}

/// Active multi-turn conversation state retained across turns.
class MilkyContext {
  final MilkyIntentId pendingIntent;
  final Map<String, String> slots;
  final String? awaitingSlot;
  final bool awaitingConfirmation;
  final DateTime updatedAt;

  const MilkyContext({
    required this.pendingIntent,
    this.slots = const {},
    this.awaitingSlot,
    this.awaitingConfirmation = false,
    required this.updatedAt,
  });

  MilkyContext copyWith({
    MilkyIntentId? pendingIntent,
    Map<String, String>? slots,
    String? awaitingSlot,
    bool clearAwaitingSlot = false,
    bool? awaitingConfirmation,
    DateTime? updatedAt,
  }) {
    return MilkyContext(
      pendingIntent: pendingIntent ?? this.pendingIntent,
      slots: slots ?? this.slots,
      awaitingSlot: clearAwaitingSlot ? null : (awaitingSlot ?? this.awaitingSlot),
      awaitingConfirmation: awaitingConfirmation ?? this.awaitingConfirmation,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Declarative definition for an intent in Milky's modular registry.
class MilkyIntentDefinition {
  final MilkyIntentId id;
  final MilkyCategory category;
  final int priority;
  final List<RegExp> triggerPatterns;
  final List<String> requiredSlots;
  final List<String> optionalSlots;
  final bool requiresConfirmation;

  const MilkyIntentDefinition({
    required this.id,
    required this.category,
    required this.priority,
    required this.triggerPatterns,
    this.requiredSlots = const [],
    this.optionalSlots = const [],
    this.requiresConfirmation = false,
  });
}

/// Single message displayed in Milky's conversation UI and spoken via TTS.
class MilkyMessage {
  final String id;
  final String text;
  final String? spokenText;
  final bool isUser;
  final DateTime timestamp;
  final MilkyIntentId? intentId;
  final MilkyCategory? category;
  final List<String> suggestionChips;
  final MilkyNavigationTarget? navigationTarget;
  final bool isError;
  final bool fromVoice;

  const MilkyMessage({
    required this.id,
    required this.text,
    this.spokenText,
    required this.isUser,
    required this.timestamp,
    this.intentId,
    this.category,
    this.suggestionChips = const [],
    this.navigationTarget,
    this.isError = false,
    this.fromVoice = false,
  });
}

/// Result returned by MilkyRuleEngine for a single user turn.
class MilkyEngineResult {
  final MilkyMessage reply;
  final MilkyContext? nextContext;

  const MilkyEngineResult({
    required this.reply,
    this.nextContext,
  });
}

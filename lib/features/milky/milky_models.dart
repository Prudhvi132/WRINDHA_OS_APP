import '../../config/subscription_config.dart';
import 'milky_planning_engine.dart';

/// Primary operating modes for Milky inside WrindhaOS.
enum MilkyMode {
  assistant,
  tutorial,
  planning,
}

/// Categories of conversation supported by Milky.
enum MilkyCategory {
  productivity,
  general,
  unsupported,
}

/// Structured intent identifiers covering all WrindhaOS modules.
enum MilkyIntentId {
  // General & Unsupported
  greeting,
  smallTalk,
  generalKnowledge,
  generalHelp,
  unsupportedRequest,
  unknownIntent,

  // Dashboard & Daily Planning
  dashboardSummary,
  dailyPlanning,

  // Tutorial Mode
  startTutorialMode,
  tutorialModuleGuide,
  tutorialProgress,

  // Automatic Planning, Recovery, Reminders & Insights
  autoPlanDay,
  autoPlanWeek,
  autoPlanMonth,
  dynamicReschedule,
  explainTaskPriority,
  goalToAction,
  recoverMissedTasks,
  scheduleReminder,
  configureReminderSettings,
  updateProductivityPreferences,
  showRecommendations,

  // To-Do Tasks
  createTask,
  showTasks,
  updateTask,
  deleteTask,
  rescheduleOverdueTasks,

  // Priority & Organize Matrices
  showMatrixTasks,
  createMatrixTask,
  updateMatrixTask,
  deleteMatrixTask,

  // Habits
  showHabits,
  createHabit,
  updateHabit,
  editHabit,
  pauseResumeHabit,
  deleteHabit,

  // Studies & Syllabus
  showStudies,
  createSubject,
  createStudyItem,
  toggleStudyItem,
  createStudyUnit,
  toggleStudyTopic,
  deleteStudyEntity,

  // Timetable & Calendar
  showTimetable,
  createScheduleEvent,
  updateScheduleEvent,
  deleteScheduleEvent,
  findFreeTime,

  // Focus Centre
  focusAssistance,
  logFocusSession,
  showFocusStats,

  // Finance & Expenses
  showFinanceSummary,
  addExpenseOrIncome,
  editMonthlyBudget,
  deleteExpense,

  // Analytics
  showAnalytics,

  // Journal & Notes
  showJournalEntries,
  createJournalEntry,
  updateJournalEntry,
  deleteJournalEntry,

  // Goals, Milestones & Career Roadmap
  showGoalsAndRoadmap,
  createCareerNode,
  toggleCareerNode,
  deleteCareerNode,

  // Profile, Settings, Notifications & Plans
  showProfileAndSettings,
  updateProfileName,
  toggleTheme,
  showNotifications,
  clearNotifications,
  syncCloudData,
  logoutRequest,
  showPlansAndSubscription,

  // Centralized Navigation
  openScreen,
}

/// Supported in-app navigation targets registered in MilkyScreenRegistry.
enum MilkyNavigationTarget {
  focusCentre,
  todo,
  priorityMatrix,
  organizeMatrix,
  habits,
  timetable,
  goals,
  careerRoadmap,
  milestones,
  studies,
  analytics,
  expenses,
  notes,
  profile,
  plans,
  pricing,
  paymentHistory,
  aboutUs,
  terms,
}

/// Active multi-turn and follow-up conversation state.
class MilkyContext {
  final MilkyIntentId pendingIntent;
  final Map<String, String> slots;
  final String? awaitingSlot;
  final bool awaitingConfirmation;
  final String? lastModule;
  final List<String> lastResultIds;
  final DateTime updatedAt;

  const MilkyContext({
    required this.pendingIntent,
    this.slots = const {},
    this.awaitingSlot,
    this.awaitingConfirmation = false,
    this.lastModule,
    this.lastResultIds = const [],
    required this.updatedAt,
  });

  MilkyContext copyWith({
    MilkyIntentId? pendingIntent,
    Map<String, String>? slots,
    String? awaitingSlot,
    bool clearAwaitingSlot = false,
    bool? awaitingConfirmation,
    String? lastModule,
    List<String>? lastResultIds,
    DateTime? updatedAt,
  }) {
    return MilkyContext(
      pendingIntent: pendingIntent ?? this.pendingIntent,
      slots: slots ?? this.slots,
      awaitingSlot: clearAwaitingSlot ? null : (awaitingSlot ?? this.awaitingSlot),
      awaitingConfirmation: awaitingConfirmation ?? this.awaitingConfirmation,
      lastModule: lastModule ?? this.lastModule,
      lastResultIds: lastResultIds ?? this.lastResultIds,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Declarative capability entry in Milky's centralized feature registry.
class MilkyCapabilityDefinition {
  final String moduleId;
  final String capabilityId;
  final MilkyIntentId intentId;
  final MilkyCategory category;
  final int priority;
  final AppFeature? requiredFeature;
  final List<RegExp> triggerPatterns;
  final List<String> requiredSlots;
  final List<String> optionalSlots;
  final bool requiresConfirmation;

  const MilkyCapabilityDefinition({
    required this.moduleId,
    required this.capabilityId,
    required this.intentId,
    required this.category,
    required this.priority,
    this.requiredFeature,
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
  final MilkyProposedPlan? proposedPlan;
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
    this.proposedPlan,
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

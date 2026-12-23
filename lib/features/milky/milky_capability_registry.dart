import '../../config/subscription_config.dart';
import 'milky_models.dart';

/// Centralized, declarative capability registry for all WrindhaOS modules.
/// Adding a new module or action requires only registering a capability entry here
/// and wiring its handler in MilkyRuleEngine.
class MilkyCapabilityRegistry {
  static final List<MilkyCapabilityDefinition> capabilities = [
    // -------------------------------------------------------------------------
    // Category C — Unsupported / External Requests (Priority 100)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'external',
      capabilityId: 'unsupported_external',
      intentId: MilkyIntentId.unsupportedRequest,
      category: MilkyCategory.unsupported,
      priority: 100,
      triggerPatterns: [
        RegExp(r'\b(today.?s news|latest news|breaking news|show me.*news|headlines)\b'),
        RegExp(r'\b(youtube|play .*video|watch .*video)\b'),
        RegExp(r'\b(latest movies|movie showtimes|trending movies|search for .*movies)\b'),
        RegExp(r'\b(live weather|weather forecast|current weather|temperature outside)\b'),
        RegExp(r'\b(search the web|google search|browse internet|current internet|live stock|live score)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Category B — General Knowledge (Priority 95, before focus triggers)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'general',
      capabilityId: 'general_knowledge',
      intentId: MilkyIntentId.generalKnowledge,
      category: MilkyCategory.general,
      priority: 95,
      triggerPatterns: [
        RegExp(r'\b(what is|explain|define|tell me about)\s+(pomodoro|eisenhower|smart goals?|habit stacking|time blocking|spaced repetition|focus centre|wrindhaos)\b'),
        RegExp(r'\bhow (do i|does)\s+(create a goal|focus centre work|habits? work)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Tutorial Mode (Priority 94)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'tutorial',
      capabilityId: 'tutorial_progress',
      intentId: MilkyIntentId.tutorialProgress,
      category: MilkyCategory.general,
      priority: 94,
      triggerPatterns: [
        RegExp(r'\b(tutorial progress|onboarding progress|resume tutorial)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'tutorial',
      capabilityId: 'tutorial_module_guide',
      intentId: MilkyIntentId.tutorialModuleGuide,
      category: MilkyCategory.general,
      priority: 93,
      triggerPatterns: [
        RegExp(r'\b(teach me|tutorial for|how do i use|guide me through)\s+(dashboard|to\s*do|tasks?|habits?|timetable|schedule|studies|subjects?|focus(\s+centre)?|goals?|finance|expenses?|journal|notes?|analytics|plans?|profile)\b'),
        RegExp(r'\bhow do i create a (habit|task|goal)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'tutorial',
      capabilityId: 'start_tutorial_mode',
      intentId: MilkyIntentId.startTutorialMode,
      category: MilkyCategory.general,
      priority: 92,
      triggerPatterns: [
        RegExp(r'\b(learn how to use wrindhaos|start tutorial|tutorial mode|help me learn wrindhaos|onboard me)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Automatic Planning, Dynamic Rescheduling, Recovery & Reminders (Priority 87-91)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'planning',
      capabilityId: 'auto_plan_week',
      intentId: MilkyIntentId.autoPlanWeek,
      category: MilkyCategory.productivity,
      priority: 91,
      triggerPatterns: [
        RegExp(r'\b(plan my week|weekly plan|weekly schedule|organize my week)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'planning',
      capabilityId: 'auto_plan_month',
      intentId: MilkyIntentId.autoPlanMonth,
      category: MilkyCategory.productivity,
      priority: 91,
      triggerPatterns: [
        RegExp(r'\b(plan my month|monthly plan|monthly schedule|organize my month)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'planning',
      capabilityId: 'dynamic_reschedule',
      intentId: MilkyIntentId.dynamicReschedule,
      category: MilkyCategory.productivity,
      priority: 90,
      triggerPatterns: [
        RegExp(r'\b(woke up late|missed my (study|focus|work)|unexpected meeting|couldn.?t finish|have only \d+ hours?|reschedule my day|adjust my schedule)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'planning',
      capabilityId: 'recover_missed_tasks',
      intentId: MilkyIntentId.recoverMissedTasks,
      category: MilkyCategory.productivity,
      priority: 89,
      triggerPatterns: [
        RegExp(r'\b(missed tasks?|recover missed|missed task recovery|didn.?t finish|uncompleted tasks?)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'planning',
      capabilityId: 'explain_task_priority',
      intentId: MilkyIntentId.explainTaskPriority,
      category: MilkyCategory.productivity,
      priority: 89,
      triggerPatterns: [
        RegExp(r'\b(prioritize my tasks?|why is .* prioritized|task priority order|what is most important)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'planning',
      capabilityId: 'goal_to_action',
      intentId: MilkyIntentId.goalToAction,
      category: MilkyCategory.productivity,
      priority: 88,
      requiredFeature: AppFeature.goals,
      triggerPatterns: [
        RegExp(r'\b(break down my goal|turn .* goal into|want to complete .* in \d+|goal to action)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'reminders',
      capabilityId: 'configure_reminder_settings',
      intentId: MilkyIntentId.configureReminderSettings,
      category: MilkyCategory.productivity,
      priority: 88,
      triggerPatterns: [
        RegExp(r'\b(quiet hours|disable reminders|enable reminders|turn (on|off) reminders|reminder settings?)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'reminders',
      capabilityId: 'schedule_reminder',
      intentId: MilkyIntentId.scheduleReminder,
      category: MilkyCategory.productivity,
      priority: 87,
      triggerPatterns: [
        RegExp(r'\b(set a reminder|schedule a reminder|remind me at \d)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'insights',
      capabilityId: 'show_recommendations',
      intentId: MilkyIntentId.showRecommendations,
      category: MilkyCategory.productivity,
      priority: 87,
      triggerPatterns: [
        RegExp(r'\b(productivity recommendations?|how can i improve|improve my schedule|reset my preferences|my preferences)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Focus Centre (Priority 90)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'focus',
      capabilityId: 'log_focus_session',
      intentId: MilkyIntentId.logFocusSession,
      category: MilkyCategory.productivity,
      priority: 91,
      requiredFeature: AppFeature.focusTimer,
      triggerPatterns: [
        RegExp(r'\b(start|begin|log|complete|record|stop)\s+(a\s+)?(\d+\s*(?:-?\s*minute|min|hour|hr)\s+)?focus(\s+session)?\b'),
        RegExp(r'\b(help me concentrate|start pomodoro)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'focus',
      capabilityId: 'show_focus_stats',
      intentId: MilkyIntentId.showFocusStats,
      category: MilkyCategory.productivity,
      priority: 90,
      requiredFeature: AppFeature.focusTimer,
      triggerPatterns: [
        RegExp(r'\b(how long did i focus|focus history|focus stats|focus score|focus minutes)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'focus',
      capabilityId: 'open_focus_centre',
      intentId: MilkyIntentId.focusAssistance,
      category: MilkyCategory.productivity,
      priority: 89,
      requiredFeature: AppFeature.focusTimer,
      triggerPatterns: [
        RegExp(r'\b(open|launch|go to)\s+(the\s+)?focus(\s+centre|\s+center|\s+timer)?\b'),
        RegExp(r'\b(pomodoro|stopwatch|deep focus|focus timer)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Centralized Navigation (Priority 88)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'navigation',
      capabilityId: 'open_screen',
      intentId: MilkyIntentId.openScreen,
      category: MilkyCategory.productivity,
      priority: 88,
      triggerPatterns: [
        RegExp(r'\b(open|go to|navigate to|take me to|launch|where can i see)\s+(my\s+|the\s+)?(to\s*do|tasks?|priority\s*matrix|organize\s*matrix|eisenhower|habits?|timetable|schedule|calendar|goals?|personal\s*growth|career\s*roadmap|roadmap|milestones?|studies|subjects?|analytics|finance|expenses?|budget|notes?|journal|profile|settings?|plans?|pro|pricing|payment\s*history|about|terms)\b'),
      ],
      requiredSlots: ['screen'],
    ),

    // -------------------------------------------------------------------------
    // Dashboard & Daily Planning (Priority 86)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'dashboard',
      capabilityId: 'dashboard_summary',
      intentId: MilkyIntentId.dashboardSummary,
      category: MilkyCategory.productivity,
      priority: 86,
      triggerPatterns: [
        RegExp(r'\b(how is my day going|explain.*dashboard|dashboard summary|productivity summary|pending activities|am i following my schedule|daily summary)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'dashboard',
      capabilityId: 'daily_planning',
      intentId: MilkyIntentId.autoPlanDay,
      category: MilkyCategory.productivity,
      priority: 85,
      triggerPatterns: [
        RegExp(r'\b(help me plan my day|plan my day|organize my day|organize my productivity|automatic plan|daily plan|what should i (do|focus on) (now|today))\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Finance & Expenses (Priority 84)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'finance',
      capabilityId: 'edit_monthly_budget',
      intentId: MilkyIntentId.editMonthlyBudget,
      category: MilkyCategory.productivity,
      priority: 84,
      requiredFeature: AppFeature.expenseTracker,
      requiresConfirmation: true,
      requiredSlots: ['amount'],
      triggerPatterns: [
        RegExp(r'\b(set|update|change|edit)\s+(my\s+)?(monthly\s+)?budget\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'finance',
      capabilityId: 'add_expense_or_income',
      intentId: MilkyIntentId.addExpenseOrIncome,
      category: MilkyCategory.productivity,
      priority: 83,
      requiredFeature: AppFeature.expenseTracker,
      requiresConfirmation: true,
      requiredSlots: ['amount', 'title'],
      triggerPatterns: [
        RegExp(r'\b(add|log|record)\s+(an?\s+)?(expense|spending|income|earning)\b'),
        RegExp(r'\bi\s+(spent|earned|received)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'finance',
      capabilityId: 'delete_expense',
      intentId: MilkyIntentId.deleteExpense,
      category: MilkyCategory.productivity,
      priority: 83,
      requiredFeature: AppFeature.expenseTracker,
      requiresConfirmation: true,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(delete|remove)\s+(an?\s+|the\s+|my\s+)?(expense|transaction|income)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'finance',
      capabilityId: 'show_finance_summary',
      intentId: MilkyIntentId.showFinanceSummary,
      category: MilkyCategory.productivity,
      priority: 82,
      requiredFeature: AppFeature.expenseTracker,
      triggerPatterns: [
        RegExp(r'\b(how much did i spend|how much income|show.*expenses?|available balance|monthly budget|financial|spending summary)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Priority & Organize Matrix (Priority 81)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'matrix',
      capabilityId: 'create_matrix_task',
      intentId: MilkyIntentId.createMatrixTask,
      category: MilkyCategory.productivity,
      priority: 81,
      requiredFeature: AppFeature.priorityMatrix,
      triggerPatterns: [
        RegExp(r'\b(add|create)\s+.*(priority\s*matrix|organize\s*matrix|quadrant|urgent\s*important)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'matrix',
      capabilityId: 'show_matrix_tasks',
      intentId: MilkyIntentId.showMatrixTasks,
      category: MilkyCategory.productivity,
      priority: 81,
      requiredFeature: AppFeature.priorityMatrix,
      triggerPatterns: [
        RegExp(r'\b(show|list|view)\s+(my\s+)?(priority\s*matrix|organize\s*matrix|quadrant\s*tasks?)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // To-Do Tasks (Priority 78-80)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'todo',
      capabilityId: 'reschedule_overdue_tasks',
      intentId: MilkyIntentId.rescheduleOverdueTasks,
      category: MilkyCategory.productivity,
      priority: 80,
      requiresConfirmation: true,
      triggerPatterns: [
        RegExp(r'\b(reschedule|move)\s+(all\s+)?overdue\s+tasks?\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'todo',
      capabilityId: 'delete_task',
      intentId: MilkyIntentId.deleteTask,
      category: MilkyCategory.productivity,
      priority: 80,
      requiresConfirmation: true,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(delete|remove|erase)\s+(a\s+|the\s+|my\s+)?task\b'),
        RegExp(r'\b(delete|remove)\s+.+\s+task\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'todo',
      capabilityId: 'update_task',
      intentId: MilkyIntentId.updateTask,
      category: MilkyCategory.productivity,
      priority: 79,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(mark|complete|finish|done with|check off|reopen|move|update)\s+.*task\b'),
        RegExp(r'\b(mark|complete|finish)\s+.+\s+(as\s+)?(done|completed?)\b'),
        RegExp(r'\b(move|change)\s+(my\s+)?.+\s+(deadline|priority)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'todo',
      capabilityId: 'create_task',
      intentId: MilkyIntentId.createTask,
      category: MilkyCategory.productivity,
      priority: 78,
      requiresConfirmation: true,
      requiredSlots: ['title', 'dueDate'],
      triggerPatterns: [
        RegExp(r'\b(create|add|new|make|schedule)\s+(a\s+|an\s+)?(.+\s+)?task\b'),
        RegExp(r'\bremind me to\s+.+'),
        RegExp(r'\badd\s+.+\s+to my tasks?\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'todo',
      capabilityId: 'show_tasks',
      intentId: MilkyIntentId.showTasks,
      category: MilkyCategory.productivity,
      priority: 77,
      triggerPatterns: [
        RegExp(r'\b(show|list|view|get|check|what are|what is)\s+(my\s+|today.?s\s+|all\s+|pending\s+|high[- ]priority\s+|urgent\s+|overdue\s+)?tasks?\b'),
        RegExp(r'\b(today.?s tasks?|what is overdue|anything pending|what do i need to complete|work is remaining)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Habits (Priority 74-76)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'habits',
      capabilityId: 'create_habit',
      intentId: MilkyIntentId.createHabit,
      category: MilkyCategory.productivity,
      priority: 76,
      requiredFeature: AppFeature.habits,
      requiresConfirmation: true,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(create|add|start|new)\s+(a\s+|an\s+)?(daily\s+|weekly\s+)?.*habit\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'habits',
      capabilityId: 'delete_habit',
      intentId: MilkyIntentId.deleteHabit,
      category: MilkyCategory.productivity,
      priority: 76,
      requiredFeature: AppFeature.habits,
      requiresConfirmation: true,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(delete|remove)\s+(a\s+|the\s+|my\s+)?.*habit\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'habits',
      capabilityId: 'pause_resume_habit',
      intentId: MilkyIntentId.pauseResumeHabit,
      category: MilkyCategory.productivity,
      priority: 75,
      requiredFeature: AppFeature.habits,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(pause|resume)\s+(the\s+|my\s+)?.*habit\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'habits',
      capabilityId: 'update_habit',
      intentId: MilkyIntentId.updateHabit,
      category: MilkyCategory.productivity,
      priority: 75,
      requiredFeature: AppFeature.habits,
      requiredSlots: ['habitTitle'],
      triggerPatterns: [
        RegExp(r'\b(update|mark|complete|log|finish|check)\s+(my\s+)?.*habit\b'),
        RegExp(r'\bhabit\s+(progress|done|completed?)\b'),
        RegExp(r'\bmark\s+(exercise|reading|meditation|walking|water|journaling)\s+(as\s+)?(done|completed?)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'habits',
      capabilityId: 'show_habits',
      intentId: MilkyIntentId.showHabits,
      category: MilkyCategory.productivity,
      priority: 74,
      requiredFeature: AppFeature.habits,
      triggerPatterns: [
        RegExp(r'\b(show|list|view|check|which|what are)\s+(my\s+|pending\s+|today.?s\s+|completed\s+)?habits?\b'),
        RegExp(r'\b(habits? (are|is) pending|habit streak|how is my .*habit going)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Studies & Syllabus (Priority 72-73)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'studies',
      capabilityId: 'create_subject',
      intentId: MilkyIntentId.createSubject,
      category: MilkyCategory.productivity,
      priority: 73,
      requiredFeature: AppFeature.subjects,
      requiresConfirmation: true,
      triggerPatterns: [
        RegExp(r'\b(add|create)\s+.*\bto\s+my\s+study\s+plan\b'),
        RegExp(r'\b(add|create|new)\s+(a\s+)?subject\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'studies',
      capabilityId: 'create_study_item',
      intentId: MilkyIntentId.createStudyItem,
      category: MilkyCategory.productivity,
      priority: 73,
      requiredFeature: AppFeature.subjects,
      triggerPatterns: [
        RegExp(r'\b(add|create)\s+(a\s+)?study\s+(assignment|exam|item)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'studies',
      capabilityId: 'show_studies',
      intentId: MilkyIntentId.showStudies,
      category: MilkyCategory.productivity,
      priority: 72,
      requiredFeature: AppFeature.subjects,
      triggerPatterns: [
        RegExp(r'\b(plan my study day|study work is pending|show.*study|show.*subjects?|study schedule|study progress)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Timetable & Calendar (Priority 70-71)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'timetable',
      capabilityId: 'find_free_time',
      intentId: MilkyIntentId.findFreeTime,
      category: MilkyCategory.productivity,
      priority: 71,
      requiredFeature: AppFeature.calendar,
      triggerPatterns: [
        RegExp(r'\b(when am i free|free time|free slots?|any conflicts?|schedule conflicts?)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'timetable',
      capabilityId: 'create_schedule_event',
      intentId: MilkyIntentId.createScheduleEvent,
      category: MilkyCategory.productivity,
      priority: 71,
      requiredFeature: AppFeature.calendar,
      requiresConfirmation: true,
      triggerPatterns: [
        RegExp(r'\b(add|create|schedule)\s+(a\s+|an\s+)?(calendar\s+event|event|class|meeting|session)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'timetable',
      capabilityId: 'delete_schedule_event',
      intentId: MilkyIntentId.deleteScheduleEvent,
      category: MilkyCategory.productivity,
      priority: 71,
      requiredFeature: AppFeature.calendar,
      requiresConfirmation: true,
      triggerPatterns: [
        RegExp(r'\b(delete|remove|cancel)\s+(the\s+|my\s+)?(event|schedule|class|meeting)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'timetable',
      capabilityId: 'show_timetable',
      intentId: MilkyIntentId.showTimetable,
      category: MilkyCategory.productivity,
      priority: 70,
      requiredFeature: AppFeature.calendar,
      triggerPatterns: [
        RegExp(r'\b(show|view|check|what is)\s+(my\s+|today.?s\s+|tomorrow.?s\s+)?(next\s+)?(timetable|schedule|calendar|events?|next class)\b'),
        RegExp(r'\b(what is my next schedule|tomorrow.?s timetable|today.?s timetable)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Analytics (Priority 69)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'analytics',
      capabilityId: 'show_analytics',
      intentId: MilkyIntentId.showAnalytics,
      category: MilkyCategory.productivity,
      priority: 69,
      requiredFeature: AppFeature.analytics,
      triggerPatterns: [
        RegExp(r'\b(how productive was i|weekly productivity report|monthly productivity report|productivity report|analytics|consistent with|weakest productivity|compare this week|show my progress)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Journal & Notes (Priority 67-68)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'journal',
      capabilityId: 'create_journal_entry',
      intentId: MilkyIntentId.createJournalEntry,
      category: MilkyCategory.productivity,
      priority: 68,
      requiredFeature: AppFeature.notes,
      triggerPatterns: [
        RegExp(r'\b(create|add|write|new)\s+(a\s+)?(journal|note)(\s+entry)?\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'journal',
      capabilityId: 'delete_journal_entry',
      intentId: MilkyIntentId.deleteJournalEntry,
      category: MilkyCategory.productivity,
      priority: 68,
      requiredFeature: AppFeature.notes,
      requiresConfirmation: true,
      triggerPatterns: [
        RegExp(r'\b(delete|remove)\s+(a\s+|the\s+|my\s+)?(journal|note)(\s+entry)?\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'journal',
      capabilityId: 'show_journal_entries',
      intentId: MilkyIntentId.showJournalEntries,
      category: MilkyCategory.productivity,
      priority: 67,
      requiredFeature: AppFeature.notes,
      triggerPatterns: [
        RegExp(r'\b(show|view|search|list|find)\s+(my\s+)?(journal|notes?)(\s+entries)?\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Goals, Milestones & Career Roadmap (Priority 65-66)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'goals_career',
      capabilityId: 'create_career_node',
      intentId: MilkyIntentId.createCareerNode,
      category: MilkyCategory.productivity,
      priority: 66,
      requiredFeature: AppFeature.goals,
      requiresConfirmation: true,
      requiredSlots: ['title'],
      triggerPatterns: [
        RegExp(r'\b(create|add|set|new)\s+(a\s+)?(goal|milestone|career\s+node|roadmap\s+item)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'goals_career',
      capabilityId: 'delete_career_node',
      intentId: MilkyIntentId.deleteCareerNode,
      category: MilkyCategory.productivity,
      priority: 66,
      requiredFeature: AppFeature.goals,
      requiresConfirmation: true,
      triggerPatterns: [
        RegExp(r'\b(delete|remove)\s+(a\s+|the\s+|my\s+)?(goal|milestone|roadmap\s+item)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'goals_career',
      capabilityId: 'show_goals_and_roadmap',
      intentId: MilkyIntentId.showGoalsAndRoadmap,
      category: MilkyCategory.productivity,
      priority: 65,
      requiredFeature: AppFeature.goals,
      triggerPatterns: [
        RegExp(r'\b(show|list|view|check|what are)\s+(my\s+)?(goals?|milestones?|career\s*roadmap|roadmap)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Profile, Settings, Notifications & Plans (Priority 60-64)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'plans',
      capabilityId: 'show_plans_and_subscription',
      intentId: MilkyIntentId.showPlansAndSubscription,
      category: MilkyCategory.productivity,
      priority: 64,
      triggerPatterns: [
        RegExp(r'\b(what is my plan|current subscription|explain.*plans?|free vs pro|upgrade to pro|how to upgrade|renew subscription)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'profile_settings',
      capabilityId: 'toggle_theme',
      intentId: MilkyIntentId.toggleTheme,
      category: MilkyCategory.productivity,
      priority: 63,
      triggerPatterns: [
        RegExp(r'\b(switch to|enable|turn on|toggle)\s+(dark|light)\s*(mode|theme)?\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'profile_settings',
      capabilityId: 'show_notifications',
      intentId: MilkyIntentId.showNotifications,
      category: MilkyCategory.productivity,
      priority: 62,
      triggerPatterns: [
        RegExp(r'\b(show|check|view)\s+(my\s+)?notifications?\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'profile_settings',
      capabilityId: 'clear_notifications',
      intentId: MilkyIntentId.clearNotifications,
      category: MilkyCategory.productivity,
      priority: 62,
      requiresConfirmation: true,
      triggerPatterns: [
        RegExp(r'\b(clear|delete)\s+(all\s+)?notifications?\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'profile_settings',
      capabilityId: 'sync_cloud_data',
      intentId: MilkyIntentId.syncCloudData,
      category: MilkyCategory.productivity,
      priority: 62,
      triggerPatterns: [
        RegExp(r'\b(sync|refresh)\s+(my\s+)?(data|cloud|account)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'profile_settings',
      capabilityId: 'logout_request',
      intentId: MilkyIntentId.logoutRequest,
      category: MilkyCategory.productivity,
      priority: 61,
      requiresConfirmation: true,
      triggerPatterns: [
        RegExp(r'\b(log\s*out|sign\s*out)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'profile_settings',
      capabilityId: 'show_profile_and_settings',
      intentId: MilkyIntentId.showProfileAndSettings,
      category: MilkyCategory.productivity,
      priority: 60,
      triggerPatterns: [
        RegExp(r'\b(show|view)\s+(my\s+)?(profile|account\s+settings?|preferences?)\b'),
      ],
    ),

    // -------------------------------------------------------------------------
    // Category B — General Conversation (Priority 50-55)
    // -------------------------------------------------------------------------
    MilkyCapabilityDefinition(
      moduleId: 'general',
      capabilityId: 'greeting',
      intentId: MilkyIntentId.greeting,
      category: MilkyCategory.general,
      priority: 55,
      triggerPatterns: [
        RegExp(r'^(hi|hello|hey|good morning|good afternoon|good evening|greetings)$'),
        RegExp(r'\b(hello milky|hi milky|hey milky)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'general',
      capabilityId: 'general_help',
      intentId: MilkyIntentId.generalHelp,
      category: MilkyCategory.general,
      priority: 54,
      triggerPatterns: [
        RegExp(r'\b(help|what can you do|commands|how do i use|guide)\b'),
      ],
    ),
    MilkyCapabilityDefinition(
      moduleId: 'general',
      capabilityId: 'small_talk',
      intentId: MilkyIntentId.smallTalk,
      category: MilkyCategory.general,
      priority: 52,
      triggerPatterns: [
        RegExp(r'\b(how are you|what is your name|who are you|who developed you|who created you|who made you|what is your age|how old are you)\b'),
        RegExp(r'\b(tell me a joke|joke|motivate me|motivation|quote|productivity tip|give me a tip)\b'),
        RegExp(r'\b(thank you|thanks|bye|goodbye|see you)\b'),
      ],
    ),
  ];

  /// Resolve normalized text to the highest-priority matching capability.
  static MilkyCapabilityDefinition? detectCapability(String normalized) {
    final sorted = [...capabilities]..sort((a, b) => b.priority.compareTo(a.priority));
    for (final cap in sorted) {
      for (final p in cap.triggerPatterns) {
        if (p.hasMatch(normalized)) {
          return cap;
        }
      }
    }
    return null;
  }
}

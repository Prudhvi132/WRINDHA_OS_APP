import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/subscription_config.dart';
import '../../models/analytics_models.dart';
import '../../models/models.dart';
import 'milky_capability_registry.dart';
import 'milky_models.dart';
import 'milky_nlu.dart';
import 'milky_planning_engine.dart';
import 'milky_preferences.dart';
import 'milky_reminder_and_insights.dart';
import 'milky_screen_registry.dart';
import 'milky_workspace.dart';
import 'tutorial_mode_manager.dart';

export 'milky_workspace.dart';

/// Milky's unified, context-aware rule-based intelligence engine.
/// Both typed text and recognized speech pass through [processInput].
class MilkyRuleEngine {
  final MilkyWorkspace workspace;
  final UserPreferenceManager preferenceManager;
  final MilkyReminderService reminderService;
  MilkyUserPreferences preferences;
  MilkyProposedPlan? _pendingPlan;
  int _msgSeq = 0;

  MilkyRuleEngine({
    required this.workspace,
    UserPreferenceManager? preferenceManager,
    MilkyReminderService? reminderService,
    MilkyUserPreferences? initialPreferences,
  })  : preferenceManager = preferenceManager ?? UserPreferenceManager(),
        reminderService = reminderService ?? DeviceMilkyReminderService(),
        preferences = initialPreferences ?? MilkyUserPreferences();

  Future<MilkyEngineResult> processInput(
    String rawInput, {
    MilkyContext? currentContext,
    bool fromVoice = false,
    DateTime? now,
  }) async {
    final clock = now ?? DateTime.now();
    final sanitized = MilkyNlu.sanitizeInput(rawInput);

    if (sanitized.isEmpty) {
      return _result(
        text: "I didn't catch that. Type or say a command like \"Show today's tasks\" or \"How is my day going?\".",
        intentId: MilkyIntentId.generalHelp,
        category: MilkyCategory.general,
        nextContext: currentContext,
        chips: const ["Show today's tasks", 'How is my day going?', 'Help'],
        fromVoice: fromVoice,
        now: clock,
      );
    }

    final normalized = MilkyNlu.normalize(sanitized);

    // Expire stale multi-turn / follow-up context after 5 minutes.
    final activeContext = (currentContext != null &&
            clock.difference(currentContext.updatedAt).inMinutes < 5)
        ? currentContext
        : null;

    // 1. Active confirmation or slot-filling context takes precedence.
    if (activeContext != null &&
        (activeContext.awaitingConfirmation || activeContext.awaitingSlot != null)) {
      if (MilkyNlu.isNegative(normalized)) {
        return _result(
          text: 'Okay, I cancelled that. No changes were made.',
          intentId: activeContext.pendingIntent,
          category: MilkyCategory.productivity,
          nextContext: null,
          chips: const ["Show today's tasks", 'How is my day going?', 'Help'],
          fromVoice: fromVoice,
          now: clock,
        );
      }
      if (activeContext.awaitingConfirmation) {
        return _handleConfirmation(activeContext, normalized, fromVoice: fromVoice, now: clock);
      }
      return _handleSlotResponse(activeContext, sanitized, normalized, fromVoice: fromVoice, now: clock);
    }

    // 2. Context-aware follow-up resolution (e.g., "Which ones are urgent?", "Mark the first one done").
    if (activeContext != null && activeContext.lastModule != null) {
      final followUp = _tryFollowUp(activeContext, normalized, fromVoice: fromVoice, now: clock);
      if (followUp != null) return followUp;
    }

    // 3. Centralized Capability Registry lookup.
    final capability = MilkyCapabilityRegistry.detectCapability(normalized);
    if (capability == null) {
      return _result(
        text: "I'm not sure I understood that yet. You can ask me about tasks, habits, timetable, studies, focus sessions, expenses, journal notes, goals, analytics, or settings.",
        intentId: MilkyIntentId.unknownIntent,
        category: MilkyCategory.unsupported,
        chips: const ['Help', 'How is my day going?', "Show today's tasks"],
        fromVoice: fromVoice,
        now: clock,
      );
    }

    // 4. Enforce authentication for all productivity modules.
    if (capability.category == MilkyCategory.productivity && !workspace.isLoggedIn) {
      return _result(
        text: 'Please sign in to your WrindhaOS account first so I can safely access your personal productivity data.',
        intentId: capability.intentId,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: clock,
      );
    }

    // 5. Enforce WrindhaOS Pro / Free plan restrictions via FeatureAccessService rules.
    if (capability.requiredFeature != null && !workspace.hasAccess(capability.requiredFeature!)) {
      return _result(
        text: '${capability.requiredFeature!.displayName} is a WrindhaOS Pro feature. Would you like to view WrindhaOS Plans?',
        intentId: capability.intentId,
        category: MilkyCategory.productivity,
        chips: const ['Open Plans', 'What is my plan?'],
        fromVoice: fromVoice,
        now: clock,
      );
    }

    return _dispatchCapability(capability, sanitized, normalized, fromVoice: fromVoice, now: clock);
  }

  MilkyEngineResult? _tryFollowUp(
    MilkyContext ctx,
    String normalized, {
    required bool fromVoice,
    required DateTime now,
  }) {
    if (!workspace.isLoggedIn) return null;

    if (ctx.lastModule == 'todo') {
      if (RegExp(r'\b(which|show|filter).*(urgent|high[- ]priority|priority 1)\b').hasMatch(normalized)) {
        final urgent = workspace.tasks.where((t) => !t.isCompleted && t.priority == 1).toList();
        if (urgent.isEmpty) {
          return _result(
            text: 'None of your pending tasks are marked urgent right now.',
            intentId: MilkyIntentId.showTasks,
            category: MilkyCategory.productivity,
            nextContext: _followUpContext(MilkyIntentId.showTasks, 'todo', const [], now),
            fromVoice: fromVoice,
            now: now,
          );
        }
        final lines = urgent.take(5).map((t) => '• ${t.title} (${t.dueDateLabel})').join('\n');
        return _result(
          text: 'You have ${urgent.length} urgent pending task(s):\n$lines',
          intentId: MilkyIntentId.showTasks,
          category: MilkyCategory.productivity,
          nextContext: _followUpContext(MilkyIntentId.showTasks, 'todo', urgent.map((t) => t.id).toList(), now),
          chips: const ['Mark the first one done', 'Plan my day'],
          fromVoice: fromVoice,
          now: now,
        );
      }
      final idx = MilkyNlu.extractOrdinalIndex(normalized);
      if (idx != null && RegExp(r'\b(mark|complete|finish|done)\b').hasMatch(normalized)) {
        if (idx < ctx.lastResultIds.length) {
          final id = ctx.lastResultIds[idx];
          final match = workspace.tasks.where((t) => t.id == id).firstOrNull;
          if (match != null) {
            if (!match.isCompleted) workspace.toggleTaskCompletion(match.id);
            return _result(
              text: 'Marked "${match.title}" as completed.',
              intentId: MilkyIntentId.updateTask,
              category: MilkyCategory.productivity,
              nextContext: _followUpContext(MilkyIntentId.updateTask, 'todo', ctx.lastResultIds, now),
              fromVoice: fromVoice,
              now: now,
            );
          }
        }
      }
    }

    if (ctx.lastModule == 'timetable' && RegExp(r'\btomorrow\b').hasMatch(normalized)) {
      return _handleShowTimetable('tomorrow', fromVoice: fromVoice, now: now);
    }

    return null;
  }

  Future<MilkyEngineResult> _dispatchCapability(
    MilkyCapabilityDefinition cap,
    String sanitized,
    String normalized, {
    required bool fromVoice,
    required DateTime now,
  }) async {
    switch (cap.intentId) {
      case MilkyIntentId.unsupportedRequest:
        return _result(
          text: "I can't browse live internet news, YouTube videos, movie showtimes, or live weather. I'm built to help you run every module inside WrindhaOS.",
          intentId: cap.intentId,
          category: MilkyCategory.unsupported,
          chips: const ['How is my day going?', "Show today's tasks", 'Help'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.unknownIntent:
        return _result(
          text: "I didn't quite catch that. Try asking about tasks, habits, timetable, studies, finance, analytics, or say \"Help\".",
          intentId: cap.intentId,
          category: MilkyCategory.unsupported,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.greeting:
        final firstName = workspace.isLoggedIn && workspace.userName.trim().isNotEmpty
            ? ' ${workspace.userName.trim().split(' ').first}'
            : '';
        return _result(
          text: "Hi$firstName! I'm Milky, your WrindhaOS conversational control centre. How can I help you today?",
          intentId: cap.intentId,
          category: MilkyCategory.general,
          chips: const ['How is my day going?', "Show today's tasks", 'Show my habits', 'Plan my day'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.smallTalk:
        return _handleSmallTalk(normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.generalKnowledge:
        return _handleGeneralKnowledge(normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.generalHelp:
        return _handleGeneralHelp(fromVoice: fromVoice, now: now);

      // Dashboard & Planning
      case MilkyIntentId.dashboardSummary:
        return _handleDashboardSummary(fromVoice: fromVoice, now: now);
      case MilkyIntentId.dailyPlanning:
      case MilkyIntentId.autoPlanDay:
        return _handleAutoPlanDay(fromVoice: fromVoice, now: now);
      case MilkyIntentId.autoPlanWeek:
        return _result(
          text: AutomaticPlanningEngine.buildWeeklyPlan(
            now: now,
            tasks: workspace.tasks,
            habits: workspace.habits,
            events: workspace.calendarEvents,
            goals: workspace.careerNodes,
            prefs: preferences,
          ),
          intentId: MilkyIntentId.autoPlanWeek,
          category: MilkyCategory.productivity,
          chips: const ['Plan my day', 'Plan my month'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.autoPlanMonth:
        return _result(
          text: AutomaticPlanningEngine.buildMonthlyPlan(
            now: now,
            tasks: workspace.tasks,
            goals: workspace.careerNodes,
          ),
          intentId: MilkyIntentId.autoPlanMonth,
          category: MilkyCategory.productivity,
          chips: const ['Plan my week', 'Create a goal'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.dynamicReschedule:
        return _handleDynamicReschedule(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.explainTaskPriority:
        return _handleExplainTaskPriority(fromVoice: fromVoice, now: now);
      case MilkyIntentId.goalToAction:
        return _startGoalToAction(sanitized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.recoverMissedTasks:
        return _handleRecoverMissedTasks(fromVoice: fromVoice, now: now);
      case MilkyIntentId.scheduleReminder:
        return _handleScheduleReminder(sanitized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.configureReminderSettings:
        return _handleConfigureReminders(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.updateProductivityPreferences:
      case MilkyIntentId.showRecommendations:
        if (normalized.contains('reset')) {
          preferences = MilkyUserPreferences();
          return _result(
            text: 'Your Milky productivity preferences have been reset to defaults.',
            intentId: MilkyIntentId.updateProductivityPreferences,
            category: MilkyCategory.productivity,
            fromVoice: fromVoice,
            now: now,
          );
        }
        return _result(
          text: ProductivityRecommendationEngine.buildRecommendations(workspace, preferences, now: now),
          intentId: MilkyIntentId.showRecommendations,
          category: MilkyCategory.productivity,
          chips: const ['Plan my day', 'Reset my preferences'],
          fromVoice: fromVoice,
          now: now,
        );

      // Tutorial Mode
      case MilkyIntentId.startTutorialMode:
        return _startTutorialMode(fromVoice: fromVoice, now: now);
      case MilkyIntentId.tutorialModuleGuide:
        return _handleTutorialModuleGuide(sanitized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.tutorialProgress:
        return _result(
          text: TutorialModeManager.formatProgress(preferences),
          intentId: MilkyIntentId.tutorialProgress,
          category: MilkyCategory.general,
          chips: const ['Teach me To-Do', 'Teach me Habits', 'Plan my day'],
          fromVoice: fromVoice,
          now: now,
        );

      // To-Do
      case MilkyIntentId.createTask:
        return _startCreateTask(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.showTasks:
        return _handleShowTasks(normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.updateTask:
        return _handleUpdateTask(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.deleteTask:
        return _startDeleteTask(sanitized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.rescheduleOverdueTasks:
        return _startConfirm(
          intentId: MilkyIntentId.rescheduleOverdueTasks,
          prompt: 'Would you like me to move all overdue tasks to Tomorrow?',
          fromVoice: fromVoice,
          now: now,
        );

      // Matrices
      case MilkyIntentId.showMatrixTasks:
        return _handleShowMatrixTasks(normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.createMatrixTask:
        return _handleCreateMatrixTask(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.updateMatrixTask:
      case MilkyIntentId.deleteMatrixTask:
        return _result(
          text: 'Opening Priority Matrix so you can review and manage quadrant items.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          navigationTarget: MilkyNavigationTarget.priorityMatrix,
          fromVoice: fromVoice,
          now: now,
        );

      // Habits
      case MilkyIntentId.showHabits:
        return _handleShowHabits(normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.createHabit:
        return _startCreateHabit(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.updateHabit:
        return _handleUpdateHabit(sanitized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.editHabit:
        return _result(
          text: 'Opening Habits so you can edit schedule days and habit details.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          navigationTarget: MilkyNavigationTarget.habits,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.pauseResumeHabit:
        return _handlePauseResumeHabit(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.deleteHabit:
        return _startDeleteHabit(sanitized, fromVoice: fromVoice, now: now);

      // Studies
      case MilkyIntentId.showStudies:
        return _handleShowStudies(fromVoice: fromVoice, now: now);
      case MilkyIntentId.createSubject:
        return _startCreateSubject(sanitized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.createStudyItem:
        return _handleCreateStudyItem(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.toggleStudyItem:
      case MilkyIntentId.createStudyUnit:
      case MilkyIntentId.toggleStudyTopic:
      case MilkyIntentId.deleteStudyEntity:
        return _result(
          text: 'Opening Studies & Syllabus Planner for you.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          navigationTarget: MilkyNavigationTarget.studies,
          fromVoice: fromVoice,
          now: now,
        );

      // Timetable
      case MilkyIntentId.showTimetable:
        return _handleShowTimetable(normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.findFreeTime:
        return _handleFindFreeTime(normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.createScheduleEvent:
        return _startCreateScheduleEvent(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.updateScheduleEvent:
        return _result(
          text: 'Opening Timetable so you can reschedule or edit that event.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          navigationTarget: MilkyNavigationTarget.timetable,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.deleteScheduleEvent:
        return _startDeleteScheduleEvent(sanitized, fromVoice: fromVoice, now: now);

      // Focus
      case MilkyIntentId.focusAssistance:
        return _result(
          text: 'Opening Focus Centre for you. A 25-minute Pomodoro session is a great way to build momentum.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          navigationTarget: MilkyNavigationTarget.focusCentre,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.logFocusSession:
        return _handleLogFocusSession(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.showFocusStats:
        return _result(
          text: 'Your current Focus Score is ${workspace.focusScore} with an active streak of ${workspace.activeStreak} day(s).',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          chips: const ['Open Focus Centre', 'Start 25-minute focus session'],
          fromVoice: fromVoice,
          now: now,
        );

      // Finance
      case MilkyIntentId.showFinanceSummary:
        return _handleShowFinanceSummary(normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.addExpenseOrIncome:
        return _startAddExpenseOrIncome(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.editMonthlyBudget:
        return _startEditMonthlyBudget(sanitized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.deleteExpense:
        return _startDeleteExpense(sanitized, fromVoice: fromVoice, now: now);

      // Analytics
      case MilkyIntentId.showAnalytics:
        return _handleShowAnalytics(normalized, fromVoice: fromVoice, now: now);

      // Journal
      case MilkyIntentId.showJournalEntries:
        return _handleShowJournal(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.createJournalEntry:
        return _startCreateJournal(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.updateJournalEntry:
        return _result(
          text: 'Opening Notes & Journal so you can edit your entry.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          navigationTarget: MilkyNavigationTarget.notes,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.deleteJournalEntry:
        return _startDeleteJournal(sanitized, fromVoice: fromVoice, now: now);

      // Goals & Career Roadmap
      case MilkyIntentId.showGoalsAndRoadmap:
        return _handleShowGoalsAndRoadmap(fromVoice: fromVoice, now: now);
      case MilkyIntentId.createCareerNode:
        return _startCreateCareerNode(sanitized, normalized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.toggleCareerNode:
        return _handleToggleCareerNode(sanitized, fromVoice: fromVoice, now: now);
      case MilkyIntentId.deleteCareerNode:
        return _startDeleteCareerNode(sanitized, fromVoice: fromVoice, now: now);

      // Profile, Settings & Plans
      case MilkyIntentId.showProfileAndSettings:
        return _result(
          text: 'Signed in as ${workspace.userName} (${workspace.userEmail.isEmpty ? "local session" : workspace.userEmail}). Plan: ${workspace.currentPlan.displayName}. Theme: ${workspace.isDarkMode ? "Dark" : "Light"}.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          chips: const ['Switch to dark mode', 'Open Profile', 'Sync my data'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.updateProfileName:
        return _result(
          text: 'Opening Profile & Settings to update your display name.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          navigationTarget: MilkyNavigationTarget.profile,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.toggleTheme:
        final wantDark = normalized.contains('dark') ? true : (normalized.contains('light') ? false : null);
        workspace.toggleTheme(wantDark);
        return _result(
          text: 'Switched WrindhaOS to ${workspace.isDarkMode ? "Dark" : "Light"} mode.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.showNotifications:
        final notifs = workspace.notifications;
        if (notifs.isEmpty) {
          return _result(
            text: 'You have no notifications right now.',
            intentId: cap.intentId,
            category: MilkyCategory.productivity,
            fromVoice: fromVoice,
            now: now,
          );
        }
        final lines = notifs.take(4).map((n) => '• ${n.title}: ${n.message}').join('\n');
        return _result(
          text: 'You have ${notifs.length} notification(s):\n$lines',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          chips: const ['Clear notifications'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.clearNotifications:
        return _startConfirm(
          intentId: MilkyIntentId.clearNotifications,
          prompt: 'Are you sure you want to clear all notifications?',
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.syncCloudData:
        await workspace.syncAllDataFromCloud();
        return _result(
          text: 'Your WrindhaOS data has been synced with the cloud.',
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.logoutRequest:
        return _startConfirm(
          intentId: MilkyIntentId.logoutRequest,
          prompt: 'Are you sure you want to log out of WrindhaOS?',
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.showPlansAndSubscription:
        final plan = workspace.currentPlan;
        final planMsg = plan.isPro
            ? 'You are currently on WrindhaOS Pro, with unlimited habits, unlimited subjects, Focus Centre, Finance, Journal, Goals, and Analytics unlocked.'
            : 'You are on the Free Plan (up to ${workspace.getHabitLimit()} habits and ${workspace.getSubjectLimit()} subjects, plus To-Do & Timetable). WrindhaOS Pro unlocks Focus Centre, Analytics, Finance, Journal, Priority Matrix, and Career Roadmap.';
        return _result(
          text: planMsg,
          intentId: cap.intentId,
          category: MilkyCategory.productivity,
          chips: const ['Open Plans', 'Open Payment History'],
          fromVoice: fromVoice,
          now: now,
        );

      // Centralized Navigation
      case MilkyIntentId.openScreen:
        return _handleOpenScreen(normalized, fromVoice: fromVoice, now: now);
    }
  }

  // ---------------------------------------------------------------------------
  // Confirmation & Slot-Filling Engine
  // ---------------------------------------------------------------------------
  Future<MilkyEngineResult> _handleConfirmation(
    MilkyContext ctx,
    String normalized, {
    required bool fromVoice,
    required DateTime now,
  }) async {
    if (!MilkyNlu.isAffirmative(normalized)) {
      return _result(
        text: 'Please reply with "Yes" to confirm or "Cancel" to abort.',
        intentId: ctx.pendingIntent,
        category: MilkyCategory.productivity,
        nextContext: ctx.copyWith(updatedAt: now),
        chips: const ['Yes', 'No'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    switch (ctx.pendingIntent) {
      case MilkyIntentId.createTask:
        final title = ctx.slots['title'] ?? '';
        final dueDateLabel = ctx.slots['dueDate'] ?? 'Today';
        final dueTime = ctx.slots['dueTime'];
        final priority = int.tryParse(ctx.slots['priority'] ?? '1') ?? 1;
        final parsed = ctx.slots['dueIso'] != null ? DateTime.tryParse(ctx.slots['dueIso']!) : null;
        workspace.addTask(title, 'Personal Growth', dueDateLabel, priority: priority, dueDate: parsed, dueTime: dueTime);
        return _result(
          text: 'Your task "$title" for $dueDateLabel${dueTime != null ? " at $dueTime" : ""} has been created.',
          intentId: MilkyIntentId.createTask,
          category: MilkyCategory.productivity,
          chips: const ["Show today's tasks", 'Plan my day'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.deleteTask:
        final id = ctx.slots['id'] ?? '';
        final title = ctx.slots['title'] ?? 'task';
        await workspace.deleteTask(id);
        return _result(
          text: 'Task "$title" has been deleted.',
          intentId: MilkyIntentId.deleteTask,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.rescheduleOverdueTasks:
        workspace.rescheduleOverdueTasksToTomorrow();
        return _result(
          text: 'All overdue tasks have been rescheduled to Tomorrow.',
          intentId: MilkyIntentId.rescheduleOverdueTasks,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.createHabit:
        final title = ctx.slots['title'] ?? '';
        final freq = ctx.slots['frequency'] ?? 'DAILY';
        workspace.addHabit(Habit(id: 'hab_${now.microsecondsSinceEpoch}', title: title, frequency: freq));
        return _result(
          text: 'Created your $freq habit "$title".',
          intentId: MilkyIntentId.createHabit,
          category: MilkyCategory.productivity,
          chips: const ['Show my habits'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.deleteHabit:
        await workspace.deleteHabit(ctx.slots['id'] ?? '');
        return _result(
          text: 'Habit "${ctx.slots['title']}" has been deleted.',
          intentId: MilkyIntentId.deleteHabit,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.createSubject:
        final name = ctx.slots['title'] ?? '';
        workspace.addSubject(StudySubject(id: 'sub_${now.microsecondsSinceEpoch}', name: name));
        return _result(
          text: 'Added "$name" to your study subjects.',
          intentId: MilkyIntentId.createSubject,
          category: MilkyCategory.productivity,
          chips: const ['Show my studies'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.createScheduleEvent:
        final title = ctx.slots['title'] ?? '';
        final date = DateTime.tryParse(ctx.slots['dueIso'] ?? '') ?? now;
        final hour = int.tryParse(ctx.slots['hour'] ?? '10') ?? 10;
        final minute = int.tryParse(ctx.slots['minute'] ?? '0') ?? 0;
        workspace.addCalendarEvent(
          title,
          '',
          date,
          TimeOfDay(hour: hour, minute: minute),
          TimeOfDay(hour: (hour + 1) % 24, minute: minute),
          'Workspace',
          'Focus Session',
        );
        return _result(
          text: 'Scheduled "$title" on your timetable.',
          intentId: MilkyIntentId.createScheduleEvent,
          category: MilkyCategory.productivity,
          chips: const ['Show my timetable'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.deleteScheduleEvent:
        await workspace.deleteCalendarEvent(ctx.slots['id'] ?? '');
        return _result(
          text: 'Removed "${ctx.slots['title']}" from your timetable.',
          intentId: MilkyIntentId.deleteScheduleEvent,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.addExpenseOrIncome:
        final amount = double.tryParse(ctx.slots['amount'] ?? '0') ?? 0;
        final title = ctx.slots['title'] ?? 'Entry';
        final category = ctx.slots['category'] ?? 'General';
        final isIncome = ctx.slots['isIncome'] == 'true';
        workspace.addExpense(title, category, amount, isIncome: isIncome);
        return _result(
          text: 'Recorded ${isIncome ? "income" : "expense"} of ₹${amount.toStringAsFixed(0)} for $title ($category).',
          intentId: MilkyIntentId.addExpenseOrIncome,
          category: MilkyCategory.productivity,
          chips: const ['Show my expenses'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.editMonthlyBudget:
        final amount = double.tryParse(ctx.slots['amount'] ?? '0') ?? 0;
        await workspace.editMonthlyBudget(amount);
        return _result(
          text: 'Updated your monthly budget to ₹${amount.toStringAsFixed(0)}.',
          intentId: MilkyIntentId.editMonthlyBudget,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.deleteExpense:
        workspace.deleteExpense(ctx.slots['id'] ?? '');
        return _result(
          text: 'Deleted transaction "${ctx.slots['title']}".',
          intentId: MilkyIntentId.deleteExpense,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.deleteJournalEntry:
        await workspace.deleteJournalEntry(ctx.slots['id'] ?? '');
        return _result(
          text: 'Deleted journal entry "${ctx.slots['title']}".',
          intentId: MilkyIntentId.deleteJournalEntry,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.createCareerNode:
        final title = ctx.slots['title'] ?? '';
        final section = ctx.slots['section'] ?? 'GOAL';
        final deadline = ctx.slots['dueDate'];
        workspace.addCareerNode(
          CareerRoadmapNode(
            id: 'node_${now.microsecondsSinceEpoch}',
            section: section,
            title: title,
            description: deadline != null ? 'Target: $deadline' : '',
          ),
        );
        return _result(
          text: 'Created your $section "$title"${deadline != null ? " (target: $deadline)" : ""}.',
          intentId: MilkyIntentId.createCareerNode,
          category: MilkyCategory.productivity,
          chips: const ['Show my goals'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.deleteCareerNode:
        await workspace.deleteCareerNode(ctx.slots['id'] ?? '');
        return _result(
          text: 'Removed "${ctx.slots['title']}" from your goals/roadmap.',
          intentId: MilkyIntentId.deleteCareerNode,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.clearNotifications:
        workspace.clearAllNotifications();
        return _result(
          text: 'All notifications have been cleared.',
          intentId: MilkyIntentId.clearNotifications,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.logoutRequest:
        await workspace.logout();
        return _result(
          text: 'You have been logged out safely.',
          intentId: MilkyIntentId.logoutRequest,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.autoPlanDay:
      case MilkyIntentId.dynamicReschedule:
        final plan = _pendingPlan;
        _pendingPlan = null;
        if (plan == null || plan.writableBlocks.isEmpty) {
          return _result(
            text: 'No focus blocks needed to be added to your timetable.',
            intentId: ctx.pendingIntent,
            category: MilkyCategory.productivity,
            fromVoice: fromVoice,
            now: now,
          );
        }
        for (final b in plan.writableBlocks) {
          workspace.addCalendarEvent(
            b.title,
            'Scheduled by Milky Automatic Planning',
            plan.date,
            TimeOfDay(hour: b.start.hour, minute: b.start.minute),
            TimeOfDay(hour: b.end.hour, minute: b.end.minute),
            'Focus Session',
            'Focus Session',
          );
        }
        return _result(
          text: 'Saved ${plan.writableBlocks.length} focus block(s) to your WrindhaOS timetable!',
          intentId: ctx.pendingIntent,
          category: MilkyCategory.productivity,
          chips: const ['Show my timetable', 'Open Focus Centre'],
          fromVoice: fromVoice,
          now: now,
        );
      case MilkyIntentId.goalToAction:
        final title = ctx.slots['title'] ?? 'Goal';
        final deadline = ctx.slots['dueDate'] ?? 'Next Month';
        workspace.addCareerNode(
          CareerRoadmapNode(id: 'g_${now.microsecondsSinceEpoch}', section: 'GOAL', title: title, description: 'Target: $deadline'),
        );
        workspace.addCareerNode(
          CareerRoadmapNode(id: 'm_${now.microsecondsSinceEpoch}', section: 'LEARNING', title: 'Milestone 1: Foundations for $title'),
        );
        workspace.addTask('Study & plan: $title', 'Studies', 'Tomorrow', priority: 1);
        return _result(
          text: 'Created goal "$title", added Milestone 1, and scheduled your first action task for Tomorrow!',
          intentId: MilkyIntentId.goalToAction,
          category: MilkyCategory.productivity,
          chips: const ['Show my goals', "Show today's tasks"],
          fromVoice: fromVoice,
          now: now,
        );
      default:
        return _result(
          text: 'Confirmed.',
          intentId: ctx.pendingIntent,
          category: MilkyCategory.productivity,
          fromVoice: fromVoice,
          now: now,
        );
    }
  }

  Future<MilkyEngineResult> _handleSlotResponse(
    MilkyContext ctx,
    String sanitized,
    String normalized, {
    required bool fromVoice,
    required DateTime now,
  }) async {
    final slots = Map<String, String>.from(ctx.slots);
    final slot = ctx.awaitingSlot!;

    if (ctx.pendingIntent == MilkyIntentId.startTutorialMode) {
      if (slot == 'role') {
        if (!normalized.contains('skip')) {
          preferences.userRole = sanitized;
        }
        preferences.hasCompletedOnboarding = true;
        final rec = TutorialModeManager.recommendForRole(sanitized);
        return _result(
          text: '$rec\n\nWhich module would you like to explore first?',
          intentId: MilkyIntentId.startTutorialMode,
          category: MilkyCategory.general,
          chips: const ['Teach me To-Do', 'Teach me Habits', 'Teach me Focus Centre', 'Tutorial progress'],
          fromVoice: fromVoice,
          now: now,
        );
      }
    }

    if (ctx.pendingIntent == MilkyIntentId.goalToAction) {
      if (slot == 'title') {
        slots['title'] = MilkyNlu.capitalize(sanitized);
        return _result(
          text: 'What target deadline would you like for "${slots['title']}"?',
          intentId: MilkyIntentId.goalToAction,
          category: MilkyCategory.productivity,
          nextContext: ctx.copyWith(slots: slots, awaitingSlot: 'dueDate', updatedAt: now),
          chips: const ['Next Week', 'Cancel'],
          fromVoice: fromVoice,
          now: now,
        );
      } else if (slot == 'dueDate') {
        slots['dueDate'] = MilkyNlu.extractDate(sanitized, now: now)?.label ?? MilkyNlu.capitalize(sanitized);
        return _result(
          text: 'I can create goal "${slots['title']}" (${slots['dueDate']}), add Milestone 1, and create your first action task for Tomorrow. Confirm?',
          intentId: MilkyIntentId.goalToAction,
          category: MilkyCategory.productivity,
          nextContext: ctx.copyWith(slots: slots, clearAwaitingSlot: true, awaitingConfirmation: true, updatedAt: now),
          chips: const ['Yes', 'No'],
          fromVoice: fromVoice,
          now: now,
        );
      }
    }

    if (ctx.pendingIntent == MilkyIntentId.createTask) {
      if (slot == 'title') {
        final title = MilkyNlu.extractTitle(sanitized) ?? MilkyNlu.capitalize(sanitized);
        slots['title'] = title;
        if (!slots.containsKey('dueDate')) {
          return _result(
            text: 'When would you like to complete "$title"?',
            intentId: MilkyIntentId.createTask,
            category: MilkyCategory.productivity,
            nextContext: ctx.copyWith(slots: slots, awaitingSlot: 'dueDate', updatedAt: now),
            chips: const ['Today', 'Tomorrow', 'This Week', 'Cancel'],
            fromVoice: fromVoice,
            now: now,
          );
        }
      } else if (slot == 'dueDate') {
        final parsed = MilkyNlu.extractDate(sanitized, now: now);
        slots['dueDate'] = parsed?.label ?? MilkyNlu.capitalize(sanitized);
        if (parsed != null) slots['dueIso'] = parsed.date.toIso8601String();
      }
      return _result(
        text: 'Your task "${slots['title']}" (${slots['dueDate']}) is ready. Would you like me to create it?',
        intentId: MilkyIntentId.createTask,
        category: MilkyCategory.productivity,
        nextContext: ctx.copyWith(slots: slots, clearAwaitingSlot: true, awaitingConfirmation: true, updatedAt: now),
        chips: const ['Yes', 'No'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    if (ctx.pendingIntent == MilkyIntentId.createCareerNode) {
      if (slot == 'title') {
        final title = MilkyNlu.extractTitle(sanitized) ?? MilkyNlu.capitalize(sanitized);
        slots['title'] = title;
        return _result(
          text: 'What deadline would you like for "$title"?',
          intentId: MilkyIntentId.createCareerNode,
          category: MilkyCategory.productivity,
          nextContext: ctx.copyWith(slots: slots, awaitingSlot: 'dueDate', updatedAt: now),
          chips: const ['Next Week', 'Cancel'],
          fromVoice: fromVoice,
          now: now,
        );
      } else if (slot == 'dueDate') {
        final parsed = MilkyNlu.extractDate(sanitized, now: now);
        slots['dueDate'] = parsed?.label ?? MilkyNlu.capitalize(sanitized);
        return _result(
          text: 'Ready to create goal "${slots['title']}" with target ${slots['dueDate']}. Confirm?',
          intentId: MilkyIntentId.createCareerNode,
          category: MilkyCategory.productivity,
          nextContext: ctx.copyWith(slots: slots, clearAwaitingSlot: true, awaitingConfirmation: true, updatedAt: now),
          chips: const ['Yes', 'No'],
          fromVoice: fromVoice,
          now: now,
        );
      }
    }

    if (ctx.pendingIntent == MilkyIntentId.addExpenseOrIncome) {
      if (slot == 'amount') {
        final amt = MilkyNlu.extractAmount(sanitized);
        if (amt == null || amt <= 0) {
          return _result(
            text: 'Please enter a valid amount greater than 0 (for example, 250).',
            intentId: MilkyIntentId.addExpenseOrIncome,
            category: MilkyCategory.productivity,
            nextContext: ctx.copyWith(updatedAt: now),
            fromVoice: fromVoice,
            now: now,
          );
        }
        slots['amount'] = amt.toString();
        if (!slots.containsKey('title')) {
          return _result(
            text: 'What was this for (e.g. Food, Travel, Books)?',
            intentId: MilkyIntentId.addExpenseOrIncome,
            category: MilkyCategory.productivity,
            nextContext: ctx.copyWith(slots: slots, awaitingSlot: 'title', updatedAt: now),
            fromVoice: fromVoice,
            now: now,
          );
        }
      } else if (slot == 'title') {
        slots['title'] = MilkyNlu.capitalize(sanitized);
        slots['category'] = MilkyNlu.extractExpenseCategory(normalized);
      }
      final amt = double.parse(slots['amount']!).toStringAsFixed(0);
      return _result(
        text: 'Record ${slots['isIncome'] == 'true' ? 'income' : 'expense'} of ₹$amt for ${slots['title']}?',
        intentId: MilkyIntentId.addExpenseOrIncome,
        category: MilkyCategory.productivity,
        nextContext: ctx.copyWith(slots: slots, clearAwaitingSlot: true, awaitingConfirmation: true, updatedAt: now),
        chips: const ['Yes', 'No'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    if (ctx.pendingIntent == MilkyIntentId.createJournalEntry && slot == 'content') {
      final entry = JournalEntry(
        id: 'j_${now.microsecondsSinceEpoch}',
        title: slots['title'] ?? 'Journal Entry',
        content: sanitized,
        date: now,
        mood: MilkyNlu.extractJournalMood(normalized),
      );
      workspace.addJournalEntry(entry);
      return _result(
        text: 'Saved your journal entry "${entry.title}" (${entry.mood}).',
        spokenText: 'Saved your journal entry.',
        intentId: MilkyIntentId.createJournalEntry,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }

    if (ctx.pendingIntent == MilkyIntentId.deleteTask && slot == 'title') {
      return _startDeleteTask('delete task $sanitized', fromVoice: fromVoice, now: now);
    }
    if (ctx.pendingIntent == MilkyIntentId.updateTask && slot == 'title') {
      return _completeTaskByQuery(sanitized, fromVoice: fromVoice, now: now);
    }
    if (ctx.pendingIntent == MilkyIntentId.updateHabit && slot == 'habitTitle') {
      return _toggleHabitByQuery(sanitized, fromVoice: fromVoice, now: now);
    }

    return _result(
      text: "Let's start fresh. What would you like to do?",
      intentId: MilkyIntentId.generalHelp,
      category: MilkyCategory.general,
      fromVoice: fromVoice,
      now: now,
    );
  }

  // ---------------------------------------------------------------------------
  // Module Handlers
  // ---------------------------------------------------------------------------
  MilkyEngineResult _handleDashboardSummary({required bool fromVoice, required DateTime now}) {
    final totalTasks = workspace.tasks.length;
    final doneTasks = workspace.tasks.where((t) => t.isCompleted).length;
    final pendingTasks = totalTasks - doneTasks;
    final activeHabits = workspace.habits.where((h) => h.status == 'active').toList();
    final doneHabits = activeHabits.where((h) => h.isCompleted).length;
    final todayEvents = workspace.calendarEvents
        .where((e) => e.startTime.year == now.year && e.startTime.month == now.month && e.startTime.day == now.day)
        .toList();

    final summary = StringBuffer()
      ..writeln("Here is your WrindhaOS dashboard summary:")
      ..writeln("• Tasks: You've completed $doneTasks task(s) with $pendingTasks still pending.")
      ..writeln("• Habits: $doneHabits of ${activeHabits.length} active habit(s) completed.")
      ..writeln("• Schedule: ${todayEvents.length} event(s) on today's timetable.")
      ..write("• Focus Score: ${workspace.focusScore} | Active Streak: ${workspace.activeStreak} day(s).");

    return _result(
      text: summary.toString(),
      intentId: MilkyIntentId.dashboardSummary,
      category: MilkyCategory.productivity,
      chips: const ["Show today's tasks", 'Show my habits', 'Plan my day'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startCreateTask(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final title = MilkyNlu.extractTitle(sanitized);
    final parsedDate = MilkyNlu.extractDate(sanitized, now: now);
    final dueTime = MilkyNlu.extractTime(sanitized);
    final priority = MilkyNlu.extractPriority(normalized) ?? 1;

    final slots = <String, String>{'priority': priority.toString()};
    if (title != null && title.isNotEmpty) slots['title'] = title;
    if (parsedDate != null) {
      slots['dueDate'] = parsedDate.label;
      slots['dueIso'] = parsedDate.date.toIso8601String();
    }
    if (dueTime != null) slots['dueTime'] = dueTime;

    if (!slots.containsKey('title')) {
      return _result(
        text: 'What task would you like to create?',
        intentId: MilkyIntentId.createTask,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(pendingIntent: MilkyIntentId.createTask, slots: slots, awaitingSlot: 'title', updatedAt: now),
        chips: const ['Cancel'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    if (!slots.containsKey('dueDate')) {
      return _result(
        text: 'When would you like to complete "${slots['title']}"?',
        intentId: MilkyIntentId.createTask,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(pendingIntent: MilkyIntentId.createTask, slots: slots, awaitingSlot: 'dueDate', updatedAt: now),
        chips: const ['Today', 'Tomorrow', 'This Week', 'Cancel'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _result(
      text: 'Your task "${slots['title']}" (${slots['dueDate']}${dueTime != null ? " at $dueTime" : ""}) is ready. Would you like me to create it?',
      intentId: MilkyIntentId.createTask,
      category: MilkyCategory.productivity,
      nextContext: MilkyContext(pendingIntent: MilkyIntentId.createTask, slots: slots, awaitingConfirmation: true, updatedAt: now),
      chips: const ['Yes', 'No'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowTasks(String normalized, {required bool fromVoice, required DateTime now}) {
    final all = workspace.tasks;
    final today = DateTime(now.year, now.month, now.day);
    List<Task> filtered = all;
    String label = 'all';

    if (normalized.contains('overdue')) {
      filtered = all.where((t) => !t.isCompleted && t.dueDate.isBefore(today)).toList();
      label = 'overdue';
    } else if (RegExp(r'\b(high[- ]priority|urgent)\b').hasMatch(normalized)) {
      filtered = all.where((t) => !t.isCompleted && t.priority == 1).toList();
      label = 'high-priority';
    } else if (normalized.contains('today')) {
      filtered = all
          .where((t) =>
              t.dueDateLabel.toLowerCase() == 'today' ||
              (t.dueDate.year == now.year && t.dueDate.month == now.month && t.dueDate.day == now.day))
          .toList();
      label = "today's";
    }

    if (filtered.isEmpty) {
      return _result(
        text: 'You have no $label tasks right now.',
        intentId: MilkyIntentId.showTasks,
        category: MilkyCategory.productivity,
        chips: const ['Create a task', 'Open To-Do'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    final pending = filtered.where((t) => !t.isCompleted).toList();
    final completed = filtered.length - pending.length;
    final lines = pending.take(5).map((t) => '• ${t.title} (${t.dueDateLabel})').join('\n');
    final text = pending.isEmpty
        ? 'All ${filtered.length} $label task(s) are completed!'
        : 'You have ${pending.length} pending $label task(s)${completed > 0 ? " and $completed completed" : ""}:\n$lines';

    return _result(
      text: text,
      intentId: MilkyIntentId.showTasks,
      category: MilkyCategory.productivity,
      nextContext: _followUpContext(MilkyIntentId.showTasks, 'todo', pending.map((t) => t.id).toList(), now),
      chips: const ['Which ones are urgent?', 'Create a task'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleUpdateTask(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final extracted = MilkyNlu.extractTitle(sanitized);
    if (extracted == null || extracted.isEmpty) {
      return _result(
        text: 'Which task would you like to update?',
        intentId: MilkyIntentId.updateTask,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(pendingIntent: MilkyIntentId.updateTask, awaitingSlot: 'title', updatedAt: now),
        chips: workspace.tasks.where((t) => !t.isCompleted).take(3).map((t) => t.title).toList(),
        fromVoice: fromVoice,
        now: now,
      );
    }

    final match = _findTask(extracted);
    if (match == null) {
      return _result(
        text: 'I could not find a task matching "$extracted".',
        intentId: MilkyIntentId.updateTask,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }

    final newDate = MilkyNlu.extractDate(sanitized, now: now);
    final newPriority = MilkyNlu.extractPriority(normalized);
    if (newDate != null || newPriority != null) {
      workspace.editTask(
        match.id,
        match.title,
        newPriority ?? match.priority,
        match.category,
        dueDate: newDate?.date ?? match.dueDate,
        dueDateLabel: newDate?.label ?? match.dueDateLabel,
      );
      return _result(
        text: 'Updated "${match.title}"${newDate != null ? " deadline to ${newDate.label}" : ""}${newPriority != null ? " priority" : ""}.',
        intentId: MilkyIntentId.updateTask,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }

    return _completeTaskByQuery(extracted, reopen: normalized.contains('reopen'), fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _completeTaskByQuery(String query, {bool reopen = false, required bool fromVoice, required DateTime now}) {
    final match = _findTask(query);
    if (match == null) {
      return _result(
        text: 'I could not find a task matching "$query".',
        intentId: MilkyIntentId.updateTask,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    if (!reopen && match.isCompleted) {
      return _result(
        text: '"${match.title}" is already marked completed.',
        intentId: MilkyIntentId.updateTask,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    workspace.toggleTaskCompletion(match.id);
    return _result(
      text: reopen ? 'Reopened "${match.title}".' : 'Marked "${match.title}" as completed!',
      intentId: MilkyIntentId.updateTask,
      category: MilkyCategory.productivity,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startDeleteTask(String sanitized, {required bool fromVoice, required DateTime now}) {
    final extracted = MilkyNlu.extractTitle(sanitized);
    if (extracted == null || extracted.isEmpty) {
      return _result(
        text: 'Which task would you like to delete?',
        intentId: MilkyIntentId.deleteTask,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(pendingIntent: MilkyIntentId.deleteTask, awaitingSlot: 'title', updatedAt: now),
        chips: const ['Cancel'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final match = _findTask(extracted);
    if (match == null) {
      return _result(
        text: 'I could not find a task matching "$extracted".',
        intentId: MilkyIntentId.deleteTask,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _startConfirm(
      intentId: MilkyIntentId.deleteTask,
      prompt: 'Are you sure you want to delete "${match.title}"? This cannot be undone.',
      slots: {'id': match.id, 'title': match.title},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowMatrixTasks(String normalized, {required bool fromVoice, required DateTime now}) {
    final list = normalized.contains('organize') ? workspace.organizeTasks : workspace.priorityMatrixTasks;
    if (list.isEmpty) {
      return _result(
        text: 'You have no tasks in that matrix right now.',
        intentId: MilkyIntentId.showMatrixTasks,
        category: MilkyCategory.productivity,
        chips: const ['Open Priority Matrix'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final lines = list.take(5).map((t) => '• ${t.title} (P${t.priority})').join('\n');
    return _result(
      text: 'Here are your matrix tasks:\n$lines',
      intentId: MilkyIntentId.showMatrixTasks,
      category: MilkyCategory.productivity,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleCreateMatrixTask(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final title = MilkyNlu.extractTitle(sanitized) ?? 'Important Task';
    final priority = MilkyNlu.extractPriority(normalized) ?? 1;
    workspace.addPriorityMatrixTask(title, 'WORK', priority: priority);
    return _result(
      text: 'Added "$title" (Priority $priority) to your Priority Matrix.',
      intentId: MilkyIntentId.createMatrixTask,
      category: MilkyCategory.productivity,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowHabits(String normalized, {required bool fromVoice, required DateTime now}) {
    final active = workspace.habits.where((h) => h.status == 'active').toList();
    if (active.isEmpty) {
      return _result(
        text: "You don't have any active habits tracked yet.",
        intentId: MilkyIntentId.showHabits,
        category: MilkyCategory.productivity,
        chips: const ['Open Habits'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final onlyPending = normalized.contains('pending');
    final list = onlyPending ? active.where((h) => !h.isCompleted).toList() : active;
    final doneCount = active.where((h) => h.isCompleted).length;
    final lines = list.take(5).map((h) => '• ${h.title} (${h.isCompleted ? "Done" : "Pending"}, ${h.streakDay}-day streak)').join('\n');
    return _result(
      text: list.isEmpty
          ? 'All ${active.length} active habits are completed today!'
          : 'You have completed $doneCount of ${active.length} active habit(s):\n$lines',
      intentId: MilkyIntentId.showHabits,
      category: MilkyCategory.productivity,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startCreateHabit(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final limit = workspace.getHabitLimit();
    if (limit != -1 && workspace.habits.length >= limit) {
      return _result(
        text: 'You have reached the Free Plan limit of $limit habits. Upgrade to WrindhaOS Pro for unlimited habits.',
        intentId: MilkyIntentId.createHabit,
        category: MilkyCategory.productivity,
        chips: const ['Open Plans'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final title = MilkyNlu.extractTitle(sanitized);
    if (title == null || title.isEmpty) {
      return _result(
        text: 'What habit would you like to create?',
        intentId: MilkyIntentId.createHabit,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    final freq = normalized.contains('weekly') ? 'WEEKLY' : 'DAILY';
    return _startConfirm(
      intentId: MilkyIntentId.createHabit,
      prompt: 'Create $freq habit "$title"?',
      slots: {'title': title, 'frequency': freq},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleUpdateHabit(String sanitized, {required bool fromVoice, required DateTime now}) {
    final extracted = MilkyNlu.extractTitle(sanitized);
    if (extracted == null || extracted.isEmpty) {
      return _result(
        text: 'Which habit would you like to mark completed?',
        intentId: MilkyIntentId.updateHabit,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(pendingIntent: MilkyIntentId.updateHabit, awaitingSlot: 'habitTitle', updatedAt: now),
        chips: workspace.habits.where((h) => h.status == 'active').take(3).map((h) => h.title).toList(),
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _toggleHabitByQuery(extracted, fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _toggleHabitByQuery(String query, {required bool fromVoice, required DateTime now}) {
    final q = query.toLowerCase().trim();
    final match = workspace.habits.where((h) => h.title.toLowerCase().contains(q)).firstOrNull;
    if (match == null) {
      return _result(
        text: 'I could not find a habit matching "$query".',
        intentId: MilkyIntentId.updateHabit,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    final wasDone = match.isCompleted;
    workspace.toggleHabit(match.id);
    return _result(
      text: wasDone ? 'Updated "${match.title}" back to pending.' : 'Marked your "${match.title}" habit as completed!',
      intentId: MilkyIntentId.updateHabit,
      category: MilkyCategory.productivity,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handlePauseResumeHabit(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final q = (MilkyNlu.extractTitle(sanitized) ?? '').toLowerCase();
    final match = workspace.habits.where((h) => q.isNotEmpty && h.title.toLowerCase().contains(q)).firstOrNull;
    if (match == null) {
      return _result(
        text: 'Which habit would you like to pause or resume?',
        intentId: MilkyIntentId.pauseResumeHabit,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    if (normalized.contains('pause')) {
      workspace.pauseHabit(match.id);
      return _result(text: 'Paused "${match.title}".', intentId: MilkyIntentId.pauseResumeHabit, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
    }
    workspace.resumeHabit(match.id);
    return _result(text: 'Resumed "${match.title}".', intentId: MilkyIntentId.pauseResumeHabit, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _startDeleteHabit(String sanitized, {required bool fromVoice, required DateTime now}) {
    final q = (MilkyNlu.extractTitle(sanitized) ?? '').toLowerCase();
    final match = workspace.habits.where((h) => q.isNotEmpty && h.title.toLowerCase().contains(q)).firstOrNull;
    if (match == null) {
      return _result(text: 'I could not find that habit to delete.', intentId: MilkyIntentId.deleteHabit, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
    }
    return _startConfirm(
      intentId: MilkyIntentId.deleteHabit,
      prompt: 'Are you sure you want to delete habit "${match.title}"?',
      slots: {'id': match.id, 'title': match.title},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowStudies({required bool fromVoice, required DateTime now}) {
    final subjects = workspace.subjects;
    final pendingItems = workspace.studyItems.where((s) => !s.isCompleted).toList();
    if (subjects.isEmpty && pendingItems.isEmpty) {
      return _result(
        text: "You haven't added any study subjects or assignments yet.",
        intentId: MilkyIntentId.showStudies,
        category: MilkyCategory.productivity,
        chips: const ['Open Studies'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final subjLines = subjects.take(4).map((s) => '• ${s.name}: ${(s.progress * 100).round()}%').join('\n');
    return _result(
      text: 'Your study overview (${pendingItems.length} pending item(s)):\n$subjLines',
      intentId: MilkyIntentId.showStudies,
      category: MilkyCategory.productivity,
      chips: const ['Open Studies'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startCreateSubject(String sanitized, {required bool fromVoice, required DateTime now}) {
    final limit = workspace.getSubjectLimit();
    if (limit != -1 && workspace.subjects.length >= limit) {
      return _result(
        text: 'You have reached the Free Plan limit of $limit subjects. Upgrade to WrindhaOS Pro for unlimited subjects.',
        intentId: MilkyIntentId.createSubject,
        category: MilkyCategory.productivity,
        chips: const ['Open Plans'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final name = MilkyNlu.extractTitle(sanitized);
    if (name == null || name.isEmpty) {
      return _result(text: 'Which subject name would you like to add?', intentId: MilkyIntentId.createSubject, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
    }
    return _startConfirm(
      intentId: MilkyIntentId.createSubject,
      prompt: 'Add "$name" to your study subjects?',
      slots: {'title': name},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleCreateStudyItem(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final title = MilkyNlu.extractTitle(sanitized) ?? 'Study Assignment';
    final subj = workspace.subjects.firstOrNull;
    workspace.addStudyItem(
      StudyItem(
        id: 'si_${now.microsecondsSinceEpoch}',
        subjectId: subj?.id ?? '',
        subjectName: subj?.name ?? 'General',
        title: title,
        dueDate: MilkyNlu.extractDate(sanitized, now: now)?.date ?? now,
      ),
    );
    return _result(text: 'Added study item "$title".', intentId: MilkyIntentId.createStudyItem, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _handleShowTimetable(String normalized, {required bool fromVoice, required DateTime now}) {
    final parsed = MilkyNlu.extractDate(normalized, now: now);
    final targetDate = parsed?.date;
    final events = workspace.calendarEvents.where((e) {
      if (targetDate != null) {
        return e.startTime.year == targetDate.year && e.startTime.month == targetDate.month && e.startTime.day == targetDate.day;
      }
      return e.endTime.isAfter(now) || (e.startTime.year == now.year && e.startTime.month == now.month && e.startTime.day == now.day);
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (events.isEmpty) {
      return _result(
        text: 'You have no events scheduled${parsed != null ? " for ${parsed.label}" : ""}.',
        intentId: MilkyIntentId.showTimetable,
        category: MilkyCategory.productivity,
        nextContext: _followUpContext(MilkyIntentId.showTimetable, 'timetable', const [], now),
        chips: const ['Open Timetable', 'When am I free?'],
        fromVoice: fromVoice,
        now: now,
      );
    }

    final fmt = DateFormat('EEE, h:mm a');
    final lines = events.take(5).map((e) => '• ${e.title} (${fmt.format(e.startTime)})').join('\n');
    return _result(
      text: 'Schedule${parsed != null ? " for ${parsed.label}" : ""}:\n$lines',
      intentId: MilkyIntentId.showTimetable,
      category: MilkyCategory.productivity,
      nextContext: _followUpContext(MilkyIntentId.showTimetable, 'timetable', events.map((e) => e.id).toList(), now),
      chips: const ['When am I free?', 'Open Timetable'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleFindFreeTime(String normalized, {required bool fromVoice, required DateTime now}) {
    final target = MilkyNlu.extractDate(normalized, now: now)?.date ?? DateTime(now.year, now.month, now.day);
    final dayEvents = workspace.calendarEvents
        .where((e) => e.startTime.year == target.year && e.startTime.month == target.month && e.startTime.day == target.day)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (dayEvents.isEmpty) {
      return _result(
        text: 'Your schedule is completely open on that day—no calendar events or conflicts.',
        intentId: MilkyIntentId.findFreeTime,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    final fmt = DateFormat('h:mm a');
    final busy = dayEvents.map((e) => '${fmt.format(e.startTime)}–${fmt.format(e.endTime)} (${e.title})').join(', ');
    return _result(
      text: 'Your scheduled blocks are: $busy. Any time outside those blocks is free.',
      intentId: MilkyIntentId.findFreeTime,
      category: MilkyCategory.productivity,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startCreateScheduleEvent(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final title = MilkyNlu.extractTitle(sanitized) ?? 'Study Session';
    final parsed = MilkyNlu.extractDate(sanitized, now: now);
    final date = parsed?.date ?? now;
    return _startConfirm(
      intentId: MilkyIntentId.createScheduleEvent,
      prompt: 'Schedule "$title" for ${parsed?.label ?? "Today"}?',
      slots: {'title': title, 'dueIso': date.toIso8601String(), 'hour': '10', 'minute': '0'},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startDeleteScheduleEvent(String sanitized, {required bool fromVoice, required DateTime now}) {
    final q = (MilkyNlu.extractTitle(sanitized) ?? '').toLowerCase();
    final match = workspace.calendarEvents.where((e) => q.isNotEmpty && e.title.toLowerCase().contains(q)).firstOrNull;
    if (match == null) {
      return _result(text: 'I could not find that schedule event.', intentId: MilkyIntentId.deleteScheduleEvent, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
    }
    return _startConfirm(
      intentId: MilkyIntentId.deleteScheduleEvent,
      prompt: 'Remove "${match.title}" from your timetable?',
      slots: {'id': match.id, 'title': match.title},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleLogFocusSession(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final mins = MilkyNlu.extractMinutes(sanitized) ?? 25;
    if (normalized.contains('log') || normalized.contains('complete') || normalized.contains('record')) {
      workspace.recordFocusSession(mins);
      return _result(
        text: 'Recorded a $mins-minute focus session! Your Focus Score is now ${workspace.focusScore}.',
        intentId: MilkyIntentId.logFocusSession,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _result(
      text: 'Opening Focus Centre for a $mins-minute session. Stay focused!',
      intentId: MilkyIntentId.logFocusSession,
      category: MilkyCategory.productivity,
      navigationTarget: MilkyNavigationTarget.focusCentre,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowFinanceSummary(String normalized, {required bool fromVoice, required DateTime now}) {
    final type = normalized.contains('week') ? AnalyticsDateRangeType.thisWeek : AnalyticsDateRangeType.thisMonth;
    final period = DateRangePeriod.fromType(type);
    final data = workspace.calculateExpenses(period);
    return _result(
      text: 'Finance summary (${period.label}):\n'
          '• Spent: ₹${data.totalSpent.toStringAsFixed(0)} | Income: ₹${data.totalIncome.toStringAsFixed(0)}\n'
          '• Monthly Budget: ₹${data.monthlyBudget.toStringAsFixed(0)} | Remaining: ₹${data.remainingBudget.toStringAsFixed(0)}\n'
          '• Available Balance: ₹${workspace.availableBalance.toStringAsFixed(0)}',
      intentId: MilkyIntentId.showFinanceSummary,
      category: MilkyCategory.productivity,
      chips: const ['Open Finance', 'Add an expense'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startAddExpenseOrIncome(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final amount = MilkyNlu.extractAmount(sanitized);
    final isIncome = RegExp(r'\b(income|earned|received|salary)\b').hasMatch(normalized);
    final category = MilkyNlu.extractExpenseCategory(normalized);
    final slots = <String, String>{
      'isIncome': isIncome.toString(),
      'category': category,
      'title': category,
    };
    if (amount != null && amount > 0) {
      slots['amount'] = amount.toString();
      return _startConfirm(
        intentId: MilkyIntentId.addExpenseOrIncome,
        prompt: 'Record ${isIncome ? "income" : "expense"} of ₹${amount.toStringAsFixed(0)} for $category?',
        slots: slots,
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _result(
      text: 'What amount would you like to record?',
      intentId: MilkyIntentId.addExpenseOrIncome,
      category: MilkyCategory.productivity,
      nextContext: MilkyContext(pendingIntent: MilkyIntentId.addExpenseOrIncome, slots: slots, awaitingSlot: 'amount', updatedAt: now),
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startEditMonthlyBudget(String sanitized, {required bool fromVoice, required DateTime now}) {
    final amount = MilkyNlu.extractAmount(sanitized);
    if (amount == null || amount <= 0) {
      return _result(
        text: 'Please specify a valid monthly budget amount (for example, "Set monthly budget to 15000").',
        intentId: MilkyIntentId.editMonthlyBudget,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _startConfirm(
      intentId: MilkyIntentId.editMonthlyBudget,
      prompt: 'Update your monthly budget to ₹${amount.toStringAsFixed(0)}?',
      slots: {'amount': amount.toString()},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startDeleteExpense(String sanitized, {required bool fromVoice, required DateTime now}) {
    final q = (MilkyNlu.extractTitle(sanitized) ?? '').toLowerCase();
    final match = workspace.expenses.where((e) => q.isNotEmpty && e.title.toLowerCase().contains(q)).firstOrNull;
    if (match == null) {
      return _result(text: 'I could not find that financial transaction.', intentId: MilkyIntentId.deleteExpense, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
    }
    return _startConfirm(
      intentId: MilkyIntentId.deleteExpense,
      prompt: 'Delete transaction "${match.title}" (₹${match.amount.toStringAsFixed(0)})?',
      slots: {'id': match.id, 'title': match.title},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowAnalytics(String normalized, {required bool fromVoice, required DateTime now}) {
    final type = normalized.contains('month') ? AnalyticsDateRangeType.thisMonth : AnalyticsDateRangeType.thisWeek;
    final period = DateRangePeriod.fromType(type);
    final overview = workspace.calculateOverview(period);
    final habits = workspace.calculateHabits(period);
    final studies = workspace.calculateStudies(period);

    return _result(
      text: 'Analytics Report (${period.label}):\n'
          '• Overall Productivity Score: ${overview.overallProgressScore}/100\n'
          '• Habit Consistency: ${(habits.overallConsistency * 100).round()}% (Best streak: ${habits.bestStreak}d)\n'
          '• Study Completion: ${(studies.completionRate * 100).round()}% (${studies.completedStudyItems}/${studies.totalStudyItems} items)\n'
          '• Focus Score: ${workspace.focusScore}',
      intentId: MilkyIntentId.showAnalytics,
      category: MilkyCategory.productivity,
      chips: const ['Open Analytics', 'How is my day going?'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowJournal(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final entries = workspace.journalEntries;
    if (entries.isEmpty) {
      return _result(
        text: "You haven't written any journal entries yet.",
        intentId: MilkyIntentId.showJournalEntries,
        category: MilkyCategory.productivity,
        chips: const ['Open Notes'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final fmt = DateFormat('MMM d');
    final lines = entries.take(4).map((e) => '• ${e.title} (${e.mood}, ${fmt.format(e.date)})').join('\n');
    return _result(
      text: 'You have ${entries.length} journal entry(ies):\n$lines',
      spokenText: 'You have ${entries.length} journal entries. Their titles are shown on screen for privacy.',
      intentId: MilkyIntentId.showJournalEntries,
      category: MilkyCategory.productivity,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startCreateJournal(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final title = MilkyNlu.extractTitle(sanitized) ?? 'Daily Reflection';
    return _result(
      text: 'What would you like to write in your journal entry "$title"?',
      intentId: MilkyIntentId.createJournalEntry,
      category: MilkyCategory.productivity,
      nextContext: MilkyContext(
        pendingIntent: MilkyIntentId.createJournalEntry,
        slots: {'title': title},
        awaitingSlot: 'content',
        updatedAt: now,
      ),
      chips: const ['Cancel'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startDeleteJournal(String sanitized, {required bool fromVoice, required DateTime now}) {
    final q = (MilkyNlu.extractTitle(sanitized) ?? '').toLowerCase();
    final match = workspace.journalEntries.where((j) => q.isNotEmpty && j.title.toLowerCase().contains(q)).firstOrNull;
    if (match == null) {
      return _result(text: 'I could not find that journal entry.', intentId: MilkyIntentId.deleteJournalEntry, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
    }
    return _startConfirm(
      intentId: MilkyIntentId.deleteJournalEntry,
      prompt: 'Are you sure you want to delete journal entry "${match.title}"?',
      slots: {'id': match.id, 'title': match.title},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleShowGoalsAndRoadmap({required bool fromVoice, required DateTime now}) {
    final nodes = workspace.careerNodes;
    if (nodes.isEmpty) {
      return _result(
        text: "You haven't added any goals, milestones, or career roadmap nodes yet.",
        intentId: MilkyIntentId.showGoalsAndRoadmap,
        category: MilkyCategory.productivity,
        chips: const ['Create a goal', 'Open Career Roadmap'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    final lines = nodes.take(5).map((g) => '• [${g.section}] ${g.title} (${g.status})').join('\n');
    return _result(
      text: 'Here are your goals & career roadmap items:\n$lines',
      intentId: MilkyIntentId.showGoalsAndRoadmap,
      category: MilkyCategory.productivity,
      chips: const ['Create a goal', 'Open Career Roadmap'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startCreateCareerNode(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final title = MilkyNlu.extractTitle(sanitized);
    if (title == null || title.isEmpty) {
      return _result(
        text: 'What is your goal or milestone?',
        intentId: MilkyIntentId.createCareerNode,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(
          pendingIntent: MilkyIntentId.createCareerNode,
          slots: {'section': 'GOAL'},
          awaitingSlot: 'title',
          updatedAt: now,
        ),
        chips: const ['Cancel'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _startConfirm(
      intentId: MilkyIntentId.createCareerNode,
      prompt: 'Create goal "$title"?',
      slots: {'section': 'GOAL', 'title': title},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleToggleCareerNode(String sanitized, {required bool fromVoice, required DateTime now}) {
    final q = (MilkyNlu.extractTitle(sanitized) ?? '').toLowerCase();
    final match = workspace.careerNodes.where((n) => q.isNotEmpty && n.title.toLowerCase().contains(q)).firstOrNull;
    if (match == null) {
      return _result(text: 'I could not find that goal or roadmap node.', intentId: MilkyIntentId.toggleCareerNode, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
    }
    workspace.toggleCareerNode(match.id);
    return _result(text: 'Updated "${match.title}".', intentId: MilkyIntentId.toggleCareerNode, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _startDeleteCareerNode(String sanitized, {required bool fromVoice, required DateTime now}) {
    final q = (MilkyNlu.extractTitle(sanitized) ?? '').toLowerCase();
    final match = workspace.careerNodes.where((n) => q.isNotEmpty && n.title.toLowerCase().contains(q)).firstOrNull;
    if (match == null) {
      return _result(text: 'I could not find that goal or milestone to delete.', intentId: MilkyIntentId.deleteCareerNode, category: MilkyCategory.productivity, fromVoice: fromVoice, now: now);
    }
    return _startConfirm(
      intentId: MilkyIntentId.deleteCareerNode,
      prompt: 'Delete "${match.title}" from your goals/roadmap?',
      slots: {'id': match.id, 'title': match.title},
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleOpenScreen(String normalized, {required bool fromVoice, required DateTime now}) {
    final target = MilkyNlu.extractScreenTarget(normalized);
    if (target == null) {
      return _result(
        text: 'Which screen would you like me to open? For example: Focus Centre, To-Do, Habits, Timetable, Studies, Finance, Analytics, Notes, Goals, Career Roadmap, or Profile.',
        intentId: MilkyIntentId.openScreen,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    final entry = MilkyScreenRegistry.get(target);
    if (entry?.requiredFeature != null && !workspace.hasAccess(entry!.requiredFeature!)) {
      return _result(
        text: '${entry.requiredFeature!.displayName} requires WrindhaOS Pro. Would you like to open WrindhaOS Plans?',
        intentId: MilkyIntentId.openScreen,
        category: MilkyCategory.productivity,
        chips: const ['Open Plans'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _result(
      text: 'Opening ${entry?.label ?? target.name} for you.',
      intentId: MilkyIntentId.openScreen,
      category: MilkyCategory.productivity,
      navigationTarget: target,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleSmallTalk(String normalized, {required bool fromVoice, required DateTime now}) {
    String reply;
    if (RegExp(r'\b(what is your name|who are you)\b').hasMatch(normalized)) {
      reply = "I'm Milky, WrindhaOS's built-in digital productivity assistant.";
    } else if (RegExp(r'\b(who developed you|who created you|who made you)\b').hasMatch(normalized)) {
      reply = 'I was created by the WrindhaOS team to help you manage your entire productivity workspace.';
    } else if (RegExp(r'\b(what is your age|how old are you)\b').hasMatch(normalized)) {
      reply = "I don't have a human age — I'm a software assistant built into WrindhaOS!";
    } else if (RegExp(r'\bhow are you\b').hasMatch(normalized)) {
      reply = "I'm running smoothly and ready to help you stay organized. How can I help?";
    } else if (RegExp(r'\b(joke)\b').hasMatch(normalized)) {
      reply = "Why did the calendar break up with the to-do list? Because it felt like its days were numbered!";
    } else if (RegExp(r'\b(motivate|motivation|quote)\b').hasMatch(normalized)) {
      reply = 'Small consistent steps beat occasional giant leaps. Pick one priority task and give it 25 focused minutes!';
    } else if (RegExp(r'\b(tip|productivity tip)\b').hasMatch(normalized)) {
      reply = 'Time-block your single most important task first thing, and keep your daily habit list realistic.';
    } else if (RegExp(r'\b(thank you|thanks)\b').hasMatch(normalized)) {
      reply = "You're very welcome!";
    } else {
      reply = 'Goodbye! Come back anytime you want to organize your day.';
    }
    return _result(text: reply, intentId: MilkyIntentId.smallTalk, category: MilkyCategory.general, fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _handleGeneralKnowledge(String normalized, {required bool fromVoice, required DateTime now}) {
    String reply;
    if (normalized.contains('pomodoro')) {
      reply = 'The Pomodoro Technique breaks work into 25-minute focused intervals followed by 5-minute breaks. You can use it in WrindhaOS Focus Centre!';
    } else if (normalized.contains('eisenhower')) {
      reply = 'The Eisenhower Matrix organizes tasks into four quadrants by urgency and importance: Do First, Schedule, Delegate, and Eliminate.';
    } else if (normalized.contains('smart')) {
      reply = 'SMART stands for Specific, Measurable, Achievable, Relevant, and Time-bound.';
    } else if (normalized.contains('focus centre')) {
      reply = 'Focus Centre provides a 25-minute Pomodoro timer and Stopwatch that keep your screen awake while running and update your Focus Score.';
    } else if (normalized.contains('create a goal')) {
      reply = 'Just say "Create a goal" and I will walk you through setting the title and target deadline!';
    } else {
      reply = 'Habit stacking pairs a new habit with an existing daily routine to make consistency effortless.';
    }
    return _result(text: reply, intentId: MilkyIntentId.generalKnowledge, category: MilkyCategory.general, fromVoice: fromVoice, now: now);
  }

  MilkyEngineResult _handleGeneralHelp({required bool fromVoice, required DateTime now}) {
    return _result(
      text: 'I can help you operate all of WrindhaOS:\n'
          '• Dashboard & Planning: "How is my day going?", "Plan my day"\n'
          '• Tasks & Matrix: "Create a task", "Show high-priority tasks", "Reschedule overdue tasks"\n'
          '• Habits & Studies: "Show my habits", "Add Mathematics to my study plan"\n'
          '• Timetable & Focus: "Show tomorrow\'s timetable", "When am I free?", "Start a 25-minute focus session"\n'
          '• Finance & Analytics: "Add expense of 250 rupees for food", "Weekly productivity report"\n'
          '• Journal, Goals & Settings: "Create a journal entry", "Create a goal", "Switch to dark mode"',
      intentId: MilkyIntentId.generalHelp,
      category: MilkyCategory.general,
      chips: const ['How is my day going?', "Show today's tasks", 'Weekly productivity report'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
  Task? _findTask(String query) {
    final q = query.toLowerCase().trim();
    return workspace.tasks.where((t) => t.title.toLowerCase() == q).firstOrNull ??
        workspace.tasks.where((t) => t.title.toLowerCase().contains(q)).firstOrNull;
  }

  MilkyContext _followUpContext(MilkyIntentId intent, String module, List<String> ids, DateTime now) {
    return MilkyContext(
      pendingIntent: intent,
      lastModule: module,
      lastResultIds: ids,
      updatedAt: now,
    );
  }

  MilkyEngineResult _startConfirm({
    required MilkyIntentId intentId,
    required String prompt,
    Map<String, String> slots = const {},
    required bool fromVoice,
    required DateTime now,
  }) {
    return _result(
      text: prompt,
      intentId: intentId,
      category: MilkyCategory.productivity,
      nextContext: MilkyContext(
        pendingIntent: intentId,
        slots: slots,
        awaitingConfirmation: true,
        updatedAt: now,
      ),
      chips: const ['Yes', 'No'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleAutoPlanDay({required bool fromVoice, required DateTime now}) {
    final plan = AutomaticPlanningEngine.buildDailyPlan(
      date: now,
      tasks: workspace.tasks,
      habits: workspace.habits,
      events: workspace.calendarEvents,
      goals: workspace.careerNodes,
      prefs: preferences,
    );
    _pendingPlan = plan;
    return _result(
      text: AutomaticPlanningEngine.formatDailyPlan(plan),
      intentId: MilkyIntentId.autoPlanDay,
      category: MilkyCategory.productivity,
      proposedPlan: plan,
      nextContext: MilkyContext(
        pendingIntent: MilkyIntentId.autoPlanDay,
        awaitingConfirmation: plan.writableBlocks.isNotEmpty,
        updatedAt: now,
      ),
      chips: plan.writableBlocks.isNotEmpty ? const ['Yes', 'No'] : const ['Create a task', 'Open Focus Centre'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleDynamicReschedule(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    final hoursMatch = RegExp(r'(\d+)\s*hours?').firstMatch(normalized);
    final maxMinutes = hoursMatch != null ? (int.tryParse(hoursMatch.group(1)!) ?? 2) * 60 : null;
    final startFrom = now.add(const Duration(minutes: 10));
    final plan = AutomaticPlanningEngine.buildDailyPlan(
      date: now,
      tasks: workspace.tasks,
      habits: workspace.habits,
      events: workspace.calendarEvents,
      goals: workspace.careerNodes,
      prefs: preferences,
      startFrom: startFrom,
      maxAvailableMinutes: maxMinutes,
    );
    _pendingPlan = plan;
    return _result(
      text: 'Adjusted your remaining day while preserving fixed commitments:\n${AutomaticPlanningEngine.formatDailyPlan(plan)}',
      intentId: MilkyIntentId.dynamicReschedule,
      category: MilkyCategory.productivity,
      proposedPlan: plan,
      nextContext: MilkyContext(
        pendingIntent: MilkyIntentId.dynamicReschedule,
        awaitingConfirmation: plan.writableBlocks.isNotEmpty,
        updatedAt: now,
      ),
      chips: plan.writableBlocks.isNotEmpty ? const ['Yes', 'No'] : const ['Open Timetable'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleExplainTaskPriority({required bool fromVoice, required DateTime now}) {
    final scored = TaskPrioritizationEngine.prioritize(workspace.tasks, workspace.careerNodes, now: now);
    if (scored.isEmpty) {
      return _result(
        text: 'You have no pending tasks to prioritize right now.',
        intentId: MilkyIntentId.explainTaskPriority,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    final lines = scored.take(5).map((s) => '• ${s.task.title} (Score ${s.score}: ${s.reason})').join('\n');
    return _result(
      text: 'Deterministic Task Priority Ranking:\n$lines',
      intentId: MilkyIntentId.explainTaskPriority,
      category: MilkyCategory.productivity,
      chips: const ['Plan my day'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startGoalToAction(String sanitized, {required bool fromVoice, required DateTime now}) {
    final title = MilkyNlu.extractTitle(sanitized);
    if (title == null || title.isEmpty) {
      return _result(
        text: 'Tell me the goal you want to break down into milestones and daily actions.',
        intentId: MilkyIntentId.goalToAction,
        category: MilkyCategory.productivity,
        nextContext: MilkyContext(pendingIntent: MilkyIntentId.goalToAction, awaitingSlot: 'title', updatedAt: now),
        chips: const ['Cancel'],
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _result(
      text: 'What target deadline would you like for "$title"?',
      intentId: MilkyIntentId.goalToAction,
      category: MilkyCategory.productivity,
      nextContext: MilkyContext(pendingIntent: MilkyIntentId.goalToAction, slots: {'title': title}, awaitingSlot: 'dueDate', updatedAt: now),
      chips: const ['Next Week', 'Cancel'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleRecoverMissedTasks({required bool fromVoice, required DateTime now}) {
    final missed = MissedTaskRecoveryEngine.findMissedTasks(workspace.tasks, now: now);
    return _result(
      text: MissedTaskRecoveryEngine.formatRecoveryPrompt(missed),
      intentId: MilkyIntentId.recoverMissedTasks,
      category: MilkyCategory.productivity,
      chips: missed.isEmpty
          ? const ['Plan my day']
          : const ['Reschedule overdue tasks', "Show today's tasks"],
      fromVoice: fromVoice,
      now: now,
    );
  }

  Future<MilkyEngineResult> _handleScheduleReminder(String sanitized, {required bool fromVoice, required DateTime now}) async {
    final title = MilkyNlu.extractTitle(sanitized) ?? 'WrindhaOS Task Reminder';
    final scheduled = now.add(const Duration(hours: 1));
    final res = await reminderService.scheduleReminder(
      MilkyReminderRequest(
        id: scheduled.millisecondsSinceEpoch % 100000,
        type: 'task',
        title: title,
        body: 'Scheduled by Milky',
        scheduledAt: scheduled,
      ),
      preferences,
    );
    return _result(
      text: res.message,
      intentId: MilkyIntentId.scheduleReminder,
      category: MilkyCategory.productivity,
      isError: !res.scheduled,
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleConfigureReminders(String sanitized, String normalized, {required bool fromVoice, required DateTime now}) {
    if (normalized.contains('disable') || normalized.contains('turn off')) {
      preferences.remindersEnabled = false;
      return _result(
        text: 'Milky reminders are now disabled.',
        intentId: MilkyIntentId.configureReminderSettings,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    if (normalized.contains('enable') || normalized.contains('turn on')) {
      preferences.remindersEnabled = true;
      return _result(
        text: 'Milky reminders are now enabled (quiet hours ${preferences.quietHoursStart}:00–${preferences.quietHoursEnd}:00).',
        intentId: MilkyIntentId.configureReminderSettings,
        category: MilkyCategory.productivity,
        fromVoice: fromVoice,
        now: now,
      );
    }
    return _result(
      text: 'Reminder Settings: ${preferences.remindersEnabled ? "Enabled" : "Disabled"} | Quiet Hours: ${preferences.quietHoursStart}:00–${preferences.quietHoursEnd}:00 | Active types: ${preferences.enabledReminderTypes.join(", ")}.',
      intentId: MilkyIntentId.configureReminderSettings,
      category: MilkyCategory.productivity,
      chips: const ['Disable reminders', 'Enable reminders'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _startTutorialMode({required bool fromVoice, required DateTime now}) {
    return _result(
      text: '${TutorialModeManager.buildWelcomePrompt()}\n\nTo tailor WrindhaOS for you: are you a student, working professional, entrepreneur, or managing multiple responsibilities? (You can also say "Skip".)',
      intentId: MilkyIntentId.startTutorialMode,
      category: MilkyCategory.general,
      nextContext: MilkyContext(pendingIntent: MilkyIntentId.startTutorialMode, awaitingSlot: 'role', updatedAt: now),
      chips: const ['Student', 'Working Professional', 'Entrepreneur', 'Skip'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _handleTutorialModuleGuide(String sanitized, {required bool fromVoice, required DateTime now}) {
    final mod = TutorialModeManager.findModule(sanitized);
    if (mod == null) {
      return _result(
        text: TutorialModeManager.formatProgress(preferences),
        intentId: MilkyIntentId.tutorialProgress,
        category: MilkyCategory.general,
        fromVoice: fromVoice,
        now: now,
      );
    }
    preferences.tutorialProgress[mod.id] = 'completed';
    return _result(
      text: TutorialModeManager.formatModuleGuide(mod),
      intentId: MilkyIntentId.tutorialModuleGuide,
      category: MilkyCategory.general,
      navigationTarget: mod.navigationTarget,
      chips: const ['Tutorial progress', 'Teach me Habits', 'Plan my day'],
      fromVoice: fromVoice,
      now: now,
    );
  }

  MilkyEngineResult _result({
    required String text,
    String? spokenText,
    required MilkyIntentId intentId,
    required MilkyCategory category,
    MilkyContext? nextContext,
    List<String> chips = const [],
    MilkyNavigationTarget? navigationTarget,
    MilkyProposedPlan? proposedPlan,
    bool isError = false,
    required bool fromVoice,
    required DateTime now,
  }) {
    _msgSeq++;
    return MilkyEngineResult(
      reply: MilkyMessage(
        id: 'milky_${now.microsecondsSinceEpoch}_$_msgSeq',
        text: text,
        spokenText: spokenText,
        isUser: false,
        timestamp: now,
        intentId: intentId,
        category: category,
        suggestionChips: chips,
        navigationTarget: navigationTarget,
        proposedPlan: proposedPlan,
        isError: isError,
        fromVoice: fromVoice,
      ),
      nextContext: nextContext,
    );
  }
}

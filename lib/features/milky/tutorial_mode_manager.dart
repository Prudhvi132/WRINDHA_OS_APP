import 'milky_models.dart';
import 'milky_preferences.dart';

class MilkyModuleTutorial {
  final String id;
  final String title;
  final String whatItDoes;
  final String whyUseIt;
  final String howToUse;
  final String connectsWith;
  final MilkyNavigationTarget navigationTarget;

  const MilkyModuleTutorial({
    required this.id,
    required this.title,
    required this.whatItDoes,
    required this.whyUseIt,
    required this.howToUse,
    required this.connectsWith,
    required this.navigationTarget,
  });
}

/// Manages Tutorial Mode: onboarding, user discovery, module guides, and progress tracking.
class TutorialModeManager {
  static const List<MilkyModuleTutorial> modules = [
    MilkyModuleTutorial(
      id: 'dashboard',
      title: 'Dashboard',
      whatItDoes: 'Gives a single daily view of your tasks, habits, timetable, and focus score.',
      whyUseIt: 'Helps you see your priorities immediately without jumping across screens.',
      howToUse: 'Open Home from the bottom bar and tap any module card or quick action.',
      connectsWith: 'Pulls live data from To-Do, Habits, Timetable, and Focus Centre.',
      navigationTarget: MilkyNavigationTarget.todo,
    ),
    MilkyModuleTutorial(
      id: 'todo',
      title: 'To-Do & Tasks',
      whatItDoes: 'Captures daily tasks with categories, deadlines, and priority levels.',
      whyUseIt: 'Turns intentions into trackable action items so nothing slips through.',
      howToUse: 'Open To-Do, tap "+", enter a title, priority, and due date, then check it off when done.',
      connectsWith: 'Feeds Milky Automatic Planning, Priority Matrix, and Analytics.',
      navigationTarget: MilkyNavigationTarget.todo,
    ),
    MilkyModuleTutorial(
      id: 'habits',
      title: 'Habit Tracker',
      whatItDoes: 'Tracks recurring daily or weekly habits along with streaks and completion history.',
      whyUseIt: 'Builds consistency through small repeatable routines.',
      howToUse: 'Open Habits, create a habit with frequency, and tap daily to log completion.',
      connectsWith: 'Integrates with Analytics habit consistency and Daily Planning.',
      navigationTarget: MilkyNavigationTarget.habits,
    ),
    MilkyModuleTutorial(
      id: 'timetable',
      title: 'Timetable & Calendar',
      whatItDoes: 'Schedules fixed time blocks, classes, meetings, and focus sessions.',
      whyUseIt: 'Protects your focus time and reveals scheduling conflicts.',
      howToUse: 'Open Timetable, select a date, and add events or approve a Milky-generated daily plan.',
      connectsWith: 'Used by Automatic Planning to find free slots and detect conflicts.',
      navigationTarget: MilkyNavigationTarget.timetable,
    ),
    MilkyModuleTutorial(
      id: 'studies',
      title: 'Studies & Syllabus',
      whatItDoes: 'Organizes academic subjects, units, syllabus topics, assignments, and exams.',
      whyUseIt: 'Keeps exam prep and unit progress structured.',
      howToUse: 'Open Studies, add a subject, break it into units/topics, and check off completed topics.',
      connectsWith: 'Contributes to Study Analytics and goal-to-action study plans.',
      navigationTarget: MilkyNavigationTarget.studies,
    ),
    MilkyModuleTutorial(
      id: 'focus',
      title: 'Focus Centre',
      whatItDoes: 'Provides a 25-minute Pomodoro timer and Stopwatch while keeping your screen awake.',
      whyUseIt: 'Helps you stay deeply focused without distractions.',
      howToUse: 'Open Focus Centre, pick Pomodoro or Stopwatch, start the timer, and finish the session.',
      connectsWith: 'Updates your Focus Score and Activity Notifications.',
      navigationTarget: MilkyNavigationTarget.focusCentre,
    ),
    MilkyModuleTutorial(
      id: 'goals',
      title: 'Goals, Milestones & Career Roadmap',
      whatItDoes: 'Maps short/long-term goals, milestones, and career skill nodes.',
      whyUseIt: 'Connects big ambitions to concrete weekly steps.',
      howToUse: 'Open Personal Growth or Career Roadmap, add a goal, and break it into milestones.',
      connectsWith: 'Milky Goal-to-Action turns goals into scheduled tasks.',
      navigationTarget: MilkyNavigationTarget.goals,
    ),
    MilkyModuleTutorial(
      id: 'finance',
      title: 'Finance & Budget Tracker',
      whatItDoes: 'Tracks expenses, income, monthly budget, and available balance.',
      whyUseIt: 'Keeps student or personal spending transparent.',
      howToUse: 'Open Finance, set your monthly budget, and log expenses or income.',
      connectsWith: 'Feeds Expense Analytics.',
      navigationTarget: MilkyNavigationTarget.expenses,
    ),
    MilkyModuleTutorial(
      id: 'journal',
      title: 'Journal & Notes',
      whatItDoes: 'Captures daily reflections, mood tags, and private notes.',
      whyUseIt: 'Supports self-reflection and mental clarity.',
      howToUse: 'Open Notes & Journal, tap "+", write your entry, and select a mood.',
      connectsWith: 'Protected by user authentication and omitted from voice readouts for privacy.',
      navigationTarget: MilkyNavigationTarget.notes,
    ),
    MilkyModuleTutorial(
      id: 'analytics',
      title: 'Analytics & Insights',
      whatItDoes: 'Calculates real overview, habit, study, expense, and goal scores.',
      whyUseIt: 'Shows where you are consistent and where to adjust.',
      howToUse: 'Open Analytics and switch between Weekly or Monthly periods.',
      connectsWith: 'Used by Milky Progress Tracking.',
      navigationTarget: MilkyNavigationTarget.analytics,
    ),
    MilkyModuleTutorial(
      id: 'plans',
      title: 'Plans, Profile & Settings',
      whatItDoes: 'Manages your account, dark/light theme, notifications, and Free vs Pro access.',
      whyUseIt: 'Lets you customize WrindhaOS and review subscription benefits.',
      howToUse: 'Open Profile or WrindhaOS Plans from the bottom bar.',
      connectsWith: 'Controls feature access across Pro-gated modules.',
      navigationTarget: MilkyNavigationTarget.profile,
    ),
  ];

  static String buildWelcomePrompt() {
    return "Hello! I'm Milky, your personal productivity assistant. I'll help you organize your day, manage your responsibilities, build better habits, and get the most out of WrindhaOS.\n\n"
        "How would you like to start?";
  }

  static MilkyModuleTutorial? findModule(String query) {
    final q = query.toLowerCase().trim();
    for (final m in modules) {
      if (q.contains(m.id) || q.contains(m.title.toLowerCase())) {
        return m;
      }
    }
    if (q.contains('task')) return modules.firstWhere((m) => m.id == 'todo');
    if (q.contains('habit')) return modules.firstWhere((m) => m.id == 'habits');
    if (q.contains('schedule') || q.contains('calendar')) return modules.firstWhere((m) => m.id == 'timetable');
    if (q.contains('subject') || q.contains('study')) return modules.firstWhere((m) => m.id == 'studies');
    if (q.contains('pomodoro')) return modules.firstWhere((m) => m.id == 'focus');
    if (q.contains('expense') || q.contains('budget') || q.contains('money')) return modules.firstWhere((m) => m.id == 'finance');
    if (q.contains('note')) return modules.firstWhere((m) => m.id == 'journal');
    if (q.contains('roadmap') || q.contains('milestone')) return modules.firstWhere((m) => m.id == 'goals');
    return null;
  }

  static String formatModuleGuide(MilkyModuleTutorial m) {
    return '${m.title} Tutorial:\n'
        '• What it does: ${m.whatItDoes}\n'
        '• Why use it: ${m.whyUseIt}\n'
        '• How to use it: ${m.howToUse}\n'
        '• Connects with: ${m.connectsWith}';
  }

  static String formatProgress(MilkyUserPreferences prefs) {
    final completed = modules.where((m) => prefs.tutorialProgress[m.id] == 'completed').length;
    final skipped = modules.where((m) => prefs.tutorialProgress[m.id] == 'skipped').length;
    final pending = modules.length - completed - skipped;
    final nextModule = modules.where((m) {
      final st = prefs.tutorialProgress[m.id];
      return st != 'completed' && st != 'skipped';
    }).firstOrNull;

    final buffer = StringBuffer()
      ..writeln('Tutorial Progress: $completed/${modules.length} completed ($pending remaining):')
      ..writeln(modules.take(6).map((m) {
        final status = prefs.tutorialProgress[m.id] ?? 'not_started';
        return '• ${m.title}: $status';
      }).join('\n'));
    if (nextModule != null) {
      buffer.write('\nNext up: "${nextModule.title}". Say "Teach me ${nextModule.title}" to continue.');
    }
    return buffer.toString().trim();
  }

  static String recommendForRole(String role) {
    final r = role.toLowerCase();
    if (r.contains('student')) {
      return 'Great! For students, I recommend starting with Studies & Syllabus, To-Do deadlines, Timetable, and 25-minute Focus Centre sessions.';
    }
    if (r.contains('entrepreneur') || r.contains('business')) {
      return 'Awesome! For entrepreneurs, Priority Matrix, Goals & Milestones, Daily Automatic Planning, and Finance tracking will give you the most leverage.';
    }
    if (r.contains('professional') || r.contains('work')) {
      return 'Got it! For working professionals, Timetable blocking, To-Do prioritization, Focus Centre, and Habit streaks work best together.';
    }
    return 'Got it! Starting with To-Do, Habits, and Daily Automatic Planning will help you organize your day cleanly.';
  }
}

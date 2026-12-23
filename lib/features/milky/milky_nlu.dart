import 'milky_models.dart';

/// Parsed date result from natural-language expressions.
class MilkyParsedDate {
  final DateTime date;
  final String label;

  const MilkyParsedDate({required this.date, required this.label});
}

/// Natural Language Understanding & parameter extraction utilities for Milky.
class MilkyNlu {
  static const int maxInputLength = 500;

  static const Map<String, String> _typoFixes = {
    'habbit': 'habit',
    'habbits': 'habits',
    'taks': 'task',
    'takslist': 'tasks',
    'timtable': 'timetable',
    'schedual': 'schedule',
    'expence': 'expense',
    'expences': 'expenses',
    'anlytics': 'analytics',
    'analitics': 'analytics',
    'jornal': 'journal',
    'jounral': 'journal',
    'focuss': 'focus',
    'tommorow': 'tomorrow',
    'tomorow': 'tomorrow',
    'tmrw': 'tomorrow',
    'studys': 'studies',
    'subjets': 'subjects',
    'notifs': 'notifications',
  };

  /// Sanitize raw user input by stripping control characters and enforcing length limits.
  static String sanitizeInput(String raw) {
    final withoutControl = raw.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), ' ');
    final condensed = withoutControl.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (condensed.length > maxInputLength) {
      return condensed.substring(0, maxInputLength).trim();
    }
    return condensed;
  }

  /// Normalize text for deterministic rule matching, including basic typo fixes.
  static String normalize(String text) {
    var s = sanitizeInput(text).toLowerCase();
    s = s.replaceAll(RegExp(r'[!?,;.]'), ' ');
    s = s.replaceAll(
      RegExp(r'\b(hey milky|hi milky|milky|please|can you|could you|would you|kindly)\b'),
      ' ',
    );
    final tokens = s.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).map((t) => _typoFixes[t] ?? t);
    return tokens.join(' ').trim();
  }

  /// Extract task/habit/event/goal title from natural variations.
  static String? extractTitle(String rawText) {
    final cleaned = sanitizeInput(rawText);
    final patterns = [
      RegExp(r'(?:called|named|titled)\s+["\x27]?([^"\x27]+?)["\x27]?(?:\s+(?:today|tomorrow|tonight|at\s+\d|on\s+\w+))?$', caseSensitive: false),
      RegExp(r'remind me to\s+(.+?)(?:\s+(?:today|tomorrow|tonight|at\s+\d|on\s+\w+))?$', caseSensitive: false),
      RegExp(r'(?:create|add|make)\s+(?:a\s+|an\s+|new\s+|daily\s+)?(.+?)\s+(?:study\s+)?(?:task|habit|goal|milestone)$', caseSensitive: false),
      RegExp(r'(?:create|add|new|make|schedule)\s+(?:a\s+|an\s+)?(?:task|habit|event|schedule|goal|milestone|entry)\s+(?:to|for|about|called|named)?\s*(.+?)(?:\s+(?:today|tomorrow|tonight|at\s+\d|on\s+\w+))?$', caseSensitive: false),
      RegExp(r'(?:update|mark|complete|log|finish|check|pause|resume)\s+(?:the\s+|my\s+)?(.+?)\s+(?:habit|task)(?:\s+(?:as\s+)?(?:done|completed?))?$', caseSensitive: false),
      RegExp(r'(?:mark|complete|finish|delete|remove|reopen|pause|resume)\s+(?:the\s+|my\s+)?(?:task|habit|event|goal|expense|entry)\s+["\x27]?(.+?)["\x27]?(?:\s+(?:as\s+)?(?:done|completed?|pending))?$', caseSensitive: false),
      RegExp(r'(?:mark|complete|finish|delete|remove)\s+["\x27]?(.+?)["\x27]?\s+(?:as\s+)?(?:done|completed?)$', caseSensitive: false),
      RegExp(r'add\s+(.+?)\s+to\s+my\s+(?:study\s+plan|studies|tasks?|habits?|roadmap|goals?)$', caseSensitive: false),
    ];

    const stopWords = {'a', 'an', 'the', 'my', 'new', 'study', 'task', 'habit', 'goal', 'event', 'daily', 'schedule'};
    for (final p in patterns) {
      final m = p.firstMatch(cleaned);
      if (m != null && m.groupCount >= 1) {
        var candidate = (m.group(1) ?? '').trim();
        candidate = candidate.replaceAll(RegExp(r'^(a|an|the|my|to)\s+', caseSensitive: false), '').trim();
        candidate = candidate.replaceAll(RegExp(r'\s+(today|tomorrow|tonight)$', caseSensitive: false), '').trim();
        if (candidate.isNotEmpty && !stopWords.contains(candidate.toLowerCase())) {
          if (cleaned.toLowerCase().contains('study task') && !candidate.toLowerCase().contains('study')) {
            candidate = 'Study $candidate';
          }
          return capitalize(candidate);
        }
      }
    }
    return null;
  }

  /// Parse natural date expressions (today, tomorrow, weekdays, "March 30", etc.).
  static MilkyParsedDate? extractDate(String rawText, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final lower = normalize(rawText);

    if (RegExp(r'\btoday\b|\btonight\b|\bnow\b').hasMatch(lower)) {
      return MilkyParsedDate(date: today, label: 'Today');
    }
    if (RegExp(r'\btomorrow\b').hasMatch(lower)) {
      return MilkyParsedDate(date: today.add(const Duration(days: 1)), label: 'Tomorrow');
    }
    if (RegExp(r'\byesterday\b').hasMatch(lower)) {
      return MilkyParsedDate(date: today.subtract(const Duration(days: 1)), label: 'Yesterday');
    }
    if (RegExp(r'\bnext week\b').hasMatch(lower)) {
      return MilkyParsedDate(date: today.add(const Duration(days: 7)), label: 'Next Week');
    }
    if (RegExp(r'\bthis week\b').hasMatch(lower)) {
      return MilkyParsedDate(date: today, label: 'This Week');
    }

    const weekdays = {
      'monday': DateTime.monday,
      'tuesday': DateTime.tuesday,
      'wednesday': DateTime.wednesday,
      'thursday': DateTime.thursday,
      'friday': DateTime.friday,
      'saturday': DateTime.saturday,
      'sunday': DateTime.sunday,
    };
    for (final entry in weekdays.entries) {
      if (RegExp('\\b${entry.key}\\b').hasMatch(lower)) {
        var delta = (entry.value - today.weekday) % 7;
        if (delta == 0) delta = 7;
        return MilkyParsedDate(date: today.add(Duration(days: delta)), label: capitalize(entry.key));
      }
    }

    const months = {
      'january': 1, 'jan': 1,
      'february': 2, 'feb': 2,
      'march': 3, 'mar': 3,
      'april': 4, 'apr': 4,
      'may': 5,
      'june': 6, 'jun': 6,
      'july': 7, 'jul': 7,
      'august': 8, 'aug': 8,
      'september': 9, 'sep': 9, 'sept': 9,
      'october': 10, 'oct': 10,
      'november': 11, 'nov': 11,
      'december': 12, 'dec': 12,
    };
    final md = RegExp(r'\b([a-z]+)\s+(\d{1,2})\b').firstMatch(lower);
    if (md != null && months.containsKey(md.group(1))) {
      final month = months[md.group(1)!]!;
      final day = int.tryParse(md.group(2)!) ?? 1;
      var candidate = DateTime(clock.year, month, day.clamp(1, 28));
      if (candidate.isBefore(today)) {
        candidate = DateTime(clock.year + 1, month, day.clamp(1, 28));
      }
      return MilkyParsedDate(date: candidate, label: '${capitalize(md.group(1)!)} $day');
    }

    return null;
  }

  /// Extract clock time expression such as "6 PM" or "18:30".
  static String? extractTime(String rawText) {
    final m = RegExp(r'\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b', caseSensitive: false).firstMatch(rawText);
    if (m != null) {
      final h = m.group(1)!.padLeft(2, '0');
      final min = (m.group(2) ?? '00').padLeft(2, '0');
      final mer = m.group(3)!.toUpperCase();
      return '$h:$min $mer';
    }
    return null;
  }

  /// Extract numeric amount (for finance/budget commands).
  static double? extractAmount(String rawText) {
    final m = RegExp(r'(?:₹|rs\.?|inr|\$)?\s*(\d+(?:\.\d{1,2})?)\s*(?:rupees|rs|inr|dollars)?', caseSensitive: false)
        .firstMatch(rawText);
    if (m == null) return null;
    return double.tryParse(m.group(1) ?? '');
  }

  /// Extract duration in minutes (e.g. "25-minute focus", "1 hour").
  static int? extractMinutes(String rawText) {
    final hr = RegExp(r'(\d+)\s*(?:hour|hours|hr|hrs)\b', caseSensitive: false).firstMatch(rawText);
    if (hr != null) {
      final h = int.tryParse(hr.group(1) ?? '');
      if (h != null && h > 0) return h * 60;
    }
    final min = RegExp(r'(\d+)\s*(?:-?\s*minute|-?\s*minutes|min|mins)\b', caseSensitive: false).firstMatch(rawText);
    if (min != null) {
      return int.tryParse(min.group(1) ?? '');
    }
    return null;
  }

  static int? extractPriority(String normalized) {
    if (RegExp(r'\b(high|urgent|critical|p1)\b').hasMatch(normalized)) return 1;
    if (RegExp(r'\b(medium|normal|p2)\b').hasMatch(normalized)) return 2;
    if (RegExp(r'\b(low|minor|p3)\b').hasMatch(normalized)) return 3;
    return null;
  }

  static String extractExpenseCategory(String normalized) {
    if (RegExp(r'\b(food|lunch|dinner|breakfast|coffee|tea|snack|grocery|groceries)\b').hasMatch(normalized)) return 'Food';
    if (RegExp(r'\b(travel|bus|train|cab|uber|auto|fuel|petrol|metro|flight)\b').hasMatch(normalized)) return 'Travel';
    if (RegExp(r'\b(book|books|course|tuition|exam|stationery|study)\b').hasMatch(normalized)) return 'Study';
    if (RegExp(r'\b(rent|bill|electricity|wifi|internet|recharge|phone)\b').hasMatch(normalized)) return 'Bills';
    if (RegExp(r'\b(health|medicine|doctor|gym)\b').hasMatch(normalized)) return 'Health';
    if (RegExp(r'\b(shopping|clothes|shoes|amazon|flipkart)\b').hasMatch(normalized)) return 'Shopping';
    return 'General';
  }

  static String extractJournalMood(String normalized) {
    if (RegExp(r'\b(happy|great|excited|good|joy)\b').hasMatch(normalized)) return 'Happy';
    if (RegExp(r'\b(productive|focused|accomplished)\b').hasMatch(normalized)) return 'Productive';
    if (RegExp(r'\b(calm|peaceful|relaxed)\b').hasMatch(normalized)) return 'Calm';
    if (RegExp(r'\b(stressed|anxious|tired|overwhelmed)\b').hasMatch(normalized)) return 'Stressed';
    return 'Reflective';
  }

  /// Extract navigation target across all registered WrindhaOS screens.
  static MilkyNavigationTarget? extractScreenTarget(String normalized) {
    if (RegExp(r'\b(focus|pomodoro|stopwatch)\b').hasMatch(normalized)) return MilkyNavigationTarget.focusCentre;
    if (RegExp(r'\bpriority\s*matrix\b').hasMatch(normalized)) return MilkyNavigationTarget.priorityMatrix;
    if (RegExp(r'\borganize\s*matrix\b|\beisenhower\b').hasMatch(normalized)) return MilkyNavigationTarget.organizeMatrix;
    if (RegExp(r'\b(to\s*do|tasks?)\b').hasMatch(normalized)) return MilkyNavigationTarget.todo;
    if (RegExp(r'\bhabits?\b').hasMatch(normalized)) return MilkyNavigationTarget.habits;
    if (RegExp(r'\b(timetable|schedule|calendar)\b').hasMatch(normalized)) return MilkyNavigationTarget.timetable;
    if (RegExp(r'\b(career\s*roadmap|roadmap)\b').hasMatch(normalized)) return MilkyNavigationTarget.careerRoadmap;
    if (RegExp(r'\bmilestones?\b').hasMatch(normalized)) return MilkyNavigationTarget.milestones;
    if (RegExp(r'\b(goals?|personal\s*growth|growth)\b').hasMatch(normalized)) return MilkyNavigationTarget.goals;
    if (RegExp(r'\b(studies|subjects?|syllabus)\b').hasMatch(normalized)) return MilkyNavigationTarget.studies;
    if (RegExp(r'\banalytics\b').hasMatch(normalized)) return MilkyNavigationTarget.analytics;
    if (RegExp(r'\b(finance|expenses?|budget|spending|money)\b').hasMatch(normalized)) return MilkyNavigationTarget.expenses;
    if (RegExp(r'\b(notes?|journal)\b').hasMatch(normalized)) return MilkyNavigationTarget.notes;
    if (RegExp(r'\bpayment\s*history\b').hasMatch(normalized)) return MilkyNavigationTarget.paymentHistory;
    if (RegExp(r'\bpricing\b').hasMatch(normalized)) return MilkyNavigationTarget.pricing;
    if (RegExp(r'\b(plans?|pro|subscription)\b').hasMatch(normalized)) return MilkyNavigationTarget.plans;
    if (RegExp(r'\babout(\s*us)?\b').hasMatch(normalized)) return MilkyNavigationTarget.aboutUs;
    if (RegExp(r'\bterms\b').hasMatch(normalized)) return MilkyNavigationTarget.terms;
    if (RegExp(r'\b(profile|settings?|account)\b').hasMatch(normalized)) return MilkyNavigationTarget.profile;
    return null;
  }

  static bool isAffirmative(String normalized) {
    return RegExp(r'^(yes|yeah|yep|yup|confirm|proceed|ok|okay|sure|do it|create it|delete it|log it)$')
        .hasMatch(normalized);
  }

  static bool isNegative(String normalized) {
    return RegExp(r'^(no|nope|nah|cancel|stop|nevermind|never mind|abort|discard|don.?t)$')
        .hasMatch(normalized);
  }

  static int? extractOrdinalIndex(String normalized) {
    if (RegExp(r'\b(first|1st)\b').hasMatch(normalized)) return 0;
    if (RegExp(r'\b(second|2nd)\b').hasMatch(normalized)) return 1;
    if (RegExp(r'\b(third|3rd)\b').hasMatch(normalized)) return 2;
    return null;
  }

  static String capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}

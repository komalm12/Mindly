import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // CRITICAL: For Timestamp

// ----------------------------- Data Models -----------------------------
class MoodEntry {
  final DateTime time;
  final int value; // 0 - 4
  final String note;
  MoodEntry({required this.time, required this.value, this.note = ''});

  Map<String, dynamic> toJson() => {
    'time': time.toIso8601String(),
    'value': value,
    'note': note,
  };

  factory MoodEntry.fromJson(Map<String, dynamic> j) => MoodEntry(
    time: DateTime.parse(
      j['time'] ?? DateTime.now().toIso8601String(),
    ), // Safest parsing
    value: j['value'] ?? 2,
    note: j['note'] ?? '',
  );
}

class JournalEntry {
  final String id;
  final DateTime time;
  final String text;
  JournalEntry({required this.id, required this.time, required this.text});

  Map<String, dynamic> toJson() => {
    'id': id,
    'time': time.toIso8601String(),
    'text': text,
  };

  // FIX: Handle both String (local) and Timestamp (Firestore)
  factory JournalEntry.fromJson(Map<String, dynamic> j) {
    DateTime timeValue;
    final timeData = j['time'];

    if (timeData is Timestamp) {
      timeValue = timeData.toDate(); // Handle Firestore Timestamp
    } else if (timeData is String) {
      timeValue = DateTime.parse(timeData); // Handle local ISO String
    } else {
      timeValue = DateTime.now(); // Fallback
    }

    return JournalEntry(
      id: j['id'] ?? '',
      time: timeValue,
      text:
          j['text'] ??
          '', // CRITICAL FIX: Solves 'type Null is not a subtype of String'
    );
  }
}

class Habit {
  final String id;
  final String title;
  int streak;
  bool todayDone;
  DateTime? lastCompleted;

  Habit({
    required this.id,
    required this.title,
    this.streak = 0,
    this.todayDone = false,
    this.lastCompleted,
  });

  // FIX: Handle both String (local) and Timestamp (Firestore)
  factory Habit.fromJson(Map<String, dynamic> json) {
    DateTime? completedDate;
    final lastComp = json['lastCompleted'];

    if (lastComp is Timestamp) {
      completedDate = lastComp.toDate(); // Handle Firestore Timestamp
    } else if (lastComp is String) {
      completedDate = DateTime.parse(lastComp); // Handle local ISO String
    } 

    return Habit(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      streak: json['streak'] ?? 0,
      todayDone: json['todayDone'] ?? false,
      lastCompleted: completedDate,
    );
  }

  // NOTE: This toJson is used for local saving (Storage.saveHabits) and relies on ISO strings.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'streak': streak,
      'todayDone': todayDone,
      // CRITICAL: Ensure local saving uses ISO string
      'lastCompleted': lastCompleted?.toIso8601String(),
    };
  }
}

// Dynamic background images for Habits page
const List<String> habitBackgrounds = [
  'assets/images/mountain_bg.jpg',
  'assets/images/forest_bg.jpg',
  'assets/images/sky_bg.jpg',
  'assets/images/water_bg.jpg',
];

// NEW: Dynamic Motivational Quotes (Used by DashboardPage)
const List<String> motivationalQuotes = [
  "The greatest weapon against stress is our ability to choose one thought over another.",
  "You don't have to control your thoughts. You just have to stop letting them control you.",
  "Self-care is how you take your power back.",
  "Mental health is a process, not a destination.",
  "Be kind to your mind.",
  "The mind is everything. What you think you become.",
];

// ----------------------------- Storage Helper -----------------------------
class Storage {
  static const String moodsKey = 'mw_moods_v1';
  static const String journalKey = 'mw_journal_v1';
  static const String habitsKey = 'mw_habits_v1';

  static Future<void> saveMoods(List<MoodEntry> moods) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      moodsKey,
      jsonEncode(moods.map((e) => e.toJson()).toList()),
    );
  }

  static Future<List<MoodEntry>> loadMoods() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(moodsKey);
    if (s == null) return [];
    final arr = jsonDecode(s) as List;
    return arr.map((e) => MoodEntry.fromJson(e)).toList();
  }

  static Future<void> saveJournal(List<JournalEntry> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      journalKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static Future<List<JournalEntry>> loadJournal() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(journalKey);
    if (s == null) return [];
    final arr = jsonDecode(s) as List;
    return arr.map((e) => JournalEntry.fromJson(e)).toList();
  }

  static Future<void> saveHabits(List<Habit> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      habitsKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static Future<List<Habit>> loadHabits() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(habitsKey);
    if (s == null) return [];
    final arr = jsonDecode(s) as List;
    return arr.map((e) => Habit.fromJson(e)).toList();
  }
}

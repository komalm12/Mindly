// Mental Wellness - Flutter Starter
// Single-file starter app for a mental health wellness & tracker app
// Features: Dashboard, Mood Tracker, Journal, Habits, Settings
// Uses shared_preferences for simple persistence.
// Mental Wellness - Flutter Starter
// Updated: Firebase Auth + Firestore Mood Persistence

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'auth_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'breathing_exercise_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Mindly',
      theme: ThemeData(primarySwatch: Colors.indigo),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasData) {
            return const HomePage();
          } else {
            return const AuthPage();
          }
        },
      ),
    );
  }
}

// ----------------------------- Home Page -----------------------------
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mindly Home'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          )
        ],
      ),
      body: const HomeShell(),
    );
  }
}

// ----------------------------- Home Shell with Bottom Navigation -----------------------------
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  _HomeShellState createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;
  final List<Widget> _pages = [
    DashboardPage(),
    MoodTrackerPage(),
    JournalPage(),
    HabitsPage(),
    
    AudioTherapyPage(),

  ];

  void _onTap(int idx) => setState(() => _selectedIndex = idx);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onTap,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.mood), label: 'Mood'),
          BottomNavigationBarItem(icon: Icon(Icons.book), label: 'Journal'),
          BottomNavigationBarItem(icon: Icon(Icons.check_circle), label: 'Habits'),
          BottomNavigationBarItem(icon: Icon(Icons.audiotrack), label: 'Audio'),
          BottomNavigationBarItem(icon: Icon(Icons.air), label: 'Breathing'),
        ],
      ),
    );
  }
}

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
        time: DateTime.parse(j['time']),
        value: j['value'],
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
  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
        id: j['id'],
        time: DateTime.parse(j['time']),
        text: j['text'],
      );
}

class Habit {
  final String id;
  final String title;
  int streak;
  bool todayDone;
  Habit({required this.id, required this.title, this.streak = 0, this.todayDone = false});

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'streak': streak,
        'todayDone': todayDone,
      };

  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
        id: j['id'],
        title: j['title'],
        streak: j['streak'] ?? 0,
        todayDone: j['todayDone'] ?? false,
      );
}

// ----------------------------- Storage Helper -----------------------------
class Storage {
  static const String moodsKey = 'mw_moods_v1';
  static const String journalKey = 'mw_journal_v1';
  static const String habitsKey = 'mw_habits_v1';

  static Future<void> saveMoods(List<MoodEntry> moods) async {
    final prefs = await SharedPreferences.getInstance();
    final s = jsonEncode(moods.map((m) => m.toJson()).toList());
    await prefs.setString(moodsKey, s);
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
    if (s == null) return _defaultHabits();
    final arr = jsonDecode(s) as List;
    return arr.map((e) => Habit.fromJson(e)).toList();
  }

  static List<Habit> _defaultHabits() => [
        Habit(id: 'h1', title: 'Drink water'),
        Habit(id: 'h2', title: 'Meditate 5 min'),
        Habit(id: 'h3', title: 'Sleep 7+ hours'),
      ];
}

// ----------------------------- Dashboard -----------------------------
// for Storage, MoodEntry, JournalEntry, Habit

class DashboardPage extends StatefulWidget {
  @override
  _DashboardPageState createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  List<MoodEntry> _moods = [];
  List<JournalEntry> _journal = [];
  List<Habit> _habits = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final moods = await Storage.loadMoods();
    final journal = await Storage.loadJournal();
    final habits = await Storage.loadHabits();
    setState(() {
      _moods = moods;
      _journal = journal;
      _habits = habits;
    });
  }

  String _friendlyMood(int v) {
    switch (v) {
      case 0:
        return 'Very low';
      case 1:
        return 'Low';
      case 2:
        return 'Okay';
      case 3:
        return 'Good';
      case 4:
        return 'Great';
      default:
        return '-';
    }
  }

  // ----------------- Mood Line Chart -----------------
  Widget _buildMoodChart() {
    if (_moods.isEmpty) return Text('No mood data yet');
    final spots = _moods.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), e.value.value.toDouble());
    }).toList();

    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(show: true),
          borderData: FlBorderData(show: true),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: true),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: Colors.indigo,
              barWidth: 4,
              dotData: FlDotData(show: true),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------- Habit Bar Chart -----------------
  Widget _buildHabitChart() {
    if (_habits.isEmpty) return Text('No habit data yet');
    final barGroups = _habits.asMap().entries.map((e) {
      return BarChartGroupData(
        x: e.key,
        barRods: [
          BarChartRodData(
            toY: e.value.streak.toDouble(),
            color: Colors.green,
            width: 16,
          ),
        ],
      );
    }).toList();

    return SizedBox(
      height: 200,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: true),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= _habits.length) return Container();
                  return Text(
                    _habits[idx].title,
                    style: TextStyle(fontSize: 10),
                  );
                },
              ),
            ),
          ),
          barGroups: barGroups,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final latest = _moods.isNotEmpty ? _moods.last : null;

    return SafeArea(
      child: Scaffold(
        appBar: AppBar(title: Text('Mindly')),
        body: RefreshIndicator(
          onRefresh: _loadAll,
          child: ListView(
            padding: EdgeInsets.all(16),
            children: [
              // ---------------- Today Card ----------------
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Today',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      SizedBox(height: 8),
                      if (latest != null) ...[
                        Text('Mood: ${_friendlyMood(latest.value)}'),
                        SizedBox(height: 4),
                        Text('Note: ${latest.note.isEmpty ? '—' : latest.note}'),
                        SizedBox(height: 8),
                        Text('Recorded at: ${latest.time}'),
                      ] else
                        Text('No mood recorded yet. Use the Mood tab to add one.'),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 12),

              // -------------- Quick Actions ---------------
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quick Actions',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => _navTo(context, 1),
                            icon: Icon(Icons.mood),
                            label: Text('Record Mood'),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => _navTo(context, 2),
                            icon: Icon(Icons.book),
                            label: Text('Write Journal'),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => _navTo(context, 3),
                            icon: Icon(Icons.check),
                            label: Text('Mark Habit'),
                        
                          ),
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const AudioTherapyPage()),
                                );
                                },
                                icon: const Icon(Icons.music_note),
                                label: const Text('Audio Therapy'),
                                ),
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const BreathingExercisePage()),
                                );
                                },
                                icon: const Icon(Icons.air),
                                label: const Text('Breathing'),
                                ),
      
                         


                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16),

              // ----------------- Mood Chart ----------------
              Text('Mood Trend', style: Theme.of(context).textTheme.titleMedium),
              SizedBox(height: 8),
              _buildMoodChart(),
              SizedBox(height: 24),

              // ----------------- Habit Chart ----------------
              Text('Habit Streaks', style: Theme.of(context).textTheme.titleMedium),
              SizedBox(height: 8),
              _buildHabitChart(),
              SizedBox(height: 24),

              // ----------------- Recent Journal --------------
              Text('Recent Journal', style: Theme.of(context).textTheme.titleMedium),
              SizedBox(height: 8),
              ..._journal.take(3).map(
                    (j) => ListTile(
                      title: Text(
                        j.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('${j.time}'),
                    ),
                  ),
              SizedBox(height: 12),

              // ----------------- Habits List ----------------
              Text('Habits', style: Theme.of(context).textTheme.titleMedium),
              SizedBox(height: 8),
              ..._habits.map(
                (h) => ListTile(
                  title: Text(h.title),
                  trailing: Text('Streak: ${h.streak}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _navTo(BuildContext ctx, int index) {
    Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => DemoOpenIndex(index)));
  }
}


// ----------------------------- Mood Tracker -----------------------------
class MoodTrackerPage extends StatefulWidget {
  const MoodTrackerPage({Key? key}) : super(key: key);

  @override
  _MoodTrackerPageState createState() => _MoodTrackerPageState();
}

class _MoodTrackerPageState extends State<MoodTrackerPage> {
  int _selected = 2; // Default mood: Neutral
  final TextEditingController _noteController = TextEditingController();

  // ✅ Save mood to Firestore
  Future<void> _saveMood() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('mood_history')
          .add({
        'mood_value': _selected,
        'mood_note': _noteController.text,
        'timestamp': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Mood saved successfully!")),
      );

      _noteController.clear();
      setState(() {}); // Refresh UI
    }
  }

  // ✅ Fetch last 7 mood entries
  Future<List<Map<String, dynamic>>> fetchMoodHistory() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('mood_history')
        .orderBy('timestamp', descending: true)
        .limit(7)
        .get();

    return snapshot.docs.map((doc) => doc.data()).toList();
  }

  // 🧩 Convert mood value to label
  String _getMoodLabel(int mood) {
    switch (mood) {
      case 0:
        return "Very Sad";
      case 1:
        return "Sad";
      case 2:
        return "Neutral";
      case 3:
        return "Happy";
      case 4:
        return "Very Happy";
      default:
        return "Neutral";
    }
  }

  // 🎨 Mood color for chart
  Color _getMoodColor(int mood) {
    switch (mood) {
      case 0:
        return Colors.redAccent;
      case 1:
        return Colors.orange;
      case 2:
        return Colors.blueGrey;
      case 3:
        return Colors.lightGreen;
      case 4:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Mood Tracker"),
        backgroundColor: Colors.teal,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: fetchMoodHistory(),
        builder: (context, snapshot) {
          final moods = snapshot.data ?? [];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  "How are you feeling today?",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),

                // Mood Slider
                Slider(
                  value: _selected.toDouble(),
                  min: 0,
                  max: 4,
                  divisions: 4,
                  label: _getMoodLabel(_selected),
                  onChanged: (value) {
                    setState(() {
                      _selected = value.toInt();
                    });
                  },
                ),
                Text(
                  "Selected Mood: ${_getMoodLabel(_selected)}",
                  style: const TextStyle(fontSize: 16),
                ),

                const SizedBox(height: 20),

                // Note input
                TextField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: "Add a note (optional)",
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 20),

                ElevatedButton.icon(
                  onPressed: _saveMood,
                  icon: const Icon(Icons.save),
                  label: const Text("Save Mood"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),

                const SizedBox(height: 30),

                // 📊 Mood Chart Section
                if (snapshot.hasData && moods.isNotEmpty)
                  Column(
                    children: [
                      const Text(
                        "Mood Trend (Last 7 Days)",
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 200,
                        child: LineChart(
                          LineChartData(
                            gridData: FlGridData(show: true),
                            titlesData: FlTitlesData(
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (value, meta) {
                                    final index = value.toInt();
                                    if (index >= 0 && index < moods.length) {
                                      final date = moods[index]['timestamp']
                                          ?.toDate();
                                      return Text(
                                        "${date?.day}/${date?.month}",
                                        style: const TextStyle(fontSize: 10),
                                      );
                                    }
                                    return const Text('');
                                  },
                                ),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  interval: 1,
                                  getTitlesWidget: (value, meta) => Text(
                                    _getMoodLabel(value.toInt()),
                                    style: const TextStyle(fontSize: 8),
                                  ),
                                ),
                              ),
                            ),
                            borderData: FlBorderData(show: true),
                            lineBarsData: [
                              LineChartBarData(
                                isCurved: true,
                                color: Colors.teal,
                                spots: List.generate(
                                  moods.length,
                                  (index) {
                                    final mood =
                                        moods[moods.length - 1 - index];
                                    final moodValue = mood['mood_value'] ?? 2;
                                    return FlSpot(index.toDouble(),
                                        moodValue.toDouble());
                                  },
                                ),
                                dotData: FlDotData(show: true),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: Colors.teal.withOpacity(0.2),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 30),

                // 🕓 Mood History List
                const Text(
                  "Mood History",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                if (snapshot.connectionState == ConnectionState.waiting)
                  const CircularProgressIndicator()
                else if (!snapshot.hasData || moods.isEmpty)
                  const Text("No mood history yet.")
                else
                  Column(
                    children: moods.map((m) {
                      final date = m['timestamp']?.toDate();
                      final formattedDate = date != null
                          ? "${date.day}/${date.month}/${date.year}"
                          : "Unknown Date";
                      return Card(
                        elevation: 2,
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        child: ListTile(
                          leading: Icon(Icons.mood,
                              color: _getMoodColor(m['mood_value'] ?? 2)),
                          title: Text(
                              "Mood: ${_getMoodLabel(m['mood_value'] ?? 2)}"),
                          subtitle: Text(
                              "${m['mood_note'] ?? 'No note'}\nDate: $formattedDate"),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ----------------------------- Demo/Other Pages -----------------------------
class DemoOpenIndex extends StatelessWidget {
  final int index;
  const DemoOpenIndex(this.index, {super.key});
  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text('Use bottom bar in main screen to navigate.')),
    );
  }
}

// ----------------------------- Journal -----------------------------
class JournalPage extends StatefulWidget {
  const JournalPage({super.key});

  @override
  _JournalPageState createState() => _JournalPageState();
}

class _JournalPageState extends State<JournalPage> {
  List<JournalEntry> _entries = [];
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    final local = await Storage.loadJournal();
    setState(() => _entries = local);

    // Firestore load
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('journal')
          .orderBy('time', descending: true)
          .get();
      final cloudEntries = snapshot.docs
          .map((d) => JournalEntry.fromJson(d.data()))
          .toList();
      if (cloudEntries.isNotEmpty) {
        setState(() => _entries = cloudEntries);
        Storage.saveJournal(cloudEntries); // keep local in sync
      }
    }
  }

  Future<void> _addEntry(String text) async {
    final entry = JournalEntry(id: DateTime.now().millisecondsSinceEpoch.toString(), time: DateTime.now(), text: text);
    _entries.insert(0, entry);
    await Storage.saveJournal(_entries);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('journal')
          .doc(entry.id)
          .set(entry.toJson());
    }

    setState(() => _controller.clear());
  }

  Future<void> _deleteEntry(JournalEntry entry) async {
    _entries.remove(entry);
    await Storage.saveJournal(_entries);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('journal')
          .doc(entry.id)
          .delete();
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(title: const Text('Journal')),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(
                  hintText: 'Write something...',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.send),
                    onPressed: () {
                      if (_controller.text.trim().isNotEmpty) _addEntry(_controller.text.trim());
                    },
                  ),
                  border: const OutlineInputBorder(),
                ),
                minLines: 1,
                maxLines: 3,
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadEntries,
                child: ListView.builder(
                  itemCount: _entries.length,
                  itemBuilder: (context, idx) {
                    final e = _entries[idx];
                    return ListTile(
                      title: Text(e.text),
                      subtitle: Text(e.time.toLocal().toString()),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => _deleteEntry(e),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ----------------------------- Habits -----------------------------
class HabitsPage extends StatefulWidget {
  const HabitsPage({super.key});

  @override
  _HabitsPageState createState() => _HabitsPageState();
}

class _HabitsPageState extends State<HabitsPage> {
  List<Habit> _habits = [];

  @override
  void initState() {
    super.initState();
    _loadHabits();
  }

  Future<void> _loadHabits() async {
    final local = await Storage.loadHabits();
    setState(() => _habits = local);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('habits')
          .get();
      if (snapshot.docs.isNotEmpty) {
        final cloud = snapshot.docs.map((d) => Habit.fromJson(d.data())).toList();
        setState(() => _habits = cloud);
        Storage.saveHabits(cloud); // keep local in sync
      }
    }
  }

  Future<void> _toggleDone(Habit h) async {
    h.todayDone = !h.todayDone;
    h.streak = h.todayDone ? h.streak + 1 : (h.streak > 0 ? h.streak - 1 : 0);
    await Storage.saveHabits(_habits);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('habits')
          .doc(h.id)
          .set(h.toJson());
    }
    setState(() {});
  }

  Future<void> _addHabit(String title) async {
    final habit = Habit(id: DateTime.now().millisecondsSinceEpoch.toString(), title: title);
    _habits.add(habit);
    await Storage.saveHabits(_habits);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('habits')
          .doc(habit.id)
          .set(habit.toJson());
    }
    setState(() {});
  }

  Future<void> _deleteHabit(Habit h) async {
    _habits.remove(h);
    await Storage.saveHabits(_habits);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('habits')
          .doc(h.id)
          .delete();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(title: const Text('Habits')),
        body: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadHabits,
                child: ListView.builder(
                  itemCount: _habits.length,
                  itemBuilder: (context, idx) {
                    final h = _habits[idx];
                    return ListTile(
                      title: Text(h.title),
                      leading: Checkbox(
                        value: h.todayDone,
                        onChanged: (_) => _toggleDone(h),
                      ),
                      subtitle: Text('Streak: ${h.streak}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => _deleteHabit(h),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: ElevatedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add Habit'),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (ctx) {
                      String newHabit = '';
                      return AlertDialog(
                        title: const Text('New Habit'),
                        content: TextField(
                          decoration: const InputDecoration(hintText: 'Habit name'),
                          onChanged: (v) => newHabit = v,
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              if (newHabit.trim().isNotEmpty) {
                                _addHabit(newHabit.trim());
                              }
                              Navigator.pop(ctx);
                            },
                            child: const Text('Add'),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
//---------------AudioTherapy Page-----------------------


class AudioTherapyPage extends StatefulWidget {
  const AudioTherapyPage({super.key});

  @override
  State<AudioTherapyPage> createState() => _AudioTherapyPageState();
}

class _AudioTherapyPageState extends State<AudioTherapyPage> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool isPlaying = false;
  String? currentAudio;

  final List<Map<String, String>> audios = [
  {'title': 'Peaceful Meditation', 'path': 'assets/audios/meditation-spiritual-music-330169.mp3'},
  {'title': 'Rain Relaxation', 'path': 'assets/audios/meditation-yoga-409201.mp3'},
  {'title': 'Omkar', 'path': 'assets/audios/bhajan1.mp3'},
];


  Future<void> playAudio(String path) async {
  if (currentAudio == path && isPlaying) {
    await _audioPlayer.pause();
    setState(() => isPlaying = false);
  } else {
    await _audioPlayer.stop();
    await _audioPlayer.play(AssetSource(path.replaceFirst('assets/', '')));
    setState(() {
      currentAudio = path;
      isPlaying = true;
    });
  }
}

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F5),
      appBar: AppBar(
        title: const Text(
          'Audio Therapy',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF4A4A4A),
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 2,
        centerTitle: true,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: audios.length,
        itemBuilder: (context, index) {
          final audio = audios[index];
          final isCurrent = currentAudio == audio['path'];

          return Card(
            color: isCurrent ? Colors.lightBlue.shade50 : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            margin: const EdgeInsets.symmetric(vertical: 10),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              title: Text(
                audio['title']!,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              trailing: IconButton(
                icon: Icon(
                  isCurrent && isPlaying
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_fill,
                  size: 40,
                  color: Colors.blueAccent,
                ),
                onPressed: () => playAudio(audio['path']!),
              ),
            ),
          );
        },
      ),
    );
  }
}





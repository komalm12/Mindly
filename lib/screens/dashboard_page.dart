// lib/screens/dashboard_page.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart'; // Must be present
import '../data_models.dart';
import '../assessment_page.dart';
import '../suggestions_page.dart';
import '../main.dart';
import 'dart:math';
import 'dart:convert';
import 'package:http/http.dart' as http;

Future<void> migrateOldJournals() async {
  final user = FirebaseAuth.instance.currentUser;
  print(FirebaseAuth.instance.currentUser?.uid);

  if (user == null) return;

  final firestore = FirebaseFirestore.instance;
  final oldCollection = firestore
      .collection('users')
      .doc(user.uid)
      .collection('journal_entries');
  final newCollection = firestore
      .collection('users')
      .doc(user.uid)
      .collection('journal');

  final oldDocs = await oldCollection.get();
  for (var doc in oldDocs.docs) {
    await newCollection.doc(doc.id).set(doc.data());
    await oldCollection.doc(doc.id).delete(); // optional
  }
  debugPrint('✅ Migration complete: journal_entries → journal');
}

// ----------------------------- Sentiment Service (RESTORED INTERNAL) -----------------------------

class SentimentService {
  static const String _baseUrl =
      "http://10.205.30.208:5000"; // your backend Flask server (LAN IP)

  static Future<Map<String, dynamic>> analyzeUser(String userId) async {
    final url = Uri.parse("$_baseUrl/analyze");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"user_id": userId}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception("Failed to analyze sentiment: ${response.body}");
    }
  }

  static const String baseUrl = _baseUrl;
}

// ----------------------------- Dashboard -----------------------------
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => DashboardPageState();
}

class DashboardPageState extends State<DashboardPage> {
  List<JournalEntry> _journal = [];
  List<Habit> _habits = [];
  bool _showReassessmentPrompt = false;
  String _currentQuote = motivationalQuotes[0];
  int _quoteImageIndex = 0;

  // --- AI Sentiment Advice variables ---
  String? _adviceText;
  bool _isAnalyzing = false;

  // 🔹 New variable for Firestore AI advice fetch
  Map<String, dynamic>? aiAdvice;

  @override
  void initState() {
    super.initState();
    migrateOldJournals();
    _loadJournal();
    _loadHabits();
    _setRandomQuote();
    // Use the Firestore fetch on init to load the latest advice instantly
    _fetchAndSetAIAdvice();
  }

  // ----------------------------- AI Advice: Fetch from Firestore -----------------------------
  Future<void> _fetchAndSetAIAdvice() async {
    final data = await fetchAIAdvice();
    if (data != null) {
      setState(() {
        aiAdvice = data;
        _adviceText = data['advice'];
      });
    }
  }

  Future<Map<String, dynamic>?> fetchAIAdvice() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final doc =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('suggestions')
            .doc('latest')
            .get();

    if (doc.exists) {
      return doc.data();
    } else {
      return null;
    }
  }

  // ----------------------------- AI Advice: Trigger Analysis (RESTORED) -----------------------------
  Future<void> _getAIAdvice() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _isAnalyzing = true);
    try {
      final result = await SentimentService.analyzeUser(user.uid);

      await _fetchAndSetAIAdvice();
    } catch (e) {
      if (mounted) {
        setState(() {
          _adviceText =
              "⚠️ Could not fetch AI advice. Please ensure Python server is running.";
        });
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  // ----------------------------- Random Quote (Keep) -----------------------------
  void _setRandomQuote() {
    final random = Random();
    setState(() {
      _currentQuote =
          motivationalQuotes[random.nextInt(motivationalQuotes.length)];
      _quoteImageIndex = random.nextInt(habitBackgrounds.length);
    });
  }

  // ----------------------------- Firebase Streams (Keep) -----------------------------
  Stream<List<MoodEntry>> moodStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('mood_history')
        .orderBy('timestamp', descending: true)
        .limit(7)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) {
                final data = doc.data();
                return MoodEntry(
                  time: (data['timestamp'] as Timestamp).toDate(),
                  value: data['mood_value'] ?? 2,
                  note: data['mood_note'] ?? '',
                );
              }).toList(),
        );
  }

  Stream<Timestamp?> lastAssessmentStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('assessments')
        .orderBy('time', descending: true)
        .limit(1)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.isNotEmpty
                  ? snapshot.docs.first.data()['time'] as Timestamp?
                  : null,
        );
  }

  Stream<Map<String, dynamic>?> suggestionsStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('suggestions')
        .doc('latest')
        .snapshots()
        .map((snapshot) => snapshot.data());
  }

  // ----------------------------- Reassessment Check (Keep) -----------------------------
  void _checkReassessment(Timestamp? lastTime) {
    if (lastTime == null) return;
    final lastAssessmentDate = lastTime.toDate();
    final daysSinceLast = DateTime.now().difference(lastAssessmentDate).inDays;
    const int assessmentFrequencyDays = 30;

    if (daysSinceLast >= assessmentFrequencyDays) {
      if (!_showReassessmentPrompt) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _showReassessmentPrompt = true);
        });
      }
    } else if (daysSinceLast < assessmentFrequencyDays &&
        _showReassessmentPrompt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _showReassessmentPrompt = false);
      });
    }
  }

  // ----------------------------- Data Loading (Keep) -----------------------------
  Future<void> _loadJournal() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final snapshot =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('journal')
                .orderBy('time', descending: true)
                .limit(3)
                .get();

        final entries =
            snapshot.docs.map((d) => JournalEntry.fromJson(d.data())).toList();
        if (mounted) setState(() => _journal = entries);
      }
    } catch (e) {
      debugPrint("Error loading journal: $e");
    }
  }

  Future<void> _loadHabits() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final snapshot =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('habits')
                .get();

        final entries =
            snapshot.docs.map((d) => Habit.fromJson(d.data())).toList();
        setState(() => _habits = entries);
      }
    } catch (e) {
      debugPrint("Error loading habits: $e");
    }
  }

  // ----------------------------- Helpers (Keep) -----------------------------
  String _friendlyMood(int value) {
    switch (value) {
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

  String _getMoodLabel(int mood) {
    switch (mood) {
      case 0:
        return "V. Sad";
      case 1:
        return "Sad";
      case 2:
        return "Neutral";
      case 3:
        return "Happy";
      case 4:
        return "V. Happy";
      default:
        return "";
    }
  }

  // ----------------------------- Quote Card (UPDATED UI) -----------------------------
  Widget _buildQuoteCard(BuildContext context) {
    final theme = Theme.of(context);
    final bgAsset = habitBackgrounds[_quoteImageIndex];

    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: theme.colorScheme.secondary.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        image: DecorationImage(
          image: AssetImage(bgAsset),
          fit: BoxFit.cover,
          opacity: 0.2,
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                '“$_currentQuote”',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  // Use GoogleFonts
                  fontSize: 16,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onBackground,
                  shadows: const [Shadow(color: Colors.white, blurRadius: 4)],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            right: 8,
            child: IconButton(
              icon: Icon(
                Icons.refresh,
                color: theme.colorScheme.onBackground.withOpacity(0.6),
              ),
              onPressed: _setRandomQuote,
              tooltip: 'New Quote',
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------- AI Advice Card (UPDATED UI & FUNCTIONALITY) -----------------------------
  Widget _buildAIAdviceCard(Map<String, dynamic>? latestSuggestion) {
    final theme = Theme.of(context);

    final overallScore = latestSuggestion?['overall_score'];
    final firestoreAdvice = latestSuggestion?['advice'];
    final suggestedHabits =
        latestSuggestion?['suggested_habits'] as List<dynamic>?;

    final String defaultMessage =
        "Data loading or analysis not yet run. Tap the refresh button to generate your insights.";

    return Container(
      // Gen Z UI Gradient and Shadows
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.tertiary.withOpacity(0.8),
            theme.colorScheme.secondary.withOpacity(0.7),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withOpacity(0.5),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 10),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "AI Wellness Insight 🧠",
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onBackground,
                  ),
                ),

                _isAnalyzing
                    ? Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.colorScheme.onBackground,
                        ),
                      ),
                    )
                    : IconButton(
                      icon: Icon(
                        Icons.refresh,
                        color: theme.colorScheme.onBackground,
                      ),
                      onPressed: _getAIAdvice,
                      tooltip: "Run AI Analysis",
                    ),
              ],
            ),
            const SizedBox(height: 15),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  firestoreAdvice ?? defaultMessage,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: theme.colorScheme.onBackground,
                    height: 1.4,
                  ),
                ),

                if (suggestedHabits != null && suggestedHabits.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "🚀 Your Focus Plan:",
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...suggestedHabits
                            .cast<String>()
                            .map(
                              (habit) => Padding(
                                padding: const EdgeInsets.only(bottom: 8.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.star_rate_rounded,
                                      size: 20,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        habit,
                                        style: GoogleFonts.poppins(
                                          fontSize: 15,
                                          color: theme.colorScheme.onBackground,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ],
                    ),
                  ),

                // Overall Score Footer
                if (overallScore != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 15),
                    child: Text(
                      "✨ Wellness Score: ${overallScore.toStringAsFixed(2)}",
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------- Mood Chart (Restored Simple Logic) -----------------------------
  Widget _buildMoodChart(BuildContext context, List<MoodEntry> moods) {
    if (moods.isEmpty) return const Text('No mood data yet.');

    final chartData = moods.reversed.toList();
    final spots = List.generate(chartData.length, (index) {
      final mood = chartData[index];
      return FlSpot(index.toDouble(), mood.value.toDouble());
    });

    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (chartData.length - 1).toDouble(),
          minY: 0,
          maxY: 4,
          gridData: FlGridData(show: true),

          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  return Text(
                    _getMoodLabel(value.toInt()),
                    style: GoogleFonts.poppins(fontSize: 10),
                  );
                },
                interval: 1,
                reservedSize: 30,
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  if (value.toInt() < chartData.length) {
                    final date = chartData[value.toInt()].time;
                    return Text(
                      '${date.month}/${date.day}',
                      style: GoogleFonts.poppins(fontSize: 10),
                    );
                  }
                  return Container();
                },
                reservedSize: 30,
                interval: 1,
              ),
            ),
          ),
          borderData: FlBorderData(show: true),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: Theme.of(context).colorScheme.primary,
              barWidth: 3,
              belowBarData: BarAreaData(
                show: true,
                color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------- Build UI (Keep) -----------------------------
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MoodEntry>>(
      stream: moodStream(),
      builder: (context, moodSnapshot) {
        final moods = moodSnapshot.data ?? [];
        final latest = moods.isNotEmpty ? moods.first : null;

        return StreamBuilder<Timestamp?>(
          stream: lastAssessmentStream(),
          builder: (context, assessmentSnapshot) {
            if (assessmentSnapshot.hasData) {
              _checkReassessment(assessmentSnapshot.data);
            }

            return StreamBuilder<Map<String, dynamic>?>(
              stream: suggestionsStream(),
              builder: (context, suggestionSnapshot) {
                final latestSuggestion = suggestionSnapshot.data;

                return SafeArea(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      _loadJournal();
                      _loadHabits();
                      _setRandomQuote();
                      await _getAIAdvice();
                    },
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _buildQuoteCard(context),
                        const SizedBox(height: 16),
                        _buildAIAdviceCard(latestSuggestion),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildTodaysMoodSummary(
                                latest ??
                                    MoodEntry(
                                      time: DateTime.now(),
                                      value: 2,
                                      note: '',
                                    ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(child: _buildHabitStreaksSummary()),
                          ],
                        ),
                        const SizedBox(height: 24),
                        _buildMoodTrendCard(context, moods),
                        const SizedBox(height: 24),
                        _buildRecentJournalCard(),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // ----------------------------- Other Widgets (Updated UI) -----------------------------

  Widget _buildTodaysMoodSummary(MoodEntry? latest) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Today\'s Mood',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onBackground,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            latest != null ? _friendlyMood(latest.value) : 'No data',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildHabitStreaksSummary() {
    int activeHabits = _habits.length;
    int maxStreak = _habits.fold(
      0,
      (max, h) => h.streak > max ? h.streak : max,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Habit Status',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onBackground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$activeHabits Active Habits',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onBackground,
              ),
            ),
            Text(
              'Longest Streak: $maxStreak days',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoodTrendCard(BuildContext context, List<MoodEntry> moods) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mood Trend (Last 7 Days)',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onBackground,
                ),
              ),
              const SizedBox(height: 8),
              _buildMoodChart(context, moods),
            ],
          ),
        ),
      );

  Widget _buildRecentJournalCard() => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Journal',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onBackground,
            ),
          ),
          const SizedBox(height: 8),
          if (_journal.isEmpty)
            Text(
              'Start journaling to see entries here.',
              style: GoogleFonts.poppins(),
            )
          else
            ..._journal
                .take(2)
                .map(
                  (j) => ListTile(
                    title: Text(
                      j.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        color: Theme.of(context).colorScheme.onBackground,
                      ),
                    ),
                    subtitle: Text(
                      '${j.time.toLocal().toString().split('.')[0]}',
                      style: GoogleFonts.poppins(),
                    ),
                  ),
                ),
        ],
      ),
    ),
  );
}

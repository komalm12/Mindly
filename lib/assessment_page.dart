// lib/assessment_page.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'suggestions_page.dart';
import 'main.dart';
import 'data_models.dart'; // Import Habit model from here

class AssessmentPage extends StatefulWidget {
  const AssessmentPage({super.key});

  @override
  State<AssessmentPage> createState() => _AssessmentPageState();
}

class _AssessmentPageState extends State<AssessmentPage>
    with SingleTickerProviderStateMixin {
  int _currentQuestionIndex = 0;
  final List<int> _scores = [0, 0, 0, 0, 0];
  bool _loading = false;

  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  final List<Map<String, dynamic>> _questions = [
    {
      'question': 'Feeling down, depressed, or hopeless?',
      'options': [
        'Not at all',
        'Several days',
        'More than half the days',
        'Nearly every day',
      ],
      'key': 'q1_depressed',
    },
    {
      'question': 'Little interest or pleasure in doing things?',
      'options': [
        'Not at all',
        'Several days',
        'More than half the days',
        'Nearly every day',
      ],
      'key': 'q2_interest',
    },
    {
      'question': 'Feeling nervous, anxious, or on edge?',
      'options': [
        'Not at all',
        'Several days',
        'More than half the days',
        'Nearly every day',
      ],
      'key': 'q3_anxious',
    },
    {
      'question': 'Trouble relaxing or having trouble sleeping?',
      'options': [
        'Not at all',
        'Several days',
        'More than half the days',
        'Nearly every day',
      ],
      'key': 'q4_sleep',
    },
    {
      'question': 'Being easily annoyed or irritable?',
      'options': [
        'Not at all',
        'Several days',
        'More than half the days',
        'Nearly every day',
      ],
      'key': 'q5_irritable',
    },
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _nextQuestion(int score) {
    setState(() {
      _scores[_currentQuestionIndex] = score;
    });

    if (_currentQuestionIndex < _questions.length - 1) {
      _controller.reverse().then((_) {
        setState(() => _currentQuestionIndex++);
        _controller.forward();
      });
    } else {
      _submitAssessment();
    }
  }

  Future<void> _submitAssessment() async {
    setState(() => _loading = true);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _loading = false);
      return;
    }

    final int totalScore = _scores.reduce((a, b) => a + b);
    final db = FirebaseFirestore.instance;

    String suggestionTitle;
    String suggestionText;
    List<String> habitsToGenerate = [];

    // --- Logic to determine initial suggestion text based on score ---
    if (totalScore <= 4) {
      suggestionTitle = 'Great Start!';
      suggestionText =
          "Your results look positive. Keep up your current wellness practices 🌈";
      habitsToGenerate = [
        "Daily Mood Check-in",
        "5 minutes of gratitude journaling",
      ];
    } else if (totalScore <= 8) {
      suggestionTitle = 'Mindfulness Focus';
      suggestionText =
          "A bit of stress is okay — let’s focus on balance and self-care 🌿";
      habitsToGenerate = [
        "10 minutes of guided meditation",
        "Breathing exercise daily",
        "Log your mood once per day",
      ];
    } else {
      suggestionTitle = 'Support Recommended';
      suggestionText =
          "It looks like you may need some extra care. Let's add gentle habits 🌼";
      habitsToGenerate = [
        "Write a journal entry for 5 minutes",
        "One mindful breathing session",
        "Talk to a loved one or friend",
      ];
    }

    try {
      // 1. Save detailed assessment record
      await db.collection('users').doc(user.uid).collection('assessments').add({
        'time': FieldValue.serverTimestamp(),
        'total_score': totalScore,
        'raw_scores': Map.fromIterables(
          _questions.map((q) => q['key']),
          _scores,
        ),
      });

      // 2. 🌟 NEW: Save score to main user doc for AI input
      // This is the key update for the backend AI/ML analysis trigger.
      await db.collection('users').doc(user.uid).set({
        'hasCompletedAssessment': true,
        'lastAssessmentTime': FieldValue.serverTimestamp(),
        'lastAssessmentScore': totalScore, // <--- Key Data Point for AI
      }, SetOptions(merge: true));

      // 3. Save the base suggestion (this can be immediately displayed or overwritten by Cloud Function)
      await db
          .collection('users')
          .doc(user.uid)
          .collection('suggestions')
          .doc('latest')
          .set({
            'time': FieldValue.serverTimestamp(),
            'title': suggestionTitle,
            'text': suggestionText,
            'score': totalScore,
          });

      // 4. Habit generation logic
      final habitCollection = db
          .collection('users')
          .doc(user.uid)
          .collection('habits');

      for (var title in habitsToGenerate) {
        final existing =
            await habitCollection
                .where('title', isEqualTo: title)
                .limit(1)
                .get();

        if (existing.docs.isEmpty) {
          final newHabit = Habit(
            id: '',
            title: title,
            streak: 0,
            todayDone: false,
          );

          final docRef = await habitCollection.add(newHabit.toJson());
          await docRef.update({'id': docRef.id});
        }
      }

      if (mounted) {
        // Navigate to the SuggestionsPage
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder:
                (context) => SuggestionsPage(
                  suggestionTitle: suggestionTitle,
                  suggestionText: suggestionText,
                  totalScore: totalScore,
                ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error submitting assessment: $e')),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentQ = _questions[_currentQuestionIndex];
    final progress = (_currentQuestionIndex + 1) / _questions.length;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFB2FEFA), Color(0xFF0ED2F7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          image: const DecorationImage(
            image: AssetImage('assets/images/sky_bg.jpg'),
            fit: BoxFit.cover,
            opacity: 0.1,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                // Header and progress bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Wellness Check',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.teal.shade800,
                      ),
                    ),
                    Text(
                      '${_currentQuestionIndex + 1}/${_questions.length}',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: Colors.teal.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 10,
                    backgroundColor: Colors.teal.shade50,
                    color: Colors.teal.shade400,
                  ),
                ),
                const SizedBox(height: 30),

                // Question container
                Expanded(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.teal.shade100,
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            currentQ['question'],
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: Colors.teal.shade800,
                            ),
                          ),
                          const SizedBox(height: 50),

                          // Enlarged option buttons
                          if (_loading)
                            const Center(child: CircularProgressIndicator())
                          else
                            Column(
                              children: List.generate(
                                currentQ['options'].length,
                                (index) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 8,
                                  ),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        elevation: 5,
                                        shadowColor: Colors.teal.withOpacity(
                                          0.25,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          side: BorderSide(
                                            color: Colors.teal.shade300,
                                            width: 1.3,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 22,
                                          horizontal: 16,
                                        ),
                                      ),
                                      onPressed: () => _nextQuestion(index),
                                      child: Text(
                                        currentQ['options'][index],
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontSize: 18,
                                          color: Colors.teal.shade900,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

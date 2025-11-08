// lib/screens/habits_page.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // <--- CRITICAL IMPORT
import 'package:google_fonts/google_fonts.dart';
import '../data_models.dart';
import '../assessment_page.dart';
import '../suggestions_page.dart';
import '../main.dart';
import 'dart:math';
import 'dart:convert';
import 'package:http/http.dart' as http;

// Placeholder SentimentService (do not modify)
class SentimentService {
  static const String _baseUrl = "http://10.205.24.175:5000";
  static const String baseUrl = _baseUrl;

  static Future<Map<String, dynamic>> analyzeUser(String userId) async {
    throw UnimplementedError('SentimentService is a placeholder in this file.');
  }
}

// ----------------------------- Migration Function -----------------------------
Future<void> migrateOldJournals() async {
  final user = FirebaseAuth.instance.currentUser;
  print(user?.uid);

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
    await oldCollection.doc(doc.id).delete();
  }
  debugPrint('✅ Migration complete: journal_entries → journal');
}

// ----------------------------- Habits Page -----------------------------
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
    _loadAndCheckHabits();
  }

  // --- Reset daily habit status if a day has passed ---
  void _checkAndResetHabitStatus() {
    final today = DateTime.now();
    bool updated = false;

    for (var habit in _habits) {
      if (habit.lastCompleted != null || habit.streak > 0) {
        final lastDay =
            habit.lastCompleted ?? today.subtract(const Duration(days: 2));
        final lastDate = DateTime(lastDay.year, lastDay.month, lastDay.day);
        final todayDate = DateTime(today.year, today.month, today.day);
        final difference = todayDate.difference(lastDate).inDays;

        if (difference >= 1) {
          if (difference > 1) {
            if (habit.streak > 0) {
              habit.streak = 0;
              habit.lastCompleted = null;
              habit.todayDone = false;
              updated = true;
            } else if (habit.todayDone) {
              habit.todayDone = false;
              updated = true;
            }
          } else if (difference == 1 && habit.todayDone) {
            habit.todayDone = false;
            updated = true;
          }
        }
      }
    }

    if (updated) {
      if (mounted) setState(() {});
      _saveHabitsToFirestoreAndLocal();
    }
  }

  // ✅ Fixed: Proper Firestore batch write syntax
  Future<void> _saveHabitsToFirestoreAndLocal() async {
    await Storage.saveHabits(_habits); // Save locally

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final batch = FirebaseFirestore.instance.batch();
      final habitCollection = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('habits');

      for (var habit in _habits) {
        if (habit.id.isNotEmpty) {
          final docRef = habitCollection.doc(habit.id);

          batch.set(docRef, {
            'id': habit.id,
            'title': habit.title,
            'streak': habit.streak,
            'todayDone': habit.todayDone,
            'lastCompleted':
                habit.lastCompleted == null
                    ? null
                    : Timestamp.fromDate(habit.lastCompleted!),
          }, SetOptions(merge: true));
        }
      }
      await batch.commit();
    }
  }

  Future<void> _loadAndCheckHabits() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final snapshot =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('habits')
                .get();

        final cloud =
            snapshot.docs.map((d) {
              final data = d.data();
              data['id'] = d.id;
              return Habit.fromJson(data);
            }).toList();

        if (mounted) setState(() => _habits = cloud);
        await Storage.saveHabits(cloud);
      } catch (e) {
        debugPrint("Error loading habits from Firestore: $e");
      }
    } else {
      final local = await Storage.loadHabits();
      if (mounted) setState(() => _habits = local);
    }

    _checkAndResetHabitStatus();
  }

  Future<void> _toggleDone(Habit h) async {
    final now = DateTime.now();
    bool statusChanged = false;
    final today = DateTime(now.year, now.month, now.day);

    final wasCompletedToday =
        h.lastCompleted != null &&
        DateTime(
          h.lastCompleted!.year,
          h.lastCompleted!.month,
          h.lastCompleted!.day,
        ).isAtSameMomentAs(today);

    if (!h.todayDone) {
      h.todayDone = true;
      if (!wasCompletedToday) h.streak += 1;
      h.lastCompleted = now;
      statusChanged = true;
    } else {
      if (wasCompletedToday) {
        h.todayDone = false;
        if (h.streak > 0) h.streak -= 1;
        if (h.streak > 0 && h.lastCompleted != null) {
          h.lastCompleted = today.subtract(const Duration(days: 1));
        } else {
          h.lastCompleted = null;
        }
        statusChanged = true;
      }
    }

    if (statusChanged) {
      await _saveHabitsToFirestoreAndLocal();
      if (mounted) setState(() {});
    }
  }

  Future<void> _addHabit(String title) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error: User not authenticated.')),
        );
      }
      return;
    }

    final docRef = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('habits')
        .add({
          'title': title,
          'streak': 0,
          'todayDone': false,
          'lastCompleted': null,
        });

    final finalHabit = Habit(
      id: docRef.id,
      title: title,
      streak: 0,
      todayDone: false,
    );

    await docRef.update({'id': docRef.id});
    _habits.add(finalHabit);
    await _saveHabitsToFirestoreAndLocal();

    if (mounted) setState(() {});
  }

  Future<void> _deleteHabit(Habit h) async {
    _habits.removeWhere((habit) => habit.id == h.id);
    await Storage.saveHabits(_habits);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null && h.id.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('habits')
          .doc(h.id)
          .delete();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'Habit Tracker',
            style: GoogleFonts.poppins(
              color: theme.colorScheme.onBackground,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
          automaticallyImplyLeading: false,
        ),
        body: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadAndCheckHabits,
                child: ListView.builder(
                  itemCount: _habits.length,
                  itemBuilder: (context, idx) {
                    final h = _habits[idx];
                    final bgAsset =
                        habitBackgrounds[idx % habitBackgrounds.length];

                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 8.0,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          image: DecorationImage(
                            image: AssetImage(bgAsset),
                            fit: BoxFit.cover,
                            opacity: 0.3,
                            colorFilter: ColorFilter.mode(
                              Colors.black.withOpacity(0.4),
                              BlendMode.darken,
                            ),
                          ),
                          color:
                              h.todayDone
                                  ? Colors.green.shade100.withOpacity(0.7)
                                  : theme.colorScheme.secondary.withOpacity(
                                    0.5,
                                  ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color:
                                h.todayDone
                                    ? Colors.green.shade700
                                    : theme.colorScheme.primary,
                            width: 2,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 16,
                          ),
                          title: Text(
                            h.title,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: Colors.black,
                              decoration:
                                  h.todayDone
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                            ),
                          ),
                          subtitle: Text(
                            h.todayDone
                                ? 'Completed Today! Streak: ${h.streak} 🔥'
                                : 'Current Streak: ${h.streak}',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              color: Colors.black54,
                            ),
                          ),
                          leading: Checkbox(
                            value: h.todayDone,
                            onChanged: (_) => _toggleDone(h),
                            activeColor: Colors.green.shade700,
                            checkColor: Colors.white,
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete,
                              color: Colors.redAccent,
                            ),
                            onPressed: () => _deleteHabit(h),
                          ),
                        ),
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
                label: const Text('Add New Habit'),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (ctx) {
                      String newHabit = '';
                      return AlertDialog(
                        title: const Text('New Habit'),
                        content: TextField(
                          decoration: const InputDecoration(
                            hintText: 'Habit name (e.g., Meditate 10 mins)',
                          ),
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

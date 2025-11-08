// lib/screens/journal_page.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data_models.dart';

// ----------------------------- Journal Page -----------------------------
class JournalPage extends StatefulWidget {
  const JournalPage({super.key});

  @override
  _JournalPageState createState() => _JournalPageState();
}

class _JournalPageState extends State<JournalPage> {
  List<JournalEntry> _entries = [];
  final TextEditingController _controller = TextEditingController();

  // Basic sentiment dictionary (for quick local polarity check)
  final Map<String, int> sentimentDictionary = const {
    'happy': 2,
    'love': 2,
    'joy': 2,
    'great': 1,
    'good': 1,
    'calm': 1,
    'peace': 1,
    'excited': 1,
    'stress': -2,
    'anxiety': -2,
    'sad': -2,
    'bad': -1,
    'tired': -1,
    'frustrated': -1,
    'angry': -2,
  };

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  // --- Simple Local Sentiment Analysis ---
  double _calculateSimpleSentiment(String text) {
    if (text.isEmpty) return 0.0;
    final lowerCaseText = text.toLowerCase();
    final words = lowerCaseText.split(RegExp(r'\W+'));
    int totalScore = 0;
    int wordCount = 0;

    for (final word in words) {
      if (word.isNotEmpty) {
        totalScore += sentimentDictionary[word] ?? 0;
        wordCount++;
      }
    }

    if (wordCount == 0) return 0.0;
    return totalScore / wordCount;
  }

  // --- Load Entries from Firestore + Local Storage ---
  Future<void> _loadEntries() async {
    final local = await Storage.loadJournal();
    if (mounted) setState(() => _entries = local);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final snapshot =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('journal') // ✅ Corrected collection name
                .orderBy('timestamp', descending: true)
                .get();

        final cloudEntries =
            snapshot.docs.map((d) => JournalEntry.fromJson(d.data())).toList();

        if (cloudEntries.isNotEmpty) {
          if (mounted) setState(() => _entries = cloudEntries);
          await Storage.saveJournal(cloudEntries);
        }
      } catch (e) {
        debugPrint("❌ Error loading journal from Firestore: $e");
      }
    }
  }

  // --- Add New Journal Entry ---
  Future<void> _addEntry(String text) async {
    if (text.trim().isEmpty) return;

    final sentimentScore = _calculateSimpleSentiment(text);
    final tempId = DateTime.now().millisecondsSinceEpoch.toString();

    final entry = JournalEntry(id: tempId, time: DateTime.now(), text: text);

    _entries.insert(0, entry);
    await Storage.saveJournal(_entries);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final docRef = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('journal') // ✅ fixed name
            .add({
              'text': text,
              'time': entry.time.toIso8601String(),
              'sentiment_score': sentimentScore,
              'id': entry.id,
              'timestamp': FieldValue.serverTimestamp(),
            });

        final newEntry = JournalEntry(
          id: docRef.id,
          time: entry.time,
          text: entry.text,
        );

        _entries[_entries.indexWhere((e) => e.id == tempId)] = newEntry;
        await docRef.update({'id': docRef.id});
        await Storage.saveJournal(_entries);

        debugPrint("✅ Journal entry saved for user ${user.uid}");
      } catch (e) {
        debugPrint("❌ Error saving entry: $e");
      }
    }

    if (mounted) setState(() => _controller.clear());
  }

  // --- Delete Journal Entry ---
  Future<void> _deleteEntry(JournalEntry entry) async {
    _entries.removeWhere((e) => e.id == entry.id);
    await Storage.saveJournal(_entries);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('journal')
            .doc(entry.id)
            .delete();

        debugPrint("🗑️ Deleted journal entry ${entry.id}");
      } catch (e) {
        debugPrint("❌ Error deleting entry: $e");
      }
    }

    if (mounted) setState(() {});
  }

  // --- UI Build ---
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'Journal',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
          automaticallyImplyLeading: false,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(
                  hintText: 'Write something about your day...',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.send),
                    onPressed: () {
                      if (_controller.text.trim().isNotEmpty) {
                        _addEntry(_controller.text.trim());
                      }
                    },
                  ),
                  border: const OutlineInputBorder(),
                ),
                minLines: 1,
                maxLines: 4,
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadEntries,
                child: ListView.builder(
                  itemCount: _entries.length,
                  itemBuilder: (context, idx) {
                    final e = _entries[idx];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        title: Text(
                          e.text,
                          style: const TextStyle(fontSize: 16),
                        ),
                        subtitle: Text(
                          e.time.toLocal().toString().split('.')[0],
                          style: const TextStyle(fontSize: 13),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteEntry(e),
                        ),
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

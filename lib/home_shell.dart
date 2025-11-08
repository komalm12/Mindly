// lib/home_shell.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
// CORRECT IMPORTS: Pointing to the new 'screens' subdirectory
import 'screens/dashboard_page.dart';
import 'screens/mood_tracker_page.dart';
import 'screens/journal_page.dart';
import 'screens/habits_page.dart';
import 'screens/audio_therapy_page.dart'; // Corrected from audio_therapy_page.dart based on previous context
import 'screens/breathing_exercise_page.dart';

// 💡 IMPORTANT: Import main.dart to access 'allTechniques' and 'BreathingTechnique'
import '../main.dart'; 


// ----------------------------- Home Shell -----------------------------
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  // 💡 FIX: Replaced 'BreathingExercisePage' with 'BreathingTechniqueSelectionPage'
  final List<Widget> _pages = [
    const DashboardPage(),
    const MoodTrackerPage(),
    const JournalPage(),
    const HabitsPage(),
    const AudioTherapyPage(), // Assuming this is now correctly named AudioTherapyPage from audio_page.dart
    const BreathingTechniqueSelectionPage(), // This will handle listing and navigating to the BreathingExercisePage
  ];

  void _onTap(int idx) => setState(() => _selectedIndex = idx);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mindly'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onTap,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.mood), label: 'Mood'),
          BottomNavigationBarItem(icon: Icon(Icons.book), label: 'Journal'),
          BottomNavigationBarItem(
            icon: Icon(Icons.check_circle),
            label: 'Habits',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.audiotrack), label: 'Audio'),
          BottomNavigationBarItem(icon: Icon(Icons.air), label: 'Breathing'),
        ],
      ),
    );
  }
}

// 💡 NEW CLASS: This page is responsible for listing available breathing techniques
// and navigating to the BreathingExercisePage when one is selected.
// lib/home_shell.dart (Only the bottom new classes are shown here)

// ... (Existing HomeShell code) ...

// 💡 UPDATED: Making this page Stateful to track the selected background music
class BreathingTechniqueSelectionPage extends StatefulWidget {
  const BreathingTechniqueSelectionPage({super.key});

  @override
  State<BreathingTechniqueSelectionPage> createState() => _BreathingTechniqueSelectionPageState();
}

class _BreathingTechniqueSelectionPageState extends State<BreathingTechniqueSelectionPage> {
  // Default to silence
  BackgroundAudio _selectedBackgroundAudio = allBackgroundAudios.first; 

  // Function to show the modal for selecting background music
  void _showAudioSelectionModal() {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          height: 300,
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select Background Music', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  itemCount: allBackgroundAudios.length,
                  itemBuilder: (context, index) {
                    final audio = allBackgroundAudios[index];
                    final isSelected = audio.id == _selectedBackgroundAudio.id;

                    return ListTile(
                      title: Text(audio.title),
                      leading: Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                      onTap: () {
                        setState(() {
                          _selectedBackgroundAudio = audio;
                        });
                        Navigator.pop(context); // Close the modal
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose a Breathing Technique'),
        centerTitle: true,
        actions: [
          // 💡 NEW: Button to choose background music
          TextButton.icon(
            onPressed: _showAudioSelectionModal,
            icon: const Icon(Icons.music_note),
            label: Text(_selectedBackgroundAudio.title, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView.builder(
        itemCount: allTechniques.length,
        itemBuilder: (context, index) {
          final technique = allTechniques[index];
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: Icon(Icons.fitness_center, color: Theme.of(context).colorScheme.primary),
              title: Text(
                technique.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Background: ${_selectedBackgroundAudio.title}', // Show current selection
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Icon(Icons.play_circle_fill, color: Theme.of(context).colorScheme.secondary, size: 30),
              onTap: () {
                // 💡 CRUCIAL: Pass BOTH the technique AND the selected audio path
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (ctx) => BreathingExercisePage(
                      technique: technique,
                      backgroundAudioPath: _selectedBackgroundAudio.path, // <--- PASSED HERE
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
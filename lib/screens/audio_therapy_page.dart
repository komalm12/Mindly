import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
// Note: Assuming main.dart is accessible for theme/data if necessary
import '../main.dart'; 

class AudioTherapyPage extends StatefulWidget {
  const AudioTherapyPage({super.key});

  @override
  State<AudioTherapyPage> createState() => _AudioTherapyPageState();
}

class _AudioTherapyPageState extends State<AudioTherapyPage> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool isPlaying = false;
  String? currentAudio;

  // State variables for filtering/navigation
  String _selectedCategory = 'All'; 
  int _selectedDuration = 0; 
  String _activeCategoryView = 'All';
  
  // 💡 REMOVED: categoryImages map is no longer needed

  // Audio data
  final List<Map<String, dynamic>> audios = const [
    {
      'title': 'Peaceful Meditation',
      'path': 'assets/audios/meditation-spiritual-music-330169.mp3',
      'category': 'Beginner',
      'duration': 10,
      'series': 'Daily Calm',
    },
    {
      'title': 'Quick Office Reset',
      'path': 'assets/audios/meditation-yoga-409201.mp3',
      'category': 'Focus',
      'duration': 5,
      'series': 'Work Stress',
    },
    {
      'title': 'Omkar Chanting',
      'path': 'assets/audios/bhajan1.mp3',
      'category': 'Calm Corner',
      'duration': 20,
      'series': 'Sleep Series (Day 1)',
    },
    {
      'title': 'Forest Soundscape',
      'path': "assets/audios/forest-ambience-296528.mp3",
      'category': 'Soundscape',
      'duration': 60,
      'series': 'Nature Sounds',
    },
    {
      'title': 'Focused Deep Breath',
      'path': 'assets/audios/deep-breath-247459.mp3',
      'category': 'Focus',
      'duration': 7,
      'series': 'Work Stress',
    },
    {
      'title': 'Cloud Watching Story',
      'path': 'assets/audios/sleep_story_1.mp3',
      'category': 'Sleep',
      'duration': 15,
      'series': 'Sleep Series (Day 2)',
    },
    {
      'title': 'Cracking Fireplace',
      'path': 'assets/audios/fireplace-17909.mp3',
      'category': 'Soundscape',
      'duration': 30,
      'series': 'Soundscapes',
    },
    {
      'title': 'Mindful Body Scan',
      'path': 'assets/audios/rainy-day-in-town-with-birds-singing-194011.mp3',
      'category': 'Beginner', 
      'duration': 8,
      'series': 'Daily Calm',
    },
    // 💡 NEW: Calm Corner Audio Tracks
    {
      'title': 'Gayatri Mantra',
      'path': 'assets/audios/free-soul-divine-gayatri-mantra-with-om-chant-399098.mp3', // Placeholder, ensure file exists
      'category': 'Calm Corner', 
      'duration': 12,
      'series': 'Inner Peace',
    },
    {
      'title': 'Divine Harmony',
      'path': 'assets/audios/hare-krishna-music-meditation-400788.mp3', // Placeholder, ensure file exists
      'category': 'Calm Corner', 
      'duration': 18,
      'series': 'Inner Peace',
    },
    {
      'title': 'Krishna Bliss',
      'path': 'assets/audios/hare-krishna-relaxing-theme-4-114482.mp3', // Placeholder, ensure file exists
      'category': 'Calm Corner', 
      'duration': 18,
      'series': 'Inner Peace',
    },
    {
      'title': 'Krishna Mantra Reverb',
      'path': 'assets/audios/krishna-mantra-reverb-chorus-looped-413757.mp3', // Placeholder, ensure file exists
      'category': 'Calm Corner', 
      'duration': 18,
      'series': 'Inner Peace',
    },
  ];

  // ------------------------- GETTERS -------------------------
  
  List<Map<String, dynamic>> get _filteredAudios {
    if (_activeCategoryView != 'All') {
      final categoryTracks = audios.where((audio) => audio['category'] == _activeCategoryView).toList();
      
      return categoryTracks.where((audio) {
          final matchesDuration = _selectedDuration == 0 || (audio['duration'] as int) <= _selectedDuration;
          return matchesDuration;
      }).toList();

    }
    return audios;
  }

  // Helper to get Icon for Category
  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Sleep': return Icons.bedtime;
      case 'Focus': return Icons.lightbulb_outline;
      case 'Beginner': return Icons.school_outlined;
      case 'Soundscape': return Icons.nature_people_outlined;
      case 'Calm Corner': return Icons.spa_outlined; // 💡 NEW: Icon for Calm Corner
      default: return Icons.audiotrack;
    }
  }

  // ------------------------- CORE LOGIC -------------------------

  Future<void> playAudio(String fullPath) async {
    if (!mounted) return;

    final assetPath = fullPath.replaceFirst('assets/', ''); 

    if (currentAudio == fullPath && isPlaying) {
      await _audioPlayer.pause();
      setState(() => isPlaying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Audio Paused.'), duration: Duration(milliseconds: 1000)),
      );
    } else {
      await _audioPlayer.stop();
      await _audioPlayer.play(AssetSource(assetPath)); 
      setState(() {
        currentAudio = fullPath;
        isPlaying = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Starting Session...'), duration: Duration(milliseconds: 1000)),
      );
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  // ------------------------- WIDGET BUILDERS -------------------------

  // 1. STICKY NOW PLAYING BAR (Unchanged)
  Widget _buildNowPlayingBar(BuildContext context) {
    if (currentAudio == null) return const SizedBox.shrink();
    
    final sourceAudios = audios.isEmpty ? _filteredAudios : audios;
    
    final currentTrack = sourceAudios.firstWhere(
      (a) => a['path'] == currentAudio,
      orElse: () => {'title': 'Unknown', 'category': 'Unknown', 'duration': 0, 'series': 'Unknown'},
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withOpacity(0.9),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 5),
        ],
      ),
      child: Row(
        children: [
          Icon(_getCategoryIcon(currentTrack['category'] as String), color: Colors.white, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Now Playing: ${currentTrack['title']}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${currentTrack['duration']} min • ${currentTrack['series']}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
              color: Colors.white,
              size: 36,
            ),
            onPressed: () => playAudio(currentAudio!),
          ),
        ],
      ),
    );
  }

  // 2. VISUALLY IMPRESSIVE TRACK CARD (Unchanged)
  Widget _buildAudioTrackCard(BuildContext context, Map<String, dynamic> audio) {
    final isCurrent = currentAudio == audio['path'];

    return InkWell( 
      onTap: () => playAudio(audio['path']!),
      borderRadius: BorderRadius.circular(16),
      
      child: Container(
        decoration: BoxDecoration(
          color: isCurrent
              ? Theme.of(context).colorScheme.tertiary.withOpacity(0.4)
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: isCurrent ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2) : null,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8), 
        padding: const EdgeInsets.all(12.0),
        
        child: Row(
          children: [
            Icon(
              _getCategoryIcon(audio['category'] as String),
              size: 24,
              color: isCurrent ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
            const SizedBox(width: 16),
            
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    audio['title']!,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    '${audio['series'] ?? audio['category']} • ${audio['duration']} min',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            ),
            
            Icon(
              isCurrent && isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
              size: 36,
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  // 3. UPDATED CATEGORY GRID VIEW (Unchanged from last request, but now includes 'Calm Corner')
  Widget _buildCategoryGrid(BuildContext context) {
    final sourceAudios = _filteredAudios; 
    final uniqueCategories = sourceAudios.map((a) => a['category'] as String).toSet().toList();
    
    final cardWidth = (MediaQuery.of(context).size.width / 2) - 24; 

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Wrap( 
        spacing: 16.0,
        runSpacing: 16.0,
        alignment: WrapAlignment.center,
        children: uniqueCategories.map((category) {
          final trackCount = sourceAudios.where((a) => a['category'] == category).length;
          
          return SizedBox(
            width: cardWidth, 
            child: InkWell(
              onTap: () {
                setState(() {
                  _activeCategoryView = category; 
                });
              },
              
              child: Card(
                elevation: 5, 
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Container( 
                  height: 150, 
                  // Set background color for solid card
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary, 
                    borderRadius: BorderRadius.circular(16), 
                  ),
                  
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end, 
                      children: [
                        Icon(_getCategoryIcon(category), size: 30, color: Colors.white), 
                        const SizedBox(height: 5),
                        Text(
                          category,
                          style: const TextStyle(
                              fontSize: 18, 
                              fontWeight: FontWeight.bold,
                              color: Colors.white, 
                          ),
                        ),
                        Text(
                          '$trackCount tracks',
                          style: const TextStyle(
                              fontSize: 14, 
                              color: Colors.white70, 
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ------------------------- BUILD METHOD -------------------------

  @override
  Widget build(BuildContext context) {
    final isCategoryView = _activeCategoryView == 'All';

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          isCategoryView ? 'Audio Library' : _activeCategoryView,
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        automaticallyImplyLeading: false, 
        leading: isCategoryView ? null : IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            setState(() {
              _activeCategoryView = 'All'; 
            });
          },
        ),
      ),
      
      body: isCategoryView
          ? _buildCategoryGrid(context)
          : Column(
              children: [
                // DURATION FILTER BAR 
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...[0, 5, 10, 20].map((duration) {
                          final label = duration == 0 ? 'Any Time' : '< ${duration} min';
                          final isSelected = _selectedDuration == duration;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ActionChip(
                              label: Text(label),
                              backgroundColor: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.8) : Theme.of(context).colorScheme.surfaceVariant,
                              labelStyle: TextStyle(color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface),
                              onPressed: () {
                                setState(() => _selectedDuration = duration);
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                // DETAILED TRACK LIST
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredAudios.length,
                    itemBuilder: (context, index) {
                      final audio = _filteredAudios[index];
                      return _buildAudioTrackCard(context, audio);
                    },
                  ),
                ),
              ],
            ),
      
      // STICKY NOW PLAYING BAR
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildNowPlayingBar(context),
        ],
      ),
    );
  }
}
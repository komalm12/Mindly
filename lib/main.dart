import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_page.dart';
import 'assessment_page.dart';
import 'home_shell.dart';
import 'package:google_fonts/google_fonts.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

// ----------------------------- MyApp -----------------------------
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const Color primaryMint = Color(0xFFC4CBF2);
  static const Color secondaryBerry = Color(0xFFD8BFD8);
  static const Color tertiaryPink = Color(0xFFFDE9F5);
  static const Color highContrastDark = Color(0xFF1E1E1E);
  static const Color accentLavender = Color(0xFFA199E3);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Mindly',
      theme: ThemeData(
        useMaterial3: true,

        colorScheme: const ColorScheme.light(
          primary: accentLavender,
          secondary: secondaryBerry,
          tertiary: primaryMint,
          surface: tertiaryPink,
          onSurface: highContrastDark,
          background: tertiaryPink,
          onBackground: highContrastDark,
        ),

        fontFamily: GoogleFonts.poppins().fontFamily,

        // --- Card Styling  ---
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          shadowColor: primaryMint.withOpacity(0.4),
        ),

        // --- App Bar ---
        appBarTheme: const AppBarTheme(
          backgroundColor: tertiaryPink,
          foregroundColor: highContrastDark,
          elevation: 0,
        ),

        // --- Bottom Nav (Darker Icons/Text) ---
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: tertiaryPink,
          selectedItemColor: accentLavender,
          unselectedItemColor: highContrastDark,
          elevation: 8,
          selectedLabelStyle: TextStyle(fontWeight: FontWeight.bold),
        ),

        // --- Elevated Button (Clean and Vibrant) ---
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: accentLavender,
            foregroundColor: Colors.white,
            elevation: 8,
            shadowColor: accentLavender.withOpacity(0.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),

        // --- Input Decoration (Cleaner/Modern) ---
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withOpacity(0.8),
          labelStyle: TextStyle(color: highContrastDark),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: accentLavender, width: 2),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: primaryMint, width: 1),
          ),
        ),
      ),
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

// ----------------------------- Home Page (Assessment Check) -----------------------------
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const AuthPage();
    }

    // FutureBuilder to check user document for assessment status
    return FutureBuilder<DocumentSnapshot>(
      future:
          FirebaseFirestore.instance.collection('users').doc(user.uid).get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data?.data() as Map<String, dynamic>?;
        final bool hasCompleted = data?['hasCompletedAssessment'] ?? false;

        if (!hasCompleted) {
          // New user or has not completed assessment
          return const AssessmentPage();
        } else {
          // Existing user who has completed the assessment
          return const HomeShell();
        }
      },
    );
  }
}

// ----------------------------- Breathing Models -----------------------------

class BreathingTechnique {
  final String id;
  final String title;
  final String description;
  final int inhaleDuration;
  final int holdDuration;
  final int exhaleDuration;

  const BreathingTechnique({
    required this.id,
    required this.title,
    required this.description,
    this.inhaleDuration = 4,
    this.holdDuration = 0,
    this.exhaleDuration = 4,
  });
}

class BackgroundAudio {
  final String id;
  final String title;
  final String path;

  const BackgroundAudio({
    required this.id,
    required this.title,
    required this.path,
  });
}

const List<BackgroundAudio> allBackgroundAudios = [
  BackgroundAudio(
    id: 'silence',
    title: 'Silence (No Music)',
    path: '', // Empty path indicates no music
  ),
  BackgroundAudio(
    id: 'spiritual',
    title: 'Deep Breath',
    path: 'assets/audios/deep-breath-247459.mp3', // Make sure this file exists
  ),
  BackgroundAudio(
    id: 'rain',
    title: 'Gentle Rain',
    path:
        'assets/audios/rainy-day-in-town-with-birds-singing-194011.mp3', // Reusing an existing soundscape
  ),
  BackgroundAudio(
    id: 'piano',
    title: 'Soothing Piano',
    path:
        'assets/audios/meditation-spiritual-music-330169.mp3', // Reusing an existing track
  ),
];

const List<BreathingTechnique> allTechniques = [
  // 1. Box Breathing (Standard)
  BreathingTechnique(
    id: 'box',
    title: 'Box Breathing (Calm)',
    description: 'A technique for stress reduction and balance.',
    inhaleDuration: 4,
    holdDuration: 4,
    exhaleDuration: 4,
  ),
  // 2. 4-7-8 Technique (Relaxation/Sleep)
  BreathingTechnique(
    id: 'sleep',
    title: '4-7-8 (Sleep Focus)',
    description: 'Deep relaxation to help ease anxiety and promote sleep.',
    inhaleDuration: 4,
    holdDuration: 7,
    exhaleDuration: 8,
  ),
  // 3. Coherent Breathing (Focus)
  BreathingTechnique(
    id: 'coherent',
    title: 'Coherent Breathing (Focus)',
    description: 'Equal inhale/exhale to achieve heart rate coherence.',
    inhaleDuration: 5,
    holdDuration: 0,
    exhaleDuration: 5,
  ),
];

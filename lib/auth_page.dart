// lib/auth_page.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart'; // Added for modern styling
import 'home_shell.dart'; // CRITICAL: Import HomeShell for navigation after successful login

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  // --- STATE AND CONTROLLERS ---
  final _formKey = GlobalKey<FormState>(); // For proper form validation
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  bool _isLogin = true;
  bool _loading = false;
  bool _obscurePassword = true;

  // --- FIRESTORE INITIALIZATION AND VERIFICATION LOGIC ---

  // ✅ Initialize Firestore collections for new users
  Future<void> _initializeUserCollections(
    String uid,
    String name,
    String email,
  ) async {
    final firestore = FirebaseFirestore.instance;

    // --- Create main user doc ---
    await firestore.collection('users').doc(uid).set({
      'name': name,
      'email': email,
      'createdAt': FieldValue.serverTimestamp(),
      'hasCompletedAssessment': false,
    });

    // --- Create required subcollections ---
    await firestore.collection('users').doc(uid).collection('journal').add({
      'text': 'Welcome Journal 🌿',
      'time': FieldValue.serverTimestamp(),
      'sentiment': 'neutral',
      'advice': 'Start journaling to reflect your thoughts.',
    });

    await firestore
        .collection('users')
        .doc(uid)
        .collection('mood_history')
        .add({
          'mood_value': 2,
          'mood_note': 'Feeling okay!',
          'timestamp': FieldValue.serverTimestamp(),
        });

    await firestore.collection('users').doc(uid).collection('assessments').add({
      'score': 0,
      'time': FieldValue.serverTimestamp(),
    });

    await firestore.collection('users').doc(uid).collection('habits').add({
      'habit': 'Daily Reflection',
      'completed': false,
      'streak': 0,
      'date': FieldValue.serverTimestamp(),
    });

    await firestore
        .collection('users')
        .doc(uid)
        .collection('suggestions')
        .doc('welcome')
        .set({
          'tip': 'Stay mindful and positive 🌼',
          'timestamp': FieldValue.serverTimestamp(),
        });
  }

  // ✅ Ensure existing users also have required subcollections
  Future<void> _verifyAndCreateCollectionsIfMissing(String uid) async {
    final firestore = FirebaseFirestore.instance;
    final requiredCollections = [
      'assessments',
      'habits',
      'journal',
      'mood_history',
      'suggestions',
    ];

    for (final col in requiredCollections) {
      final snapshot =
          await firestore
              .collection('users')
              .doc(uid)
              .collection(col)
              .limit(1)
              .get();

      if (snapshot.docs.isEmpty) {
        // Create a default document if missing
        switch (col) {
          case 'journal':
            await firestore
                .collection('users')
                .doc(uid)
                .collection('journal')
                .add({
                  'text': 'Auto-created Journal ✨',
                  'time': FieldValue.serverTimestamp(),
                  'sentiment': 'neutral',
                  'advice': 'Write your thoughts here.',
                });
            break;

          case 'mood_history':
            await firestore
                .collection('users')
                .doc(uid)
                .collection('mood_history')
                .add({
                  'mood_value': 2,
                  'mood_note': 'Feeling balanced.',
                  'timestamp': FieldValue.serverTimestamp(),
                });
            break;

          case 'assessments':
            await firestore
                .collection('users')
                .doc(uid)
                .collection('assessments')
                .add({'score': 0, 'time': FieldValue.serverTimestamp()});
            break;

          case 'habits':
            await firestore
                .collection('users')
                .doc(uid)
                .collection('habits')
                .add({
                  'habit': 'Daily Reflection',
                  'completed': false,
                  'streak': 0,
                  'date': FieldValue.serverTimestamp(),
                });
            break;

          case 'suggestions':
            await firestore
                .collection('users')
                .doc(uid)
                .collection('suggestions')
                .doc('welcome')
                .set({
                  'tip': 'Stay mindful and positive 🌼',
                  'timestamp': FieldValue.serverTimestamp(),
                });
            break;
        }
      }
    }
  }

  // --- SUBMISSION LOGIC ---

  Future<void> _submit() async {
    // 1. Validation Check: Only runs validation if we are signing up or if the form is present.
    if (_formKey.currentState != null && !_formKey.currentState!.validate()) {
      return;
    }

    if (!mounted) return;
    setState(() => _loading = true);

    try {
      if (_isLogin) {
        // --- LOGIN EXISTING USER ---
        final userCredential = await FirebaseAuth.instance
            .signInWithEmailAndPassword(
              email: _emailController.text.trim(),
              password: _passwordController.text.trim(),
            );

        final uid = userCredential.user!.uid;

        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'email': _emailController.text.trim(),
          'lastLogin': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        // Ensure all subcollections exist
        await _verifyAndCreateCollectionsIfMissing(uid);

        // --- Navigation after successful LOGIN ---
        if (mounted) {
          // Replaces AuthPage with the HomeShell
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => const HomeShell()),
          );
        }
      } else {
        // --- REGISTER NEW USER ---
        final userCredential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: _emailController.text.trim(),
              password: _passwordController.text.trim(),
            );

        final uid = userCredential.user!.uid;
        final name = _nameController.text.trim();
        final email = _emailController.text.trim();

        // Initialize Firestore user data + subcollections
        await _initializeUserCollections(uid, name, email);

        // 1. Log out the newly created user (security best practice)
        await FirebaseAuth.instance.signOut();

        // 2. Display success and switch to login form
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Account created successfully! Please log in 🌟'),
              backgroundColor: Colors.teal,
              duration: Duration(seconds: 4),
            ),
          );
          setState(() {
            _isLogin = true; // Switch UI to login form
            _emailController.clear();
            _passwordController.clear();
            _nameController.clear();
          });
        }
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message ?? 'Authentication error'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // --- LIFECYCLE ---

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  // --- UI BUILD ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          // Using your provided gradient
          gradient: LinearGradient(
            colors: [Color(0xFFB2FEFA), Color(0xFF0ED2F7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          // Using one of your background images for the placeholder
          image: DecorationImage(
            image: AssetImage(
              'assets/images/forest_bg.jpg',
            ), // Using forest_bg as an example
            fit: BoxFit.cover,
            opacity: 0.15,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              elevation: 10,
              color: Colors.white.withOpacity(0.9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  // Wrapped Column with Form
                  key: _formKey, // Assign _formKey
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.self_improvement,
                        color: Colors.teal.shade700,
                        size: 70,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _isLogin
                            ? 'Welcome Back 🧘'
                            : 'Join Your Mindful Journey 🌿',
                        style: GoogleFonts.poppins(
                          // Using Poppins for modern look
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF00796B), // Dark text color
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),

                      // Name (only visible for signup) - Uses TextFormField with validator
                      if (!_isLogin)
                        TextFormField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.person_outline),
                            labelText: 'Name',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter your name.';
                            }
                            return null;
                          },
                        ),
                      if (!_isLogin) const SizedBox(height: 12),

                      // Email - Uses TextFormField with validator
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.email_outlined),
                          labelText: 'Email',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              !value.contains('@') ||
                              value.trim().isEmpty) {
                            return 'Please enter a valid email address.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      // Password - Uses TextFormField with validator
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.lock_outline),
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty ||
                              value.length < 6) {
                            return 'Password must be at least 6 characters.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Submit Button
                      _loading
                          ? const CircularProgressIndicator()
                          : SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF00ACC1),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 6,
                                shadowColor: Colors.tealAccent.withOpacity(0.4),
                              ),
                              onPressed: _submit,
                              child: Text(
                                _isLogin ? 'Login' : 'Sign Up',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      const SizedBox(height: 12),

                      TextButton(
                        onPressed: () => setState(() => _isLogin = !_isLogin),
                        child: Text(
                          _isLogin
                              ? "Don't have an account? Sign up"
                              : "Already have an account? Log in",
                          style: const TextStyle(
                            color: Color(0xFF00796B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

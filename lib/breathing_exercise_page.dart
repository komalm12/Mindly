import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';

class BreathingExercisePage extends StatefulWidget {
  const BreathingExercisePage({super.key});

  @override
  State<BreathingExercisePage> createState() => _BreathingExercisePageState();
}

class _BreathingExercisePageState extends State<BreathingExercisePage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late FlutterTts _tts;
  String _phase = "Get Ready...";
  int _cycle = 0;

  @override
  void initState() {
    super.initState();
    _tts = FlutterTts();
    _tts.setSpeechRate(0.5);
    _tts.setVolume(1.0);
    _tts.setPitch(1.0);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    Future.delayed(const Duration(seconds: 2), startBreathing);
  }

  Future<void> speak(String text) async {
    await _tts.stop();
    await _tts.speak(text);
  }

  void startBreathing() {
    Timer.periodic(const Duration(seconds: 12), (timer) async {
      _cycle++;
      if (!mounted) timer.cancel();

      setState(() => _phase = "Breathe In");
      await speak("Breathe in");
      _controller.forward(from: 0);

      await Future.delayed(const Duration(seconds: 4));
      setState(() => _phase = "Hold");
      await speak("Hold");
      await Future.delayed(const Duration(seconds: 4));

      setState(() => _phase = "Breathe Out");
      await speak("Breathe out");
      _controller.reverse(from: 1);

      await Future.delayed(const Duration(seconds: 4));

      if (_cycle >= 5) {
        timer.cancel();
        setState(() => _phase = "Well Done!");
        await speak("Well done! You completed your breathing session.");
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Breathing Exercise")),
      backgroundColor: Colors.lightBlue.shade50,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                double size = 100 + (_controller.value * 100);
                return Container(
                  width: size,
                  height: size,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blueAccent,
                  ),
                );
              },
            ),
            const SizedBox(height: 40),
            Text(
              _phase,
              style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.blueAccent),
            ),
          ],
        ),
      ),
    );
  }
}

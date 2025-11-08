// lib/screens/mood_tracker_page.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';

// ----------------------------- Mood Tracker -----------------------------
class MoodTrackerPage extends StatefulWidget {
  const MoodTrackerPage({Key? key}) : super(key: key);

  @override
  _MoodTrackerPageState createState() => _MoodTrackerPageState();
}

class _MoodTrackerPageState extends State<MoodTrackerPage> {
  int _selected = 2; // Default mood: Neutral (value 2)
  final TextEditingController _noteController = TextEditingController();

  // Mood to label mapping (Y-axis labels)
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

  // Mood color for chart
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

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Mood saved successfully!")),
        );
      }

      _noteController.clear();
      setState(() {}); // Refresh UI
    }
  }

  Future<List<Map<String, dynamic>>> fetchMoodHistory() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    final snapshot =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('mood_history')
            .orderBy('timestamp', descending: true)
            .limit(7) // Displaying last 7 entries
            .get();

    return snapshot.docs.map((doc) => doc.data()).toList();
  }

  // ----------------------------- Mood Chart Widget -----------------------------
  Widget _buildMoodChart(
    BuildContext context,
    List<Map<String, dynamic>> moods,
  ) {
    if (moods.isEmpty) return const Text('No mood data yet.');

    // Reverse the list so the oldest entry is at index 0 for the chart's X-axis
    final chartData = moods.reversed.toList();

    final spots = List.generate(chartData.length, (index) {
      final mood = chartData[index];
      final moodValue = mood['mood_value'] ?? 2;
      return FlSpot(index.toDouble(), moodValue.toDouble());
    });

    return SizedBox(
      height: 250,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (chartData.length - 1).toDouble(),
          minY: 0,
          maxY: 4,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: true,
            getDrawingHorizontalLine:
                (value) => FlLine(color: Colors.grey.shade300, strokeWidth: 1),
            getDrawingVerticalLine:
                (value) => FlLine(color: Colors.grey.shade300, strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index >= 0 && index < chartData.length) {
                    final date = chartData[index]['timestamp']?.toDate();
                    // FIX: Returning Text directly for compatibility
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        "${date?.day}/${date?.month}",
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  }
                  return const Text('');
                },
                reservedSize: 30,
                interval: 1, // Show every date
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  // FIX: Returning Text directly for compatibility
                  return Padding(
                    padding: const EdgeInsets.only(right: 4.0),
                    child: Text(
                      _getMoodLabel(value.toInt()),
                      style: const TextStyle(fontSize: 10),
                    ),
                  );
                },
                reservedSize: 40,
                interval: 1, // Show every mood label
              ),
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border.all(color: Colors.grey),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: Theme.of(context).colorScheme.primary,
              barWidth: 3,
              dotData: FlDotData(show: true),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Mood Tracker',
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        automaticallyImplyLeading: false,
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
                ),

                const SizedBox(height: 30),

                // Mood Chart Section
                const Text(
                  "Mood Trend (Last 7 Days)",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const CircularProgressIndicator()
                else
                  _buildMoodChart(context, moods),

                const SizedBox(height: 30),

                // Mood History List
                const Text(
                  "Mood History",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                if (moods.isEmpty)
                  const Text("No mood history yet.")
                else
                  Column(
                    children:
                        moods.map((m) {
                          final date = m['timestamp']?.toDate();
                          final formattedDate =
                              date != null
                                  ? "${date.toLocal().toString().split('.')[0]}"
                                  : "Unknown Date";
                          return Card(
                            elevation: 2,
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: ListTile(
                              leading: Icon(
                                Icons.mood,
                                color: _getMoodColor(m['mood_value'] ?? 2),
                              ),
                              title: Text(
                                "Mood: ${_getMoodLabel(m['mood_value'] ?? 2)}",
                              ),
                              subtitle: Text(
                                "${m['mood_note'] ?? 'No note'}\nDate: $formattedDate",
                              ),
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

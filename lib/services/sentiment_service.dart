import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

class SentimentService {
  static const String baseUrl = "http://10.205.30.208:5000";

  static Future<Map<String, dynamic>> analyzeUser() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception("No user is currently logged in.");
      }

      final url = Uri.parse("$baseUrl/analyze");
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"user_id": user.uid}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("✅ Sentiment analysis complete: $data");
        return data;
      } else {
        print("⚠️ Failed to analyze sentiment: ${response.body}");
        throw Exception(
          "Failed with status code ${response.statusCode}: ${response.body}",
        );
      }
    } catch (e) {
      print("❌ Error in SentimentService.analyzeUser: $e");
      rethrow;
    }
  }
}

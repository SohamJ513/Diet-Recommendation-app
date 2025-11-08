import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

class ApiService {
  static const String baseUrl = "http://127.0.0.1:8000";
  final Map<String, String> _defaultHeaders = {
    "Content-Type": "application/json",
    "Accept": "application/json",
  };

  // Token Management
  Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
  }

  // Authentication
  Future<String?> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/token"),
        headers: {"Content-Type": "application/x-www-form-urlencoded"},
        body: {
          "username": username,
          "password": password,
        },
      );

      if (response.statusCode == 200) {
        final token = jsonDecode(response.body)['access_token'];
        if (token != null) {
          await saveToken(token);
          return token;
        }
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('Login error: $e');
      return null;
    }
  }

  Future<bool> signup(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/signup"),
        headers: _defaultHeaders,
        body: jsonEncode({
          "username": username,
          "password": password,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      if (kDebugMode) print('Signup error: $e');
      return false;
    }
  }

  // Meal Planning
  Future<List<Map<String, dynamic>>> generateMealPlan({
    required String token,
    required int days,
    required int mealsPerDay,
    required int age,
    required double weight,
    required double height,
    required String activityStatus,
    required List<String> medicalConditions,
  }) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/generate_meal_plan"),
        headers: {
          ..._defaultHeaders,
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "days": days,
          "meals_per_day": mealsPerDay,
          "user_input": {
            "age": age,
            "weight": weight,
            "height": height,
            "activity_status": activityStatus,
            "medical_conditions": medicalConditions,
          },
        }),
      );

      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(jsonDecode(response.body));
      } else {
        throw Exception('Failed to generate meal plan: ${response.statusCode}');
      }
    } catch (e) {
      if (kDebugMode) print('Meal plan error: $e');
      rethrow;
    }
  }

  // Feedback
  Future<bool> submitFeedback({
    required String token,
    required String foodName,
    required bool liked,
    String? suggestedBetter,
  }) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/feedback"),
        headers: {
          ..._defaultHeaders,
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "food_name": foodName,
          "liked": liked,
          if (suggestedBetter != null) "suggested_better": suggestedBetter,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      if (kDebugMode) print('Feedback error: $e');
      return false;
    }
  }

  // ====================== WATER INTAKE TRACKER ====================== //

  /// Logs or updates today's water intake
  Future<Map<String, dynamic>> logWaterIntake({
    required String token,
    required int glasses,
  }) async {
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/water-intake"),
        headers: {
          ..._defaultHeaders,
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "glasses": glasses,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to log water intake: ${response.statusCode}');
      }
    } catch (e) {
      if (kDebugMode) print('Water intake logging error: $e');
      rethrow;
    }
  }

  /// Fetches water intake for a specific date (defaults to today)
  Future<Map<String, dynamic>> getWaterIntake({
    required String token,
    String? date, // Optional date in YYYY-MM-DD format
  }) async {
    try {
      final uri = Uri.parse("$baseUrl/water-intake").replace(
        queryParameters: date != null ? {'date': date} : null,
      );

      final response = await http.get(
        uri,
        headers: {
          ..._defaultHeaders,
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to fetch water intake: ${response.statusCode}');
      }
    } catch (e) {
      if (kDebugMode) print('Water intake fetch error: $e');
      rethrow;
    }
  }

  // ====================== HELPER METHODS ====================== //

  /// Convenience method to add one glass of water
  Future<void> addWaterGlass(String token) async {
    try {
      // Get current intake first
      final current = await getWaterIntake(token: token);
      final currentGlasses = current['glasses'] ?? 0;

      // Increment and update
      await logWaterIntake(
        token: token,
        glasses: currentGlasses + 1,
      );
    } catch (e) {
      if (kDebugMode) print('Error adding water glass: $e');
      rethrow;
    }
  }
}
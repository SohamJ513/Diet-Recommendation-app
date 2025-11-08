import 'package:flutter/foundation.dart';
import '../services/api_service.dart';

class WaterIntakeModel with ChangeNotifier {
  int _glasses = 0;
  final ApiService _apiService = ApiService();

  int get glasses => _glasses;

  Future<void> fetchTodayIntake(String token) async {
    try {
      final intake = await _apiService.getWaterIntake(token: token);
      _glasses = intake['glasses'] ?? 0;
      notifyListeners();
    } catch (e) {
      if (kDebugMode) print("Failed to fetch water intake: $e");
    }
  }

  Future<void> addGlass(String token) async {
    _glasses++;
    notifyListeners();

    try {
      await _apiService.logWaterIntake(
        token: token,
        glasses: _glasses,
      );
    } catch (e) {
      _glasses--; // Rollback on error
      notifyListeners();
      rethrow;
    }
  }
}
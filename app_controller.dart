import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const defaultGeminiModel = 'gemini-2.5-flash';
const _apiKeyEnv = String.fromEnvironment('GEMINI_API_KEY');

class AppController extends ChangeNotifier {
  AppController._({
    required this.apiKey,
    required this.model,
    required this.themeMode,
  });

  static const _apiKeyKey = 'gemini_api_key';
  static const _modelKey = 'gemini_model';
  static const _themeModeKey = 'theme_mode';

  String apiKey;
  String model;
  ThemeMode themeMode;

  String get effectiveModel =>
      model.trim().isEmpty ? defaultGeminiModel : model.trim();

  static Future<AppController> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppController._(
      apiKey: prefs.getString(_apiKeyKey)?.trim().isNotEmpty == true
          ? prefs.getString(_apiKeyKey)!.trim()
          : _apiKeyEnv,
      model: prefs.getString(_modelKey)?.trim().isNotEmpty == true
          ? prefs.getString(_modelKey)!.trim()
          : defaultGeminiModel,
      themeMode: _parseThemeMode(prefs.getString(_themeModeKey)),
    );
  }

  Future<void> saveSettings({
    required String apiKey,
    required String model,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    this.apiKey = apiKey.trim();
    this.model = model.trim().isEmpty ? defaultGeminiModel : model.trim();

    await prefs.setString(_apiKeyKey, this.apiKey);
    await prefs.setString(_modelKey, this.model);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode nextMode) async {
    if (themeMode == nextMode) {
      return;
    }

    themeMode = nextMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, nextMode.name);
    notifyListeners();
  }

  static ThemeMode _parseThemeMode(String? value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }
}

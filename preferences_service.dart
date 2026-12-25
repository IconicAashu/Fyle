import 'dart:convert';
import 'dart:io';

import '../../domain/models/app_preferences.dart';

class PreferencesService {
  PreferencesService();

  File? _prefsFile;

  void configure(String filesDir) {
    if (filesDir.isEmpty) return;
    _prefsFile = File('$filesDir/fyle_prefs.json');
  }

  Future<AppPreferences> load() async {
    final file = _prefsFile;
    if (file == null) return const AppPreferences();
    try {
      if (!await file.exists()) return const AppPreferences();
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppPreferences.fromJson(decoded);
      }
    } catch (_) {
      return const AppPreferences();
    }
    return const AppPreferences();
  }

  Future<void> save(AppPreferences prefs) async {
    final file = _prefsFile;
    if (file == null) return;
    try {
      await file.writeAsString(jsonEncode(prefs.toJson()), flush: true);
    } catch (_) {
      // Ignore write errors gracefully.
    }
  }
}

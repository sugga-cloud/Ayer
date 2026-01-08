import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static final ValueNotifier<String> deviceName = ValueNotifier<String>('Ayer');
  static final ValueNotifier<String> storagePath = ValueNotifier<String>('');

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    deviceName.value = prefs.getString('device_name') ?? 'Ayer';
    storagePath.value = prefs.getString('storage_path') ?? '';
  }

  static Future<void> setDeviceName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('device_name', name);
    deviceName.value = name;
  }

  static Future<void> setStoragePath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('storage_path', path);
    storagePath.value = path;
  }
}

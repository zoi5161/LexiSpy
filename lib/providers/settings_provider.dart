import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class SettingsProvider extends ChangeNotifier {
  String _mode = 'en_vi'; // 'en_vi' hoặc 'vi_en'

  String get mode => _mode;
  bool get isEnToVi => _mode == 'en_vi';

  Future<void> load() async {
    _mode = await DatabaseHelper.instance.getSetting('mode', defaultValue: 'en_vi');
    notifyListeners();
  }

  Future<void> toggleMode() async {
    _mode = _mode == 'en_vi' ? 'vi_en' : 'en_vi';
    await DatabaseHelper.instance.setSetting('mode', _mode);
    notifyListeners();
  }
}

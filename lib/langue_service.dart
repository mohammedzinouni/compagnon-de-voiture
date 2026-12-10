import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LangueService {
  static final ValueNotifier<Locale> locale = ValueNotifier(const Locale('fr'));

  static const languesAutorisees = ['fr', 'ar', 'en'];

  static Future<void> initialiser() async {
    final prefs = await SharedPreferences.getInstance();

    final code = prefs.getString('langue') ?? 'fr';

    locale.value = Locale(languesAutorisees.contains(code) ? code : 'fr');
  }

  static Future<void> changerLangue(String code) async {
    if (!languesAutorisees.contains(code)) return;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('langue', code);

    locale.value = Locale(code);
  }

  static String nomLangue(String code) {
    switch (code) {
      case 'ar':
        return 'العربية';

      case 'en':
        return 'English';

      default:
        return 'Français';
    }
  }

  static String traduire(
    BuildContext context, {
    required String fr,
    required String ar,
    required String en,
  }) {
    final code = Localizations.localeOf(context).languageCode;

    switch (code) {
      case 'ar':
        return ar;

      case 'en':
        return en;

      default:
        return fr;
    }
  }
}

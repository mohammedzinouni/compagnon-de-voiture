import 'package:flutter/material.dart';

import 'langue_service.dart';

class LanguePage extends StatefulWidget {
  const LanguePage({super.key});

  @override
  State<LanguePage> createState() => _LanguePageState();
}

class _LanguePageState extends State<LanguePage> {
  static const fondNoir = Color(0xFF000000);
  static const carteNoire = Color(0xFF141419);
  static const jaunePrincipal = Color(0xFFD9B451);
  static const texteBlanc = Color(0xFFFFFFFF);
  static const texteGris = Color(0xFFAAA7B0);

  bool modificationEnCours = false;

  Future<void> selectionnerLangue(String code) async {
    if (modificationEnCours) return;

    setState(() {
      modificationEnCours = true;
    });

    try {
      await LangueService.changerLangue(code);
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LangueService.traduire(
              context,
              fr: 'Impossible de sauvegarder la langue',
              ar: 'تعذر حفظ اللغة',
              en: 'Unable to save language',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          modificationEnCours = false;
        });
      }
    }
  }

  Widget carteLangue({
    required String code,
    required String drapeau,
    required String nom,
    required String description,
  }) {
    final selectionnee = LangueService.locale.value.languageCode == code;

    return Container(
      margin: const EdgeInsets.only(bottom: 15),

      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),

        border: Border.all(
          color: selectionnee ? jaunePrincipal : Colors.white12,
          width: selectionnee ? 1.5 : 1,
        ),
      ),

      child: Material(
        color: Colors.transparent,

        child: InkWell(
          borderRadius: BorderRadius.circular(18),

          onTap: modificationEnCours ? null : () => selectionnerLangue(code),

          child: Padding(
            padding: const EdgeInsets.all(20),

            child: Row(
              children: [
                Text(drapeau, style: const TextStyle(fontSize: 32)),

                const SizedBox(width: 16),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        nom,

                        style: const TextStyle(
                          color: texteBlanc,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        description,

                        style: const TextStyle(color: texteGris, fontSize: 13),
                      ),
                    ],
                  ),
                ),

                Icon(
                  selectionnee
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,

                  color: selectionnee ? jaunePrincipal : texteGris,

                  size: 25,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fondNoir,

      appBar: AppBar(
        backgroundColor: fondNoir,
        foregroundColor: jaunePrincipal,

        title: Text(
          LangueService.traduire(
            context,
            fr: 'Langue',
            ar: 'اللغة',
            en: 'Language',
          ),

          style: const TextStyle(
            color: jaunePrincipal,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: ValueListenableBuilder<Locale>(
        valueListenable: LangueService.locale,

        builder: (context, locale, child) {
          return ListView(
            padding: const EdgeInsets.all(22),

            children: [
              const SizedBox(height: 15),

              const Icon(Icons.language, color: jaunePrincipal, size: 75),

              const SizedBox(height: 25),

              Text(
                LangueService.traduire(
                  context,
                  fr: 'Langue de l’application',
                  ar: 'لغة التطبيق',
                  en: 'Application language',
                ),

                textAlign: TextAlign.center,

                style: const TextStyle(
                  color: texteBlanc,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                LangueService.traduire(
                  context,
                  fr: 'Choisissez votre langue préférée.',
                  ar: 'اختر لغتك المفضلة.',
                  en: 'Choose your preferred language.',
                ),

                textAlign: TextAlign.center,

                style: const TextStyle(color: texteGris),
              ),

              const SizedBox(height: 35),

              carteLangue(
                code: 'fr',
                drapeau: '🇫🇷',
                nom: 'Français',
                description: 'French',
              ),

              carteLangue(
                code: 'ar',
                drapeau: '🇲🇦',
                nom: 'العربية',
                description: 'Arabic',
              ),

              carteLangue(
                code: 'en',
                drapeau: '🇬🇧',
                nom: 'English',
                description: 'Anglais',
              ),

              if (modificationEnCours)
                const Center(
                  child: CircularProgressIndicator(color: jaunePrincipal),
                ),

              const SizedBox(height: 20),

              Text(
                LangueService.traduire(
                  context,
                  fr: 'Votre choix est sauvegardé automatiquement.',
                  ar: 'يتم حفظ اختيارك تلقائياً.',
                  en: 'Your choice is saved automatically.',
                ),

                textAlign: TextAlign.center,

                style: const TextStyle(color: texteGris, fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }
}

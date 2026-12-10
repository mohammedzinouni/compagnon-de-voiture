import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'accueil_page.dart';
import 'firebase_options.dart';
import 'connexion_page.dart';
import 'langue_service.dart';

const Color fondNoir = Color(0xFF000000);
const Color carteNoire = Color(0xFF141419);
const Color jaunePrincipal = Color(0xFFD9B451);
const Color texteBlanc = Colors.white;
const Color texteGris = Color(0xFFAAA7B0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await LangueService.initialiser();

  debugPrint("Firebase initialise avec succes");

  runApp(const MonApplication());
}

class MonApplication extends StatelessWidget {
  const MonApplication({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: LangueService.locale,

      builder: (context, locale, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,

          title: 'FiftyFifty',

          locale: locale,

          supportedLocales: const [Locale('fr'), Locale('ar'), Locale('en')],

          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],

          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: fondNoir,
          ),

          home: const VerificationSession(),
        );
      },
    );
  }
}

class PageBienvenue extends StatelessWidget {
  const PageBienvenue({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fondNoir,

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),

            child: Column(
              children: [
                const SizedBox(height: 65),

                Text(
                  LangueService.traduire(
                    context,
                    fr: '— Bienvenue —',
                    ar: '— مرحباً بك —',
                    en: '— Welcome —',
                  ),

                  style: const TextStyle(
                    color: jaunePrincipal,
                    fontFamily: 'serif',
                    fontStyle: FontStyle.italic,
                    fontSize: 36,
                  ),
                ),

                const SizedBox(height: 80),

                Container(
                  height: 112,
                  width: 112,

                  decoration: BoxDecoration(
                    color: carteNoire,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: jaunePrincipal),
                  ),

                  child: const Icon(
                    Icons.directions_car_filled_rounded,
                    size: 62,
                    color: jaunePrincipal,
                  ),
                ),

                const SizedBox(height: 24),

                const Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Fifty',
                        style: TextStyle(color: texteBlanc),
                      ),
                      TextSpan(
                        text: 'Fifty',
                        style: TextStyle(color: jaunePrincipal),
                      ),
                    ],
                  ),

                  textDirection: TextDirection.ltr,

                  style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 20),

                Text(
                  LangueService.traduire(
                    context,
                    fr: 'Partagez vos trajets et divisez les\nfrais de Gasoil.',
                    ar: 'شارك رحلاتك واقتسم تكاليف الوقود.',
                    en: 'Share your rides and split\nfuel costs.',
                  ),

                  textAlign: TextAlign.center,

                  style: const TextStyle(color: texteGris, fontSize: 16),
                ),

                const SizedBox(height: 90),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,

                  children: [
                    Avantage(
                      Icons.savings_outlined,

                      LangueService.traduire(
                        context,
                        fr: 'Économie',
                        ar: 'توفير',
                        en: 'Savings',
                      ),
                    ),

                    Avantage(
                      Icons.verified_user_outlined,

                      LangueService.traduire(
                        context,
                        fr: 'Confiance',
                        ar: 'ثقة',
                        en: 'Trust',
                      ),
                    ),

                    Avantage(
                      Icons.speed,

                      LangueService.traduire(
                        context,
                        fr: 'Rapidité',
                        ar: 'سرعة',
                        en: 'Speed',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  height: 56,

                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,

                        MaterialPageRoute(
                          builder: (_) => const ConnexionPage(),
                        ),
                      );
                    },

                    style: ElevatedButton.styleFrom(
                      backgroundColor: jaunePrincipal,
                      foregroundColor: Colors.black,
                    ),

                    child: Text(
                      LangueService.traduire(
                        context,
                        fr: 'Commencer',
                        ar: 'ابدأ الآن',
                        en: 'Get started',
                      ),

                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Avantage extends StatelessWidget {
  final IconData icone;
  final String titre;

  const Avantage(this.icone, this.titre, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,

      children: [
        Icon(icone, color: jaunePrincipal, size: 30),

        const SizedBox(height: 8),

        Text(titre, style: const TextStyle(color: texteBlanc)),
      ],
    );
  }
}

class VerificationSession extends StatefulWidget {
  const VerificationSession({super.key});

  @override
  State<VerificationSession> createState() => _VerificationSessionState();
}

class _VerificationSessionState extends State<VerificationSession> {
  final session = FirebaseAuth.instance.authStateChanges().first;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<User?>(
      future: session,

      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: fondNoir,

            body: Center(
              child: CircularProgressIndicator(color: jaunePrincipal),
            ),
          );
        }

        if (snapshot.hasData) {
          return const AccueilPage();
        }

        return const PageBienvenue();
      },
    );
  }
}

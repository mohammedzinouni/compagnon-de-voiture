
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'accueil_page.dart';
import 'admin_page.dart';
import 'firebase_options.dart';
import 'connexion_page.dart';
import 'langue_service.dart';
import 'notification_service.dart';
import 'navigation_connexion.dart';

const Color fondNoir = Color(0xFF000000);
const Color carteNoire = Color(0xFF141419);
const Color jaunePrincipal = Color(0xFFD9B451);
const Color texteBlanc = Colors.white;
const Color texteGris = Color(0xFFAAA7B0);

// =====================================
// INITIALISATION DE L'APPLICATION
// =====================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await LangueService.initialiser();

  try {
    await NotificationService.initialiser();

    debugPrint(
      'Service de notifications initialise',
    );
  } catch (e) {
    debugPrint('Erreur notifications : $e');
  }

  debugPrint('Firebase initialise avec succes');

  runApp(const MonApplication());
}

// =====================================
// APPLICATION PRINCIPALE
// =====================================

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

          supportedLocales: const [
            Locale('fr'),
            Locale('ar'),
            Locale('en'),
          ],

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

// =====================================
// PAGE DE BIENVENUE
// =====================================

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
                    border: Border.all(
                      color: jaunePrincipal,
                    ),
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
                        style: TextStyle(
                          color: texteBlanc,
                        ),
                      ),
                      TextSpan(
                        text: 'Fifty',
                        style: TextStyle(
                          color: jaunePrincipal,
                        ),
                      ),
                    ],
                  ),

                  textDirection: TextDirection.ltr,

                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                  ),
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

                  style: const TextStyle(
                    color: texteGris,
                    fontSize: 16,
                  ),
                ),

                const SizedBox(height: 90),

                Row(
                  mainAxisAlignment:
                  MainAxisAlignment.spaceAround,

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
                          builder: (_) =>
                          const ConnexionPage(),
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

// =====================================
// WIDGET AVANTAGE
// =====================================

class Avantage extends StatelessWidget {
  final IconData icone;
  final String titre;

  const Avantage(
      this.icone,
      this.titre, {
        super.key,
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,

      children: [
        Icon(
          icone,
          color: jaunePrincipal,
          size: 30,
        ),

        const SizedBox(height: 8),

        Text(
          titre,
          style: const TextStyle(
            color: texteBlanc,
          ),
        ),
      ],
    );
  }
}

// =====================================
// TYPES DE SESSION
// =====================================

enum TypeSession {
  nonConnecte,
  utilisateur,
  administrateur,
}

// =====================================
// VERIFICATION ET RESTAURATION SESSION
// =====================================

class VerificationSession extends StatefulWidget {
  const VerificationSession({super.key});

  @override
  State<VerificationSession> createState() =>
      _VerificationSessionState();
}

class _VerificationSessionState
    extends State<VerificationSession> {

  late Future<TypeSession> session;

  @override
  void initState() {
    super.initState();

    session = restaurerSession();
  }

  Future<TypeSession> restaurerSession() async {
    final utilisateur = await FirebaseAuth.instance
        .authStateChanges()
        .first;

    if (utilisateur == null) {
      return TypeSession.nonConnecte;
    }

    // Verification du compte aupres du Backend
    final estAdministrateur =
    await NavigationConnexion.verifierAdministrateur(
      utilisateur,
    );

    if (!NavigationConnexion.sessionValide(utilisateur)) {
      return TypeSession.nonConnecte;
    }

    // Restauration du compte administrateur
    if (estAdministrateur) {
      debugPrint(
        'Session administrateur restauree',
      );

      return TypeSession.administrateur;
    }

    // Enregistrement FCM apres verification Backend
    await NotificationService.enregistrerToken();

    // Verification finale de la session
    if (!NavigationConnexion.sessionValide(utilisateur)) {
      return TypeSession.nonConnecte;
    }

    debugPrint(
      'Session utilisateur restauree',
    );

    return TypeSession.utilisateur;
  }

  void reessayer() {
    setState(() {
      session = restaurerSession();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TypeSession>(
      future: session,

      builder: (context, snapshot) {
        // Chargement
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: fondNoir,

            body: Center(
              child: CircularProgressIndicator(
                color: jaunePrincipal,
              ),
            ),
          );
        }

        // Erreur de verification Backend
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: fondNoir,

            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      const Icon(
                        Icons.cloud_off,
                        color: jaunePrincipal,
                        size: 60,
                      ),

                      const SizedBox(height: 24),

                      Text(
                        LangueService.traduire(
                          context,
                          fr: 'Impossible de vérifier la session.',
                          ar: 'تعذر التحقق من الجلسة.',
                          en: 'Unable to verify the session.',
                        ),

                        textAlign: TextAlign.center,

                        style: const TextStyle(
                          color: texteBlanc,
                          fontSize: 18,
                        ),
                      ),

                      const SizedBox(height: 24),

                      ElevatedButton(
                        onPressed: reessayer,

                        style: ElevatedButton.styleFrom(
                          backgroundColor: jaunePrincipal,
                          foregroundColor: Colors.black,
                        ),

                        child: Text(
                          LangueService.traduire(
                            context,
                            fr: 'Réessayer',
                            ar: 'إعادة المحاولة',
                            en: 'Retry',
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      TextButton(
                        onPressed: () async {
                          try {
                            await NotificationService
                                .deconnecter();

                            if (!mounted) return;

                            reessayer();
                          } catch (e) {
                            if (!context.mounted) return;

                            ScaffoldMessenger.of(context)
                                .showSnackBar(
                              SnackBar(
                                content: Text(
                                  LangueService.traduire(
                                    context,
                                    fr: 'Erreur de déconnexion.',
                                    ar: 'خطأ في تسجيل الخروج.',
                                    en: 'Sign-out failed.',
                                  ),
                                ),
                              ),
                            );
                          }
                        },

                        child: Text(
                          LangueService.traduire(
                            context,
                            fr: 'Se déconnecter',
                            ar: 'تسجيل الخروج',
                            en: 'Sign out',
                          ),

                          style: const TextStyle(
                            color: jaunePrincipal,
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

        // Compte administrateur
        if (snapshot.data ==
            TypeSession.administrateur) {
          return const AdminPage();
        }

        // Compte passager ou conducteur
        if (snapshot.data ==
            TypeSession.utilisateur) {
          return const AccueilPage();
        }

        // Aucun utilisateur connecte
        return const PageBienvenue();
      },
    );
  }
}

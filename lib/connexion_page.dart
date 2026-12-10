import 'textes_traduits.dart';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'navigation_connexion.dart';
import 'connexion_google.dart';

import 'package:google_sign_in/google_sign_in.dart';

import 'main.dart';
import 'inscription_page.dart';

class ConnexionPage extends StatefulWidget {
  const ConnexionPage({super.key});

  @override
  State<ConnexionPage> createState() => _ConnexionPageState();
}

class _ConnexionPageState extends State<ConnexionPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool cacherMotDePasse = true;
  bool souvenir = false;
  bool chargement = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // =====================================
  // AFFICHER MESSAGE
  // =====================================

  void afficherMessage(String texte) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: TexteTraduit(texte)));
  }

  // =====================================
  // VERIFICATION EMAIL
  // =====================================

  bool emailValide(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  // =====================================
  // CONNEXION CLASSIQUE FIREBASE
  // =====================================
  Future<void> seConnecterGoogle() async {
    if (chargement) return;

    setState(() {
      chargement = true;
    });

    try {
      final succes = await ConnexionGoogle.connecter(context);

      if (!mounted || !succes) return;

      await NavigationConnexion.ouvrir(context);
    } on GoogleSignInException catch (e) {
      if (!mounted) return;

      if (e.code != GoogleSignInExceptionCode.canceled) {
        afficherMessage('Erreur Google : ${e.code.name}');
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'account-exists-with-different-credential') {
        afficherMessage('Connectez-vous avec votre méthode habituelle.');
      } else if (e.code == 'network-request-failed') {
        afficherMessage('Vérifiez votre connexion Internet');
      } else {
        afficherMessage('Erreur Firebase : ${e.code}');
      }
    } catch (e) {
      if (!mounted) return;

      afficherMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  Future<void> seConnecter() async {
    if (chargement) return;

    final email = emailController.text.trim();
    final motDePasse = passwordController.text;

    if (email.isEmpty || motDePasse.isEmpty) {
      afficherMessage('Remplissez tous les champs');
      return;
    }

    if (!emailValide(email)) {
      afficherMessage('Adresse email invalide');
      return;
    }

    setState(() {
      chargement = true;
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: motDePasse,
      );

      if (!mounted) return;

      await NavigationConnexion.ouvrir(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      switch (e.code) {
        case 'invalid-credential':
        case 'user-not-found':
        case 'wrong-password':
          afficherMessage('Email ou mot de passe incorrect');
          break;

        case 'invalid-email':
          afficherMessage('Adresse email invalide');
          break;

        case 'user-disabled':
          afficherMessage('Ce compte est désactivé');
          break;

        case 'network-request-failed':
          afficherMessage('Vérifiez votre connexion Internet');
          break;

        case 'too-many-requests':
          afficherMessage('Trop de tentatives. Réessayez plus tard.');
          break;

        default:
          afficherMessage('Erreur de connexion : ${e.code}');
      }
    } catch (e) {
      debugPrint('ERREUR CONNEXION : ${e.runtimeType}');
      afficherMessage('Impossible de terminer la connexion');
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // =====================================
  // MOT DE PASSE OUBLIE
  // =====================================

  Future<void> motDePasseOublie() async {
    if (chargement) return;

    String email = emailController.text.trim();

    final formulaire = GlobalKey<FormState>();

    final confirmation = await showDialog<String>(
      context: context,

      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),

        title: const TexteTraduit(
          'Mot de passe oublié ?',

          style: TextStyle(color: jaunePrincipal, fontWeight: FontWeight.bold),
        ),

        content: SingleChildScrollView(
          child: Form(
            key: formulaire,

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                const Icon(Icons.lock_reset, color: jaunePrincipal, size: 55),

                const SizedBox(height: 15),

                const TexteTraduit(
                  'Saisissez votre adresse email '
                  'pour recevoir un lien de '
                  'réinitialisation.',

                  textAlign: TextAlign.center,

                  style: TextStyle(color: texteGris),
                ),

                const SizedBox(height: 20),

                TextFormField(
                  initialValue: email,

                  keyboardType: TextInputType.emailAddress,

                  style: const TextStyle(color: texteBlanc),

                  decoration: InputDecoration(
                    hint: TexteTraduit('Adresse email'),

                    prefixIcon: const Icon(
                      Icons.mail_outline,
                      color: jaunePrincipal,
                    ),

                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),

                  onChanged: (valeur) {
                    email = valeur.trim();
                  },

                  validator: (valeur) {
                    if (valeur == null || valeur.trim().isEmpty) {
                      return traduireValidation('Saisissez votre email');
                    }

                    if (!emailValide(valeur.trim())) {
                      return traduireValidation('Adresse email invalide');
                    }

                    return null;
                  },
                ),
              ],
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },

            child: const TexteTraduit(
              'Annuler',
              style: TextStyle(color: texteGris),
            ),
          ),

          ElevatedButton(
            onPressed: () {
              if (formulaire.currentState?.validate() == true) {
                Navigator.pop(dialogContext, email.trim());
              }
            },

            style: ElevatedButton.styleFrom(
              backgroundColor: jaunePrincipal,
              foregroundColor: Colors.black,
            ),

            child: const TexteTraduit('Envoyer'),
          ),
        ],
      ),
    );

    if (!mounted || confirmation == null || chargement) {
      return;
    }

    setState(() {
      chargement = true;
    });

    bool demandeTraitee = false;

    try {
      // LANGUE FRANCAISE

      await FirebaseAuth.instance.setLanguageCode('fr');

      // ENVOYER EMAIL DE REINITIALISATION

      await FirebaseAuth.instance.sendPasswordResetEmail(email: confirmation);

      demandeTraitee = true;
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      switch (e.code) {
        case 'user-not-found':
          // Ne pas reveler si un compte existe.
          demandeTraitee = true;
          break;

        case 'invalid-email':
          afficherMessage('Adresse email invalide');
          break;

        case 'network-request-failed':
          afficherMessage('Vérifiez votre connexion Internet');
          break;

        case 'too-many-requests':
          afficherMessage('Trop de tentatives. Réessayez plus tard.');
          break;

        default:
          afficherMessage('Impossible de traiter la demande : ${e.code}');
      }
    } catch (_) {
      afficherMessage('Impossible de traiter la demande');
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }

    if (!mounted || !demandeTraitee) return;

    // =====================================
    // CONFIRMATION
    // =====================================

    await showDialog<void>(
      context: context,

      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),

        title: const TexteTraduit(
          'Vérifiez votre boîte mail',

          textAlign: TextAlign.center,

          style: TextStyle(color: jaunePrincipal),
        ),

        content: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(
              Icons.mark_email_read_outlined,
              color: Colors.greenAccent,
              size: 65,
            ),

            const SizedBox(height: 20),

            TexteTraduit(
              'Si un compte correspond à cette '
              'adresse, vous recevrez un lien '
              'de réinitialisation :\n\n'
              '$confirmation',

              textAlign: TextAlign.center,

              style: const TextStyle(color: texteBlanc),
            ),

            const SizedBox(height: 15),

            const TexteTraduit(
              'Pensez aussi à vérifier vos spams.',

              textAlign: TextAlign.center,

              style: TextStyle(color: texteGris, fontSize: 13),
            ),
          ],
        ),

        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },

            child: const TexteTraduit(
              'Compris',

              style: TextStyle(color: jaunePrincipal),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // CHAMP DE CONNEXION
  // =====================================

  Widget champConnexion(
    String titre,
    IconData icone,
    TextEditingController controller, {
    bool password = false,
    TextInputType clavier = TextInputType.text,
  }) {
    return Container(
      height: 57,

      margin: const EdgeInsets.only(bottom: 14),

      padding: const EdgeInsets.only(left: 18, right: 7),

      decoration: BoxDecoration(
        color: carteNoire,

        borderRadius: BorderRadius.circular(30),

        border: Border.all(color: texteGris.withAlpha(40)),
      ),

      child: Row(
        children: [
          Icon(icone, color: jaunePrincipal, size: 23),

          const SizedBox(width: 14),

          Expanded(
            child: TextField(
              controller: controller,
              enabled: !chargement,
              keyboardType: clavier,

              obscureText: password && cacherMotDePasse,

              autocorrect: !password,
              enableSuggestions: !password,

              cursorColor: jaunePrincipal,

              style: const TextStyle(color: texteBlanc, fontSize: 16),

              decoration: InputDecoration(
                border: InputBorder.none,

                hint: TexteTraduit(titre),

                hintStyle: const TextStyle(color: texteGris, fontSize: 15),
              ),
            ),
          ),

          if (password)
            IconButton(
              onPressed: () {
                setState(() {
                  cacherMotDePasse = !cacherMotDePasse;
                });
              },

              icon: Icon(
                cacherMotDePasse
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,

                color: texteGris,
              ),
            ),
        ],
      ),
    );
  }

  // =====================================
  // BOUTONS GOOGLE ET FACEBOOK
  // =====================================

  Widget boutonSocial(String titre, Widget logo, VoidCallback action) {
    return SizedBox(
      width: double.infinity,
      height: 55,

      child: OutlinedButton(
        onPressed: chargement ? null : action,

        style: OutlinedButton.styleFrom(
          backgroundColor: carteNoire,

          side: BorderSide(color: texteGris.withAlpha(40)),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),

        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            logo,

            const SizedBox(width: 13),

            Flexible(
              child: TexteTraduit(
                titre,

                style: const TextStyle(
                  color: texteBlanc,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // INTERFACE PRINCIPALE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !chargement,

      child: Scaffold(
        backgroundColor: fondNoir,

        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),

              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 27,
                  vertical: 18,
                ),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    // BOUTON RETOUR

                    IconButton(
                      onPressed: chargement
                          ? null
                          : () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                Navigator.pushReplacement(
                                  context,

                                  MaterialPageRoute(
                                    builder: (_) => const PageBienvenue(),
                                  ),
                                );
                              }
                            },

                      style: IconButton.styleFrom(backgroundColor: carteNoire),

                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: texteBlanc,
                        size: 28,
                      ),
                    ),

                    const SizedBox(height: 25),

                    // TITRE
                    const TexteTraduit(
                      'Connexion',

                      style: TextStyle(
                        color: texteBlanc,
                        fontSize: 38,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 7),

                    const TexteTraduit(
                      'Connectez-vous pour retrouver '
                      'vos trajets.',

                      style: TextStyle(color: texteGris, fontSize: 15),
                    ),

                    const SizedBox(height: 30),

                    // EMAIL
                    champConnexion(
                      'Email',
                      Icons.mail_outline_rounded,
                      emailController,

                      clavier: TextInputType.emailAddress,
                    ),

                    // MOT DE PASSE
                    champConnexion(
                      'Mot de passe',
                      Icons.lock_outline_rounded,
                      passwordController,

                      password: true,
                    ),

                    // OPTIONS DE CONNEXION
                    Row(
                      children: [
                        Checkbox(
                          value: souvenir,
                          activeColor: jaunePrincipal,
                          checkColor: Colors.black,

                          side: const BorderSide(color: jaunePrincipal),

                          onChanged: chargement
                              ? null
                              : (valeur) {
                                  setState(() {
                                    souvenir = valeur ?? false;
                                  });
                                },
                        ),

                        const Expanded(
                          child: TexteTraduit(
                            'Se souvenir de moi',

                            style: TextStyle(color: texteGris, fontSize: 12),
                          ),
                        ),

                        // MOT DE PASSE OUBLIE
                        TextButton(
                          onPressed: chargement ? null : motDePasseOublie,

                          child: const TexteTraduit(
                            'Mot de passe oublié ?',

                            style: TextStyle(
                              color: jaunePrincipal,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // BOUTON CONNEXION
                    SizedBox(
                      width: double.infinity,
                      height: 56,

                      child: ElevatedButton(
                        onPressed: chargement ? null : seConnecter,

                        style: ElevatedButton.styleFrom(
                          backgroundColor: jaunePrincipal,
                          foregroundColor: Colors.black,

                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),

                        child: chargement
                            ? const SizedBox(
                                width: 25,
                                height: 25,

                                child: CircularProgressIndicator(
                                  color: jaunePrincipal,
                                  strokeWidth: 3,
                                ),
                              )
                            : const TexteTraduit(
                                'Se connecter',

                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // SEPARATEUR
                    Row(
                      children: [
                        Expanded(
                          child: Divider(color: texteGris.withAlpha(60)),
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 15),

                          child: TexteTraduit(
                            'ou',
                            style: TextStyle(color: texteGris),
                          ),
                        ),

                        Expanded(
                          child: Divider(color: texteGris.withAlpha(60)),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    // GOOGLE
                    boutonSocial(
                      'Continuer avec Google',
                      const LogoGoogle(),
                      seConnecterGoogle,
                    ),

                    const SizedBox(height: 14),

                    const SizedBox(height: 65),

                    // CREER UN COMPTE
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,

                        crossAxisAlignment: WrapCrossAlignment.center,

                        children: [
                          const TexteTraduit(
                            'Pas encore de compte ?',

                            style: TextStyle(color: texteGris, fontSize: 14),
                          ),

                          TextButton(
                            onPressed: chargement
                                ? null
                                : () {
                                    Navigator.push(
                                      context,

                                      MaterialPageRoute(
                                        builder: (_) => const InscriptionPage(),
                                      ),
                                    );
                                  },

                            child: const TexteTraduit(
                              'Créer un compte',

                              style: TextStyle(
                                color: jaunePrincipal,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================
// LOGO GOOGLE
// =====================================

class LogoGoogle extends StatelessWidget {
  const LogoGoogle({super.key});

  static const String logo = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#4285F4" d="M21.35 11.1H12v3.8h5.35c-.23 1.2-.91 2.22-1.94 2.9v2.42h3.14c1.84-1.7 2.9-4.2 2.9-7.2 0-.64-.06-1.25-.1-1.92z"/>
  <path fill="#34A853" d="M12 22c2.7 0 4.97-.9 6.63-2.44l-3.14-2.42c-.87.58-1.98.93-3.49.93-2.68 0-4.95-1.8-5.76-4.22H2.99v2.49C4.64 19.6 8.04 22 12 22z"/>
  <path fill="#FBBC05" d="M6.24 13.85A5.94 5.94 0 0 1 5.93 12c0-.64.11-1.27.31-1.85V7.66H2.99A9.98 9.98 0 0 0 2 12c0 1.61.38 3.13.99 4.34l3.25-2.49z"/>
  <path fill="#EA4335" d="M12 5.93c1.54 0 2.92.53 4.01 1.58l3.01-3.01C17.2 2.8 14.81 2 12 2 8.04 2 4.64 4.4 2.99 7.66l3.25 2.49C7.05 7.73 9.32 5.93 12 5.93z"/>
</svg>
''';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(logo, width: 25, height: 25);
  }
}

// =====================================
// LOGO FACEBOOK
// =====================================

class LogoFacebook extends StatelessWidget {
  const LogoFacebook({super.key});

  static const String logo = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <circle cx="12" cy="12" r="12" fill="#1877F2"/>
  <path fill="#FFFFFF" d="M14.2 21v-8h2.7l.4-3.1h-3.1v-2c0-.9.3-1.5 1.6-1.5h1.7V3.6c-.3 0-1.3-.1-2.5-.1-2.5 0-4.2 1.5-4.2 4.4v2H8V13h2.8v8z"/>
</svg>
''';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(logo, width: 25, height: 25);
  }
}

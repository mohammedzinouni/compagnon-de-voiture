import 'textes_traduits.dart';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MotDePasseAdmin extends StatefulWidget {
  const MotDePasseAdmin({super.key, required this.uidAttendu});

  final String uidAttendu;

  @override
  State<MotDePasseAdmin> createState() => _MotDePasseAdminState();
}

class _MotDePasseAdminState extends State<MotDePasseAdmin> {
  static const fondNoir = Color(0xFF000000);
  static const carteNoire = Color(0xFF141419);
  static const jaunePrincipal = Color(0xFFD9B451);

  final password = TextEditingController();
  final confirmation = TextEditingController();

  bool cacher = true;
  bool chargement = false;

  @override
  void dispose() {
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  void message(String texte) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: TexteTraduit(texte)));
  }

  // DEFINIR LE MOT DE PASSE
  Future<void> definirMotDePasse() async {
    if (chargement) return;

    final nouveauMotDePasse = password.text;

    // 1. Verifier le mot de passe
    if (nouveauMotDePasse.length < 14) {
      message('Minimum 14 caractères');
      return;
    }

    if (nouveauMotDePasse != confirmation.text) {
      message('Les mots de passe sont différents');
      return;
    }

    setState(() {
      chargement = true;
    });

    try {
      // 2. Recuperer le compte Google connecte
      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null || utilisateur.uid != widget.uidAttendu) {
        throw Exception('Session invalide');
      }

      await utilisateur.reload();

      final compte = FirebaseAuth.instance.currentUser;

      if (compte == null ||
          compte.uid != widget.uidAttendu ||
          !compte.emailVerified) {
        throw Exception('Compte non vérifié');
      }

      final email = compte.email;

      if (email == null || email.isEmpty) {
        throw Exception('Email introuvable');
      }

      // 3. Verifier les fournisseurs
      final fournisseurs = compte.providerData
          .map((p) => p.providerId)
          .toList();

      if (!fournisseurs.contains('google.com')) {
        throw Exception('Compte Google nécessaire');
      }

      if (fournisseurs.contains('password')) {
        message('Un mot de passe existe déjà');
        return;
      }

      // 4. Exiger une connexion recente
      final informations = await compte.getIdTokenResult(true);

      final dateConnexion = informations.authTime;

      if (dateConnexion == null ||
          DateTime.now().difference(dateConnexion).inMinutes >= 5) {
        throw Exception(
          'Déconnectez-vous puis reconnectez-vous '
          'avec Google avant de réessayer.',
        );
      }

      if (FirebaseAuth.instance.currentUser?.uid != widget.uidAttendu) {
        throw Exception('La session a changé');
      }

      // 5. Creer les identifiants Email/Password
      final credential = EmailAuthProvider.credential(
        email: email,
        password: nouveauMotDePasse,
      );

      // 6. Associer au meme compte Firebase
      final resultat = await compte.linkWithCredential(credential);

      // 7. Verifier que le UID reste identique
      if (resultat.user?.uid != widget.uidAttendu ||
          FirebaseAuth.instance.currentUser?.uid != widget.uidAttendu) {
        throw Exception('Association non confirmée');
      }

      password.clear();
      confirmation.clear();

      if (!mounted) return;

      message('Mot de passe défini avec succès');

      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'provider-already-linked':
          message('Un mot de passe existe déjà');
          break;

        case 'weak-password':
          message('Mot de passe trop faible');
          break;

        case 'credential-already-in-use':
        case 'email-already-in-use':
          message('Identifiants associés à un autre compte');
          break;

        case 'requires-recent-login':
          message('Reconnectez-vous avec Google puis réessayez');
          break;

        default:
          message('Erreur Firebase : ${e.code}');
      }
    } catch (e) {
      message(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // CHAMP MOT DE PASSE
  Widget champ(TextEditingController controller, String titre) {
    return TextField(
      controller: controller,
      obscureText: cacher,
      enabled: !chargement,
      autocorrect: false,
      enableSuggestions: false,
      style: const TextStyle(color: Colors.white),

      decoration: InputDecoration(
        label: TexteTraduit(titre),

        labelStyle: const TextStyle(color: Colors.grey),

        filled: true,
        fillColor: carteNoire,

        prefixIcon: const Icon(Icons.lock_outline, color: jaunePrincipal),

        suffixIcon: IconButton(
          onPressed: () {
            setState(() {
              cacher = !cacher;
            });
          },

          icon: Icon(
            cacher ? Icons.visibility_off : Icons.visibility,
            color: Colors.grey,
          ),
        ),

        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
      ),
    );
  }

  // INTERFACE
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !chargement,

      child: Scaffold(
        backgroundColor: fondNoir,

        appBar: AppBar(
          backgroundColor: fondNoir,
          foregroundColor: jaunePrincipal,
          title: const TexteTraduit('Sécurité du compte'),
        ),

        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(25),

            children: [
              const Icon(
                Icons.admin_panel_settings,
                color: jaunePrincipal,
                size: 85,
              ),

              const SizedBox(height: 25),

              const TexteTraduit(
                'Définir un mot de passe',
                textAlign: TextAlign.center,

                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              const TexteTraduit(
                'Associez un mot de passe à votre '
                'compte Google pour vous connecter '
                'directement à FiftyFifty.',

                textAlign: TextAlign.center,

                style: TextStyle(color: Colors.grey, fontSize: 15),
              ),

              const SizedBox(height: 30),

              champ(password, 'Nouveau mot de passe'),

              const SizedBox(height: 15),

              champ(confirmation, 'Confirmer le mot de passe'),

              const SizedBox(height: 25),

              SizedBox(
                height: 55,

                child: ElevatedButton(
                  onPressed: chargement ? null : definirMotDePasse,

                  style: ElevatedButton.styleFrom(
                    backgroundColor: jaunePrincipal,
                    foregroundColor: Colors.black,
                  ),

                  child: chargement
                      ? const CircularProgressIndicator()
                      : const TexteTraduit(
                          'Enregistrer',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

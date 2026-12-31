import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'main.dart';
import 'notification_service.dart';
class ConnexionGoogle {
  static const adresseApi = fiftyFiftyApiUrl;

  static final google = GoogleSignIn.instance;

  // Initialiser Google une seule fois

  static final Future<void> initialisation = google.initialize();

  // =====================================
  // CONNEXION AVEC GOOGLE
  // =====================================

  static Future<bool> connecter(BuildContext context) async {
    String? uid;
    bool connexionTerminee = false;

    try {
      // 1. INITIALISER GOOGLE

      await initialisation;

      // 2. PERMETTRE LE CHOIX DU COMPTE

      await google.signOut();

      if (!context.mounted) return false;

      // 3. OUVRIR GOOGLE SIGN-IN

      final compteGoogle = await google.authenticate();

      // 4. RECUPERER TOKEN GOOGLE

      final authentification = compteGoogle.authentication;

      final idToken = authentification.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw Exception('Token Google introuvable');
      }

      if (!context.mounted) return false;

      // 5. CREER IDENTIFIANT FIREBASE

      final credential = GoogleAuthProvider.credential(idToken: idToken);

      // 6. CONNEXION FIREBASE

      final resultat = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );

      final utilisateur = resultat.user;

      if (utilisateur == null) {
        throw Exception('Utilisateur introuvable');
      }

      uid = utilisateur.uid;

      if (!context.mounted) return false;

      // 7. VERIFIER LE PROFIL FIRESTORE

      final existe = await profilExiste(utilisateur);

      if (!context.mounted) return false;

      // 8. NOUVEL UTILISATEUR

      if (!existe) {
        final donnees = await completerProfil(context, utilisateur);

        if (donnees == null) {
          return false;
        }

        await enregistrerProfil(
          utilisateur,
          donnees['nom']!,
          donnees['telephone']!,
        );
      }

      // 9. VERIFICATION FINALE

      if (!context.mounted ||
          FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
        return false;
      }

      connexionTerminee = true;

      return true;
    } finally {
      // Annulation ou erreur :
      // ne pas garder une session incomplète.

      if (!connexionTerminee) {
        try {
          if (uid != null && FirebaseAuth.instance.currentUser?.uid == uid) {
            await NotificationService.deconnecter();
          }
        } catch (_) {
          // Ne pas masquer l'erreur initiale.
        }

        try {
          await google.signOut();
        } catch (_) {
          // Ne pas masquer l'erreur initiale.
        }
      }
    }
  }

  // =====================================
  // RECUPERER TOKEN FIREBASE
  // =====================================

  static Future<String> recupererToken(User utilisateur) async {
    if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
      throw Exception('Session invalide');
    }

    final token = await utilisateur.getIdToken();

    if (token == null ||
        token.isEmpty ||
        FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
      throw Exception('Token Firebase introuvable');
    }

    return token;
  }

  // =====================================
  // VERIFIER SI PROFIL EXISTE
  // GET /profil
  // =====================================

  static Future<bool> profilExiste(User utilisateur) async {
    final token = await recupererToken(utilisateur);

    final response = await http
        .get(
          Uri.parse('$adresseApi/profil'),

          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 30));

    if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
      throw Exception('Session modifiée');
    }

    if (response.statusCode == 404) {
      return false;
    }

    if (response.statusCode != 200) {
      throw Exception('Erreur serveur : ${response.statusCode}');
    }

    final resultat = jsonDecode(utf8.decode(response.bodyBytes));

    if (resultat is! Map || resultat['uid'] != utilisateur.uid) {
      throw Exception('Profil invalide');
    }

    return true;
  }

  // =====================================
  // COMPLETER LE PROFIL
  // =====================================

  static Future<Map<String, String>?> completerProfil(
    BuildContext context,
    User utilisateur,
  ) async {
    String nom = utilisateur.displayName?.trim() ?? '';

    String telephone = '';

    final formulaire = GlobalKey<FormState>();

    return showDialog<Map<String, String>>(
      context: context,

      barrierDismissible: false,

      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),

        title: const TexteTraduit(
          'Compléter mon profil',

          style: TextStyle(color: jaunePrincipal, fontWeight: FontWeight.bold),
        ),

        content: SingleChildScrollView(
          child: Form(
            key: formulaire,

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                const Icon(
                  Icons.person_add_alt_1,
                  color: jaunePrincipal,
                  size: 55,
                ),

                const SizedBox(height: 15),

                Text(
                  utilisateur.email ?? '',

                  style: const TextStyle(color: texteGris),
                ),

                const SizedBox(height: 20),

                const TexteTraduit(
                  'Complétez vos informations '
                  'pour utiliser FiftyFifty.',

                  textAlign: TextAlign.center,

                  style: TextStyle(color: texteBlanc),
                ),

                const SizedBox(height: 20),

                // NOM COMPLET
                TextFormField(
                  initialValue: nom,

                  decoration: const InputDecoration(
                    label: TexteTraduit('Nom complet'),

                    prefixIcon: Icon(
                      Icons.person_outline,
                      color: jaunePrincipal,
                    ),
                  ),

                  onChanged: (valeur) {
                    nom = valeur.trim();
                  },

                  validator: (valeur) {
                    if (valeur == null ||
                        valeur.trim().isEmpty ||
                        valeur.trim().length > 100) {
                      return traduireValidation('Nom invalide');
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 20),

                // TELEPHONE
                TextFormField(
                  keyboardType: TextInputType.phone,

                  maxLength: 9,

                  decoration: const InputDecoration(
                    label: TexteTraduit('Téléphone'),
                    prefixText: '+212 ',

                    prefixIcon: Icon(
                      Icons.phone_outlined,
                      color: jaunePrincipal,
                    ),
                  ),

                  onChanged: (valeur) {
                    telephone = valeur.trim();
                  },

                  validator: (valeur) {
                    if (valeur == null ||
                        !RegExp(r'^[67]\d{8}$').hasMatch(valeur.trim())) {
                      return traduireValidation('Numéro invalide');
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
                Navigator.pop(dialogContext, {
                  'nom': nom.trim(),
                  'telephone': '+212${telephone.trim()}',
                });
              }
            },

            style: ElevatedButton.styleFrom(
              backgroundColor: jaunePrincipal,
              foregroundColor: Colors.black,
            ),

            child: const TexteTraduit('Continuer'),
          ),
        ],
      ),
    );
  }

  // =====================================
  // ENREGISTRER DANS FIRESTORE
  // POST /utilisateurs
  // =====================================

  static Future<void> enregistrerProfil(
    User utilisateur,
    String nom,
    String telephone,
  ) async {
    final token = await recupererToken(utilisateur);

    final response = await http
        .post(
          Uri.parse('$adresseApi/utilisateurs'),

          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },

          body: jsonEncode({'nom': nom, 'telephone': telephone}),
        )
        .timeout(const Duration(seconds: 30));

    if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
      throw Exception('Session modifiée');
    }

    if (response.statusCode != 201 && response.statusCode != 409) {
      throw Exception(
        'Création du profil impossible : '
        '${response.statusCode}',
      );
    }

    // Vérifier que le profil existe réellement,
    // y compris après une réponse 409.

    final existe = await profilExiste(utilisateur);

    if (!existe) {
      throw Exception('Création du profil non confirmée');
    }
  }
}

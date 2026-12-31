import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'admin_page.dart';
import 'accueil_page.dart';

class NavigationConnexion {
  static const adresseApi = fiftyFiftyApiUrl;

  static Future<void> ouvrir(BuildContext context) async {
    // 1. Recuperer utilisateur Firebase
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) {
      throw Exception('Utilisateur non connecté');
    }

    try {
      // 2. Recuperer token Firebase
      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Token Firebase introuvable');
      }

      // 3. Verifier les droits aupres du serveur
      final response = await http
          .get(
            Uri.parse('$adresseApi/admin/session'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      debugPrint('ADMIN SESSION HTTP: ${response.statusCode}');
      // 4. Verifier la session actuelle
      if (!context.mounted ||
          FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
        return;
      }

      // 5. Compte administrateur
      if (response.statusCode == 200) {
        final resultat = jsonDecode(utf8.decode(response.bodyBytes));

        if (resultat is! Map<String, dynamic> ||
            resultat['admin'] != true ||
            resultat['uid'] != utilisateur.uid) {
          throw Exception('Session administrateur invalide');
        }

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const AdminPage()),
          (route) => false,
        );

        return;
      }

      // 6. Compte normal : passager ou conducteur
      if (response.statusCode == 403) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const AccueilPage()),
          (route) => false,
        );

        return;
      }

      // 7. Autres erreurs
      if (response.statusCode == 401) {
        throw Exception('Session Firebase invalide');
      }

      throw Exception('Vérification impossible : ${response.statusCode}');
    } catch (e) {
      debugPrint('NAVIGATION ERREUR: $e');
      // Fermer la session si la verification echoue
      if (FirebaseAuth.instance.currentUser?.uid == utilisateur.uid) {
        await FirebaseAuth.instance.signOut();
      }

      rethrow;
    }
  }
}

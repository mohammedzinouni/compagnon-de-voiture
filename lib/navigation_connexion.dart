import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'configuration_api.dart' show fiftyFiftyApiUrl;
import 'admin_page.dart';
import 'accueil_page.dart';
import 'notification_service.dart';

class NavigationConnexion {
  static const adresseApi = fiftyFiftyApiUrl;

  // Verifier que la session n'a pas change
  static bool sessionValide(User utilisateur) {
    return FirebaseAuth.instance.currentUser?.uid ==
        utilisateur.uid;
  }

  // Verifier le type de compte aupres du Backend
  static Future<bool> verifierAdministrateur(
      User utilisateur,
      ) async {
    if (!sessionValide(utilisateur)) {
      throw Exception('Session utilisateur modifiee');
    }

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token Firebase introuvable');
    }

    final response = await http.get(
      Uri.parse('$adresseApi/admin/session'),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 15));

    debugPrint(
      'ADMIN SESSION HTTP: ${response.statusCode}',
    );

    if (!sessionValide(utilisateur)) {
      throw Exception('Session utilisateur modifiee');
    }

    // Compte administrateur
    if (response.statusCode == 200) {
      final resultat = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (resultat is! Map<String, dynamic> ||
          resultat['admin'] != true ||
          resultat['uid'] != utilisateur.uid) {
        throw Exception(
          'Session administrateur invalide',
        );
      }

      return true;
    }

    // Compte normal
    if (response.statusCode == 403) {
      return false;
    }

    // Session invalide
    if (response.statusCode == 401) {
      throw Exception('Session Firebase invalide');
    }

    throw Exception(
      'Verification impossible : ${response.statusCode}',
    );
  }

  // Navigation apres connexion
  static Future<void> ouvrir(
      BuildContext context,
      ) async {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) {
      throw Exception('Utilisateur non connecte');
    }

    try {
      final estAdministrateur =
      await verifierAdministrateur(utilisateur);

      if (!context.mounted ||
          !sessionValide(utilisateur)) {
        return;
      }

      // Navigation administrateur
      if (estAdministrateur) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => const AdminPage(),
          ),
              (route) => false,
        );

        return;
      }

      // Enregistrer le token du compte normal
      await NotificationService.enregistrerToken();

      // Verifier que le compte n'a pas change
      if (!context.mounted ||
          !sessionValide(utilisateur)) {
        return;
      }

      // Navigation passager ou conducteur
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const AccueilPage(),
        ),
            (route) => false,
      );
    } catch (e) {
      debugPrint('NAVIGATION ERREUR: $e');

      // Ne pas deconnecter un autre utilisateur
      if (sessionValide(utilisateur)) {
        await NotificationService.deconnecter();
      }

      rethrow;
    }
  }
}
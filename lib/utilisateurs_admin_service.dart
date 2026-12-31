import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class UtilisateursAdminService {
  static const adresseApi = fiftyFiftyApiUrl;

  static Future<Map<String, dynamic>> requete(
    String chemin, {
    String methode = 'GET',
    Map<String, dynamic>? donnees,
  }) async {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) {
      throw Exception('Utilisateur non connecté');
    }

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token introuvable');
    }

    final url = Uri.parse('$adresseApi$chemin');

    final headers = {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    final http.Response response;

    if (methode == 'PATCH') {
      response = await http
          .patch(url, headers: headers, body: jsonEncode(donnees))
          .timeout(const Duration(seconds: 30));
    } else {
      response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 30));
    }

    if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
      throw Exception('Session modifiée');
    }

    final resultat = jsonDecode(utf8.decode(response.bodyBytes));

    if (resultat is! Map<String, dynamic>) {
      throw Exception('Réponse serveur invalide');
    }

    if (response.statusCode != 200) {
      throw Exception(
        resultat['erreur'] ?? 'Erreur serveur : ${response.statusCode}',
      );
    }

    return resultat;
  }

  static Future<Map<String, dynamic>> recupererUtilisateurs() {
    return requete('/admin/utilisateurs');
  }

  static Future<Map<String, dynamic>> consulterUtilisateur(String uid) async {
    final resultat = await requete(
      '/admin/utilisateurs/${Uri.encodeComponent(uid)}',
    );

    return Map<String, dynamic>.from(resultat['utilisateur'] as Map);
  }

  static Future<void> modifierStatut(String uid, bool suspendu) async {
    final resultat = await requete(
      '/admin/utilisateurs/${Uri.encodeComponent(uid)}/statut',
      methode: 'PATCH',
      donnees: {'suspendu': suspendu},
    );

    if (resultat['uid'] != uid || resultat['suspendu'] != suspendu) {
      throw Exception('Modification non confirmée');
    }
  }
}

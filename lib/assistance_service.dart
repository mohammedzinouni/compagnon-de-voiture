import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AssistanceService {
  static const adresseApi = fiftyFiftyApiUrl;

  static Future<Map<String, dynamic>> requete(
    String methode,
    String chemin, {
    Map<String, dynamic>? donnees,
  }) async {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) {
      throw Exception('Utilisateur non connecté');
    }

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token Firebase introuvable');
    }

    final url = Uri.parse('$adresseApi$chemin');

    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    final http.Response response;

    switch (methode) {
      case 'POST':
        response = await http
            .post(url, headers: headers, body: jsonEncode(donnees))
            .timeout(const Duration(seconds: 30));
        break;

      case 'PATCH':
        response = await http
            .patch(url, headers: headers, body: jsonEncode(donnees))
            .timeout(const Duration(seconds: 30));
        break;

      case 'GET':
        response = await http
            .get(url, headers: headers)
            .timeout(const Duration(seconds: 30));
        break;

      default:
        throw Exception('Méthode non autorisée');
    }

    if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
      throw Exception('Session modifiée');
    }

    final resultat = jsonDecode(utf8.decode(response.bodyBytes));

    if (resultat is! Map<String, dynamic>) {
      throw Exception('Réponse serveur invalide');
    }

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(resultat['erreur'] ?? 'Erreur serveur');
    }

    return resultat;
  }

  // ENVOYER UNE DEMANDE

  static Future<void> envoyerDemande({
    required String categorie,
    required String sujet,
    required String message,
  }) async {
    final resultat = await requete(
      'POST',
      '/assistance',
      donnees: {'categorie': categorie, 'sujet': sujet, 'message': message},
    );

    final demande = resultat['demande'];

    if (demande is! Map ||
        demande['id'] is! String ||
        demande['utilisateurId'] != FirebaseAuth.instance.currentUser?.uid) {
      throw Exception('Demande non confirmée');
    }
  }

  // RECUPERER LES DEMANDES

  static Future<List<Map<String, dynamic>>> recupererDemandes({
    required bool admin,
  }) async {
    final resultat = await requete(
      'GET',
      admin ? '/admin/assistance' : '/assistance',
    );

    if (resultat['uid'] != FirebaseAuth.instance.currentUser?.uid) {
      throw Exception('Session invalide');
    }

    final liste = resultat['demandes'];

    if (liste is! List) {
      throw Exception('Liste invalide');
    }

    return liste.map((d) => Map<String, dynamic>.from(d as Map)).toList();
  }

  // REPONDRE A UNE DEMANDE

  static Future<void> repondre(String id, String reponse) async {
    final resultat = await requete(
      'PATCH',
      '/admin/assistance/${Uri.encodeComponent(id)}/reponse',
      donnees: {'reponse': reponse},
    );

    if (resultat['id'] != id || resultat['statut'] != 'repondu') {
      throw Exception('Réponse non confirmée');
    }
  }

  // CLOTURER UNE DEMANDE

  static Future<void> cloturer(String id) async {
    final resultat = await requete(
      'PATCH',
      '/admin/assistance/${Uri.encodeComponent(id)}/cloture',
      donnees: {},
    );

    if (resultat['id'] != id || resultat['statut'] != 'cloture') {
      throw Exception('Clôture non confirmée');
    }
  }
}

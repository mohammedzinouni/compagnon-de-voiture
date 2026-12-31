import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class DecisionAdminService {
  static const adresseApi = fiftyFiftyApiUrl;

  static Future<void> envoyerDecision({
    required String uidConducteur,
    required String uidAdmin,
    required String decision,
    String motif = '',
  }) async {
    // 1. Verifier la session Firebase

    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null || utilisateur.uid != uidAdmin) {
      throw Exception('Session administrateur invalide');
    }

    // 2. Verifier la decision

    if (decision != 'accepte' && decision != 'refuse') {
      throw Exception('Decision invalide');
    }

    if (decision == 'refuse' &&
        (motif.trim().isEmpty || motif.trim().length > 500)) {
      throw Exception('Motif obligatoire : maximum 500 caracteres');
    }

    // 3. Recuperer le token Firebase

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token Firebase introuvable');
    }

    if (FirebaseAuth.instance.currentUser?.uid != uidAdmin) {
      throw Exception('Session modifiee');
    }

    // 4. Construire adresse API

    final adresse = Uri.parse(
      adresseApi,
    ).replace(pathSegments: ['admin', 'dossiers', uidConducteur, 'decision']);

    // 5. Envoyer la decision

    final client = http.Client();

    try {
      final requete = http.Request('POST', adresse);

      requete.followRedirects = false;

      requete.headers.addAll({
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      });

      requete.body = jsonEncode({'decision': decision, 'motif': motif.trim()});

      final resultat = await client
          .send(requete)
          .timeout(const Duration(seconds: 20));

      final response = await http.Response.fromStream(resultat)
          .timeout(const Duration(seconds: 20));

      // 6. Verifier la session

      if (FirebaseAuth.instance.currentUser?.uid != uidAdmin) {
        throw Exception('Session modifiee');
      }

      // 7. Verifier la reponse

      switch (response.statusCode) {
        case 400:
          throw Exception('Dossier ou decision invalide');

        case 401:
          throw Exception('Session expiree');

        case 403:
          throw Exception('Acces administrateur interdit');

        case 404:
          throw Exception('Dossier ou route introuvable');

        case 409:
          throw Exception(
            'Dossier modifie ou deja traite. Actualisez la liste.',
          );
      }

      if (response.statusCode != 200) {
        throw Exception('Erreur serveur : ${response.statusCode}');
      }

      final data = jsonDecode(utf8.decode(response.bodyBytes));

      if (data is! Map<String, dynamic> ||
          data['uid'] != uidConducteur ||
          data['statut'] != decision) {
        throw Exception('Reponse serveur invalide');
      }
    } finally {
      client.close();
    }
  }
}

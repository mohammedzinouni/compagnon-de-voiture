import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'main.dart';

class BonjourUtilisateur extends StatelessWidget {
  const BonjourUtilisateur({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      initialData: FirebaseAuth.instance.currentUser,

      builder: (context, snapshot) {
        final utilisateur = snapshot.data;

        if (utilisateur == null ||
            utilisateur.uid != FirebaseAuth.instance.currentUser?.uid) {
          return const TexteTraduit('Bonjour', style: styleBonjour);
        }

        return _NomUtilisateur(
          key: ValueKey(utilisateur.uid),
          utilisateur: utilisateur,
        );
      },
    );
  }
}

const styleBonjour = TextStyle(
  color: jaunePrincipal,
  fontStyle: FontStyle.italic,
  fontFamily: 'serif',
  fontSize: 23,
);

class _NomUtilisateur extends StatefulWidget {
  final User utilisateur;

  const _NomUtilisateur({super.key, required this.utilisateur});

  @override
  State<_NomUtilisateur> createState() => _NomUtilisateurState();
}

class _NomUtilisateurState extends State<_NomUtilisateur> {
  late final Future<String> nom;

  @override
  void initState() {
    super.initState();
    nom = chargerNom();
  }

  Future<String> chargerNom() async {
    try {
      final uid = widget.utilisateur.uid;

      final token = await widget.utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        return '';
      }

      final response = await http
          .get(
            Uri.parse('${fiftyFiftyApiUrl}/profil'),

            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200 ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        return '';
      }

      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is! Map ||
          resultat['uid'] != uid ||
          resultat['nom'] is! String) {
        return '';
      }

      return (resultat['nom'] as String).trim();
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: nom,

      builder: (context, snapshot) {
        final nomUtilisateur =
            FirebaseAuth.instance.currentUser?.uid == widget.utilisateur.uid
            ? snapshot.data ?? ''
            : '';

        return TexteTraduit(
          nomUtilisateur.isEmpty ? 'Bonjour' : 'Bonjour, $nomUtilisateur',

          style: styleBonjour,
        );
      },
    );
  }
}

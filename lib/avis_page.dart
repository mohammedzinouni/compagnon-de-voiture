import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'main.dart';

class AvisPage extends StatefulWidget {
  final String reservationId;

  const AvisPage({super.key, required this.reservationId});

  @override
  State<AvisPage> createState() => _AvisPageState();
}

class _AvisPageState extends State<AvisPage> {
  final commentaireController = TextEditingController();

  final String? uidInitial = FirebaseAuth.instance.currentUser?.uid;

  int note = 5;

  bool chargement = true;
  bool envoiEnCours = false;
  bool peutNoter = false;
  bool dejaNote = false;

  String? erreur;

  @override
  void initState() {
    super.initState();
    chargerAvis();
  }

  @override
  void dispose() {
    commentaireController.dispose();
    super.dispose();
  }

  // =====================================
  // COMMUNICATION AVEC BACKEND
  // =====================================

  Future<Map<String, dynamic>> requete(bool envoyer) async {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null || utilisateur.uid != uidInitial) {
      throw Exception('Session non autorisée');
    }

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token introuvable');
    }

    if (FirebaseAuth.instance.currentUser?.uid != uidInitial) {
      throw Exception('Session modifiée');
    }

    final id = Uri.encodeComponent(widget.reservationId);

    final url = Uri.parse('${fiftyFiftyApiUrl}/reservations/$id/avis');

    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };

    final http.Response response;

    if (envoyer) {
      response = await http
          .post(
            url,
            headers: headers,
            body: jsonEncode({
              'note': note,
              'commentaire': commentaireController.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 90));
    } else {
      response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 45));
    }

    if (FirebaseAuth.instance.currentUser?.uid != uidInitial) {
      throw Exception('Session modifiée');
    }

    dynamic resultat;

    try {
      resultat = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw Exception('Erreur serveur : ${response.statusCode}');
    }

    if (resultat is! Map<String, dynamic>) {
      throw Exception('Réponse serveur invalide');
    }

    if (response.statusCode != (envoyer ? 201 : 200)) {
      throw Exception(resultat['erreur'] ?? 'Erreur serveur');
    }

    if (resultat['uid'] != uidInitial ||
        resultat['reservationId'] != widget.reservationId) {
      throw Exception('Réponse non autorisée');
    }

    return resultat;
  }

  // =====================================
  // AFFICHER UN AVIS EXISTANT
  // =====================================

  void appliquerResultat(Map<String, dynamic> resultat) {
    final avis = resultat['avis'];

    if (resultat['peutNoter'] is! bool) {
      throw Exception('Réponse invalide');
    }

    if (avis != null) {
      if (avis is! Map ||
          avis['note'] is! int ||
          (avis['note'] as int) < 1 ||
          (avis['note'] as int) > 5 ||
          avis['commentaire'] is! String) {
        throw Exception('Avis invalide');
      }

      note = avis['note'] as int;

      commentaireController.text = avis['commentaire'] as String;

      dejaNote = true;
    } else {
      dejaNote = false;
    }

    peutNoter = resultat['peutNoter'] == true && !dejaNote;
  }

  Future<void> chargerAvis() async {
    if (!mounted || envoiEnCours) return;

    setState(() {
      chargement = true;
      erreur = null;
      peutNoter = false;
    });

    try {
      final resultat = await requete(false);

      if (!mounted) return;

      setState(() {
        appliquerResultat(resultat);
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => chargement = false);
      }
    }
  }

  // =====================================
  // ENVOYER UN AVIS
  // =====================================

  Future<void> envoyerAvis() async {
    if (!peutNoter || envoiEnCours || chargement) return;

    setState(() {
      envoiEnCours = true;
      erreur = null;
    });

    try {
      final resultat = await requete(true);

      if (!mounted) return;

      if (resultat['avis'] == null) {
        throw Exception('Enregistrement non confirmé');
      }

      setState(() {
        appliquerResultat(resultat);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TexteTraduit('Merci pour votre évaluation !'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = e.toString().replaceFirst('Exception: ', '');
        peutNoter = false;
      });
    } finally {
      if (mounted) {
        setState(() => envoiEnCours = false);
      }
    }
  }

  // =====================================
  // INTERFACE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !envoiEnCours,
      child: Scaffold(
        backgroundColor: fondNoir,

        appBar: AppBar(
          backgroundColor: fondNoir,
          foregroundColor: texteBlanc,
          title: const TexteTraduit('Évaluer le conducteur'),
          actions: [
            IconButton(
              onPressed: chargement || envoiEnCours ? null : chargerAvis,
              icon: const Icon(Icons.refresh, color: jaunePrincipal),
            ),
          ],
        ),

        body: SafeArea(
          child: chargement
              ? const Center(
                  child: CircularProgressIndicator(color: jaunePrincipal),
                )
              : ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const CircleAvatar(
                      radius: 40,
                      backgroundColor: jaunePrincipal,
                      child: Icon(
                        Icons.person_outline,
                        size: 45,
                        color: Colors.black,
                      ),
                    ),

                    const SizedBox(height: 25),

                    TexteTraduit(
                      dejaNote
                          ? 'Votre évaluation'
                          : 'Comment s’est passé votre trajet ?',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: texteBlanc,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 25),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final valeur = index + 1;

                        return Flexible(
                          child: IconButton(
                            onPressed: peutNoter && !envoiEnCours
                                ? () {
                                    setState(() => note = valeur);
                                  }
                                : null,
                            icon: Icon(
                              valeur <= note ? Icons.star : Icons.star_border,
                              color: jaunePrincipal,
                              size: 34,
                            ),
                          ),
                        );
                      }),
                    ),

                    TexteTraduit(
                      '$note / 5',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: jaunePrincipal,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 30),

                    TextField(
                      controller: commentaireController,
                      readOnly: !peutNoter || envoiEnCours,
                      maxLength: 500,
                      maxLines: 5,
                      style: const TextStyle(color: texteBlanc),
                      decoration: InputDecoration(
                        hint: TexteTraduit('Votre avis (facultatif)'),
                        hintStyle: const TextStyle(color: texteGris),
                        filled: true,
                        fillColor: carteNoire,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    if (erreur != null) ...[
                      TexteTraduit(
                        erreur!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                      TextButton(
                        onPressed: chargerAvis,
                        child: const TexteTraduit('Actualiser'),
                      ),
                    ],

                    if (envoiEnCours)
                      const Center(
                        child: CircularProgressIndicator(color: jaunePrincipal),
                      )
                    else if (dejaNote)
                      const TexteTraduit(
                        'Votre avis est enregistré.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.greenAccent),
                      )
                    else if (peutNoter)
                      SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: envoyerAvis,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: jaunePrincipal,
                            foregroundColor: Colors.black,
                          ),
                          child: const TexteTraduit(
                            'Envoyer mon avis',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      )
                    else if (erreur == null)
                      const TexteTraduit(
                        'La notation est disponible après la fin du trajet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: texteGris),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

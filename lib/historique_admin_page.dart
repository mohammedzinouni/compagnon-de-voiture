import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class HistoriqueAdminPage extends StatefulWidget {
  final bool acceptes;

  const HistoriqueAdminPage({super.key, required this.acceptes});

  @override
  State<HistoriqueAdminPage> createState() => _HistoriqueAdminPageState();
}

class _HistoriqueAdminPageState extends State<HistoriqueAdminPage> {
  // COULEURS FIFTYFIFTY

  static const fondNoir = Color(0xFF000000);
  static const carteNoire = Color(0xFF141419);
  static const jaunePrincipal = Color(0xFFD9B451);
  static const texteBlanc = Color(0xFFFFFFFF);
  static const texteGris = Color(0xFFAAA7B0);

  static const adresseApi = fiftyFiftyApiUrl;

  bool chargement = true;
  String? erreur;

  int versionSession = 0;

  List<Map<String, dynamic>> dossiers = [];

  StreamSubscription<User?>? abonnementAuth;

  String get titre =>
      widget.acceptes ? 'Conducteurs acceptés' : 'Dossiers refusés';

  String get statut => widget.acceptes ? 'accepte' : 'refuse';

  Color get couleur => widget.acceptes ? Colors.greenAccent : Colors.redAccent;

  // INITIALISATION

  @override
  void initState() {
    super.initState();

    abonnementAuth = FirebaseAuth.instance.authStateChanges().listen((user) {
      chargerHistorique();
    });
  }

  @override
  void dispose() {
    versionSession++;
    abonnementAuth?.cancel();
    super.dispose();
  }

  // RECUPERER LES DOSSIERS

  Future<void> chargerHistorique() async {
    if (!mounted) return;

    final version = ++versionSession;

    setState(() {
      chargement = true;
      erreur = null;
      dossiers = [];
    });

    final client = http.Client();

    try {
      // 1. Vérifier utilisateur Firebase

      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null) {
        throw Exception('Utilisateur non connecté');
      }

      final uidAdmin = utilisateur.uid;

      // 2. Récupérer token Firebase

      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Token introuvable');
      }

      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != uidAdmin) {
        return;
      }

      // 3. Choisir la route

      final route = widget.acceptes ? 'acceptes' : 'refuses';

      final requete = http.Request(
        'GET',
        Uri.parse('$adresseApi/admin/dossiers/$route'),
      );

      requete.followRedirects = false;

      requete.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });

      // 4. Envoyer requête au serveur Dart

      final resultat = await client
          .send(requete)
          .timeout(const Duration(seconds: 20));

      final response = await http.Response.fromStream(resultat)
          .timeout(const Duration(seconds: 20));

      // 5. Vérifier session

      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != uidAdmin) {
        return;
      }

      // 6. Vérifier réponse HTTP

      if (response.statusCode == 401) {
        throw Exception('Session expirée');
      }

      if (response.statusCode == 403) {
        throw Exception('Accès administrateur interdit');
      }

      if (response.statusCode != 200) {
        throw Exception('Erreur serveur : ${response.statusCode}');
      }

      // 7. Décoder JSON

      final data = jsonDecode(utf8.decode(response.bodyBytes));

      if (data is! Map<String, dynamic> ||
          data['uid'] != uidAdmin ||
          data['statut'] != statut ||
          data['dossiers'] is! List) {
        throw Exception('Réponse serveur invalide');
      }

      final liste = <Map<String, dynamic>>[];

      // 8. Vérifier chaque dossier

      for (final dossier in data['dossiers']) {
        if (dossier is Map<String, dynamic> &&
            dossier['uid'] is String &&
            dossier['statut'] == statut &&
            dossier['modeDemo'] == true) {
          liste.add(dossier);
        }
      }

      setState(() {
        dossiers = liste;
      });
    } catch (e) {
      if (!mounted || version != versionSession) {
        return;
      }

      setState(() {
        dossiers = [];

        erreur = e is TimeoutException
            ? 'Le serveur ne répond pas'
            : e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      client.close();

      if (mounted && version == versionSession) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // FORMATAGE DE LA DATE

  String formaterDate(dynamic valeur) {
    if (valeur is! String) {
      return 'Date indisponible';
    }

    final date = DateTime.tryParse(valeur)?.toLocal();

    if (date == null) {
      return 'Date indisponible';
    }

    String deux(int n) => n.toString().padLeft(2, '0');

    return '${deux(date.day)}/${deux(date.month)}/${date.year}'
        ' à ${deux(date.hour)}:${deux(date.minute)}';
  }

  // CARTE STATISTIQUE

  Widget statistique() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(
            widget.acceptes
                ? Icons.check_circle_outline
                : Icons.cancel_outlined,
            color: couleur,
            size: 50,
          ),

          const SizedBox(height: 12),

          TexteTraduit(
            '${dossiers.length}',
            style: TextStyle(
              color: couleur,
              fontSize: 38,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 5),

          TexteTraduit(
            widget.acceptes ? 'Dossiers acceptés' : 'Dossiers refusés',
            style: const TextStyle(color: texteGris, fontSize: 15),
          ),
        ],
      ),
    );
  }

  // CARTE DOSSIER

  Widget carteDossier(Map<String, dynamic> dossier) {
    final uid = dossier['uid'] as String;

    final uidCourt = uid.length > 12 ? '${uid.substring(0, 12)}...' : uid;

    final motif = dossier['motifRefus'] is String
        ? dossier['motifRefus'] as String
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 25,
                backgroundColor: Color(0xFF29251C),
                child: Icon(
                  Icons.person_outline,
                  color: jaunePrincipal,
                  size: 30,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const TexteTraduit(
                      'Dossier conducteur',
                      style: TextStyle(
                        color: texteBlanc,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    TexteTraduit(
                      'ID : $uidCourt',
                      style: const TextStyle(color: texteGris, fontSize: 12),
                    ),
                  ],
                ),
              ),

              Icon(
                widget.acceptes ? Icons.check_circle : Icons.cancel,
                color: couleur,
              ),
            ],
          ),

          const SizedBox(height: 15),

          TexteTraduit(
            widget.acceptes ? 'Dossier accepté' : 'Dossier refusé',
            style: TextStyle(color: couleur, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 10),

          TexteTraduit(
            'Décision : ${formaterDate(dossier['dateVerification'])}',
            style: const TextStyle(color: texteGris, fontSize: 13),
          ),

          // MOTIF DU REFUS
          if (!widget.acceptes) ...[
            const SizedBox(height: 12),

            const Divider(color: Color(0xFF303038)),

            const SizedBox(height: 8),

            const TexteTraduit(
              'Motif du refus',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 7),

            TexteTraduit(
              motif.isEmpty ? 'Motif non disponible' : motif,
              activer: motif.isEmpty,
              style: const TextStyle(color: texteBlanc),
            ),
          ],

          const SizedBox(height: 12),

          const TexteTraduit(
            'Dossier de démonstration',
            style: TextStyle(color: texteGris, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // AFFICHER HISTORIQUE

  Widget afficherHistorique() {
    return RefreshIndicator(
      color: jaunePrincipal,
      onRefresh: chargerHistorique,

      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),

        children: [
          statistique(),

          const SizedBox(height: 25),

          TexteTraduit(
            titre,
            style: const TextStyle(
              color: texteBlanc,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 18),

          if (dossiers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 50),

              child: Column(
                children: [
                  Icon(Icons.folder_open, color: texteGris, size: 65),

                  SizedBox(height: 15),

                  TexteTraduit(
                    'Aucun dossier disponible',
                    style: TextStyle(color: texteGris),
                  ),
                ],
              ),
            ),

          for (final dossier in dossiers) carteDossier(dossier),

          const SizedBox(height: 12),

          const TexteTraduit(
            'Affichage limité à 50 dossiers.',
            textAlign: TextAlign.center,
            style: TextStyle(color: texteGris, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // AFFICHAGE ERREUR

  Widget afficherErreur() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 65),

            const SizedBox(height: 15),

            TexteTraduit(
              erreur ?? 'Erreur inconnue',
              textAlign: TextAlign.center,
              style: const TextStyle(color: texteBlanc),
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: chargerHistorique,

              style: ElevatedButton.styleFrom(
                backgroundColor: jaunePrincipal,
                foregroundColor: fondNoir,
              ),

              child: const TexteTraduit('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }

  // INTERFACE PRINCIPALE

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fondNoir,

      appBar: AppBar(
        backgroundColor: fondNoir,
        foregroundColor: jaunePrincipal,

        title: TexteTraduit(titre),

        actions: [
          IconButton(
            onPressed: chargement ? null : chargerHistorique,

            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: chargement
            ? const Center(
                child: CircularProgressIndicator(color: jaunePrincipal),
              )
            : erreur != null
            ? afficherErreur()
            : afficherHistorique(),
      ),
    );
  }
}

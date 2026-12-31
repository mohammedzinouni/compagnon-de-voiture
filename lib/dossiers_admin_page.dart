import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';
import 'decision_admin_service.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class DossiersAdminPage extends StatefulWidget {
  const DossiersAdminPage({super.key});

  @override
  State<DossiersAdminPage> createState() => _DossiersAdminPageState();
}

class _DossiersAdminPageState extends State<DossiersAdminPage> {
  // COULEURS FIFTYFIFTY

  static const fondNoir = Color(0xFF000000);
  static const carteNoire = Color(0xFF141419);
  static const jaunePrincipal = Color(0xFFD9B451);
  static const texteBlanc = Color(0xFFFFFFFF);
  static const texteGris = Color(0xFFAAA7B0);

  static const adresseApi = fiftyFiftyApiUrl;

  static const nomsDocuments = {
    'cin-recto': 'CIN Recto',
    'cin-verso': 'CIN Verso',
    'permis': 'Permis de conduire',
    'carte-grise': 'Carte grise',
    'assurance': 'Assurance',
  };

  bool chargement = true;
  bool consultationEnCours = false;
  String? erreur;

  int versionSession = 0;

  List<Map<String, dynamic>> dossiers = [];

  StreamSubscription<User?>? abonnementAuth;

  // INITIALISATION

  @override
  void initState() {
    super.initState();

    abonnementAuth = FirebaseAuth.instance.authStateChanges().listen((user) {
      chargerDossiers();
    });
  }

  @override
  void dispose() {
    versionSession++;
    abonnementAuth?.cancel();
    super.dispose();
  }

  // RECUPERER LES DOSSIERS

  Future<void> chargerDossiers() async {
    if (!mounted) return;

    final version = ++versionSession;

    setState(() {
      chargement = true;
      erreur = null;
      dossiers = [];
      consultationEnCours = false;
    });

    try {
      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null) {
        throw Exception('Utilisateur non connecté');
      }

      final uidInitial = utilisateur.uid;
      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Token Firebase introuvable');
      }

      final response = await http
          .get(
            Uri.parse('$adresseApi/admin/dossiers'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != uidInitial) {
        return;
      }

      if (response.statusCode == 401) {
        throw Exception('Session non autorisée');
      }

      if (response.statusCode == 403) {
        throw Exception('Accès administrateur interdit');
      }

      if (response.statusCode != 200) {
        throw Exception('Erreur serveur : ${response.statusCode}');
      }

      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is! Map<String, dynamic> ||
          resultat['uid'] != uidInitial ||
          resultat['dossiers'] is! List) {
        throw Exception('Réponse serveur invalide');
      }

      final nouveauxDossiers = <Map<String, dynamic>>[];

      for (final dossier in resultat['dossiers']) {
        if (dossier is! Map<String, dynamic> ||
            dossier['uid'] is! String ||
            dossier['statut'] != 'en_attente' ||
            dossier['modeDemo'] != true ||
            dossier['documents'] is! Map) {
          continue;
        }

        nouveauxDossiers.add(dossier);
      }

      setState(() {
        dossiers = nouveauxDossiers;
      });
    } catch (e) {
      if (!mounted || version != versionSession) return;

      setState(() {
        dossiers = [];
        erreur = e is TimeoutException
            ? 'Le serveur ne répond pas'
            : e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted && version == versionSession) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // CONSULTER UN DOCUMENT PRIVE

  Future<void> consulterDocument(
    String uid,
    String categorie,
    String titre,
  ) async {
    if (consultationEnCours || !mounted) return;

    final version = versionSession;
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final uidAdmin = utilisateur.uid;

    setState(() {
      consultationEnCours = true;
    });

    final client = http.Client();

    try {
      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Token Firebase introuvable');
      }

      final adresse = Uri.parse(adresseApi).replace(
        pathSegments: ['admin', 'dossiers', uid, 'documents', categorie],
      );

      final requete = http.Request('GET', adresse);

      requete.followRedirects = false;

      requete.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'image/jpeg, image/png',
      });

      final response = await client
          .send(requete)
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 401) {
        throw Exception('Session expirée');
      }

      if (response.statusCode == 403) {
        throw Exception('Accès interdit');
      }

      if (response.statusCode == 404) {
        throw Exception(await response.stream.bytesToString());
      }

      if (response.statusCode != 200) {
        throw Exception('Erreur serveur : ${response.statusCode}');
      }

      final type = response.headers['content-type']?.split(';').first.trim();

      if (type != 'image/jpeg' && type != 'image/png') {
        throw Exception('Format du document invalide');
      }

      const tailleMax = 2000000;

      if ((response.contentLength ?? 0) > tailleMax) {
        throw Exception('Document trop volumineux');
      }

      final octets = <int>[];

      await for (final bloc in response.stream.timeout(
        const Duration(seconds: 20),
      )) {
        if (octets.length + bloc.length > tailleMax) {
          throw Exception('Document trop volumineux');
        }

        octets.addAll(bloc);
      }

      if (octets.isEmpty) {
        throw Exception('Document vide');
      }

      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != uidAdmin) {
        return;
      }

      final image = Uint8List.fromList(octets);

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              DocumentPrivePage(titre: titre, image: image, uidAdmin: uidAdmin),
        ),
      );
    } catch (e) {
      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != uidAdmin) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: carteNoire,
          content: TexteTraduit(
            e is TimeoutException
                ? 'Le serveur ne répond pas'
                : e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      client.close();

      if (mounted && version == versionSession) {
        setState(() {
          consultationEnCours = false;
        });
      }
    }
  }

  // COMPTER LES DOCUMENTS

  // DECISION ADMINISTRATEUR

  Future<void> traiterDecision(String uid, String decision) async {
    if (!mounted || consultationEnCours || chargement) return;

    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final uidAdmin = utilisateur.uid;
    final version = versionSession;
    final accepter = decision == 'accepte';

    String motif = '';

    setState(() {
      consultationEnCours = true;
    });

    try {
      final confirmer = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: carteNoire,

            title: TexteTraduit(
              accepter ? 'Accepter le dossier' : 'Refuser le dossier',
              style: const TextStyle(color: jaunePrincipal),
            ),

            content: accepter
                ? const TexteTraduit(
                    'Confirmez-vous la validation de ce dossier ?',
                    style: TextStyle(color: texteBlanc),
                  )
                : TextField(
                    autofocus: true,
                    maxLength: 500,
                    maxLines: 4,
                    style: const TextStyle(color: texteBlanc),
                    onChanged: (valeur) {
                      motif = valeur;
                    },
                    decoration: const InputDecoration(
                      label: TexteTraduit('Motif du refus'),
                      labelStyle: TextStyle(color: texteGris),
                      border: OutlineInputBorder(),
                    ),
                  ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const TexteTraduit('Annuler'),
              ),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accepter
                      ? Colors.green.shade700
                      : Colors.red.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (!accepter && motif.trim().isEmpty) {
                    return;
                  }

                  Navigator.pop(dialogContext, true);
                },
                child: const TexteTraduit('Confirmer'),
              ),
            ],
          );
        },
      );

      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != uidAdmin ||
          confirmer != true) {
        return;
      }

      await DecisionAdminService.envoyerDecision(
        uidConducteur: uid,
        uidAdmin: uidAdmin,
        decision: decision,
        motif: motif,
      );

      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != uidAdmin) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: accepter
              ? Colors.green.shade700
              : Colors.red.shade700,
          content: TexteTraduit(
            accepter ? 'Dossier accepte avec succes' : 'Dossier refuse',
          ),
        ),
      );

      await chargerDossiers();
    } catch (e) {
      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != uidAdmin) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TexteTraduit(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted && version == versionSession) {
        setState(() {
          consultationEnCours = false;
        });
      }
    }
  }

  Widget boutonsDecision(String uid, int nombre) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: consultationEnCours || nombre != 5
                ? null
                : () => traiterDecision(uid, 'accepte'),
            icon: const Icon(Icons.check_circle_outline),
            label: const TexteTraduit('Accepter'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
            ),
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: ElevatedButton.icon(
            onPressed: consultationEnCours
                ? null
                : () => traiterDecision(uid, 'refuse'),
            icon: const Icon(Icons.cancel_outlined),
            label: const TexteTraduit('Refuser'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  int nombreDocuments(Map<String, dynamic> dossier) {
    final documents = dossier['documents'] as Map;

    return nomsDocuments.keys.where((cle) => documents[cle] == true).length;
  }

  // CARTE STATISTIQUE

  Widget statistique({
    required IconData icone,
    required String titre,
    required int nombre,
    required Color couleur,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: carteNoire,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Icon(icone, color: couleur, size: 30),
            const SizedBox(height: 10),
            TexteTraduit(
              '$nombre',
              style: const TextStyle(
                color: texteBlanc,
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5),
            TexteTraduit(
              titre,
              textAlign: TextAlign.center,
              style: const TextStyle(color: texteGris, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  // LIGNE DOCUMENT AVEC BOUTON CONSULTER

  Widget ligneDocument({
    required String uid,
    required String categorie,
    required String titre,
    required bool present,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            present ? Icons.check_circle_outline : Icons.cancel_outlined,
            color: present ? Colors.greenAccent : Colors.redAccent,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TexteTraduit(
              titre,
              style: const TextStyle(color: texteBlanc, fontSize: 14),
            ),
          ),
          TexteTraduit(
            present ? 'Déposé' : 'Manquant',
            style: TextStyle(
              color: present ? Colors.greenAccent : Colors.redAccent,
              fontSize: 12,
            ),
          ),
          if (present)
            IconButton(
              tooltip: 'Consulter $titre',
              icon: const Icon(Icons.visibility_outlined),
              color: jaunePrincipal,
              onPressed: consultationEnCours
                  ? null
                  : () => consulterDocument(uid, categorie, titre),
            ),
        ],
      ),
    );
  }

  // CARTE DOSSIER CONDUCTEUR

  Widget carteDossier(Map<String, dynamic> dossier) {
    final uid = dossier['uid'] as String;

    final uidCourt = uid.length > 10 ? '${uid.substring(0, 10)}...' : uid;

    final documents = dossier['documents'] as Map;
    final nombre = nombreDocuments(dossier);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(20),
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
                        fontSize: 17,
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
              const Icon(Icons.schedule, color: jaunePrincipal),
            ],
          ),
          const SizedBox(height: 15),
          const TexteTraduit(
            'En attente de vérification',
            style: TextStyle(
              color: jaunePrincipal,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(color: Color(0xFF303038)),

          for (final document in nomsDocuments.entries)
            ligneDocument(
              uid: uid,
              categorie: document.key,
              titre: document.value,
              present: documents[document.key] == true,
            ),

          const SizedBox(height: 15),

          boutonsDecision(uid, nombre),
          const SizedBox(height: 15),
          LinearProgressIndicator(
            value: nombre / 5,
            minHeight: 7,
            color: jaunePrincipal,
            backgroundColor: const Color(0xFF303038),
            borderRadius: BorderRadius.circular(10),
          ),

          const SizedBox(height: 10),

          TexteTraduit(
            '$nombre/5 documents déposés',
            style: const TextStyle(color: texteGris, fontSize: 13),
          ),

          const SizedBox(height: 12),

          const TexteTraduit(
            'Dossier de démonstration',
            style: TextStyle(color: texteGris, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // AFFICHER LES DOSSIERS

  Widget afficherDossiers() {
    final dossiersComplets = dossiers
        .where((d) => nombreDocuments(d) == 5)
        .length;

    return RefreshIndicator(
      color: jaunePrincipal,
      onRefresh: chargerDossiers,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              statistique(
                icone: Icons.assignment_outlined,
                titre: 'Dossiers en attente',
                nombre: dossiers.length,
                couleur: jaunePrincipal,
              ),
              const SizedBox(width: 12),
              statistique(
                icone: Icons.folder_copy_outlined,
                titre: 'Dossiers complets',
                nombre: dossiersComplets,
                couleur: Colors.greenAccent,
              ),
            ],
          ),
          const SizedBox(height: 25),
          const TexteTraduit(
            'Demandes des conducteurs',
            style: TextStyle(
              color: texteBlanc,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 18),

          if (consultationEnCours)
            const Padding(
              padding: EdgeInsets.only(bottom: 15),
              child: LinearProgressIndicator(color: jaunePrincipal),
            ),

          if (dossiers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 60),
              child: Column(
                children: [
                  Icon(Icons.folder_open, color: texteGris, size: 65),
                  SizedBox(height: 15),
                  TexteTraduit(
                    'Aucun dossier en attente',
                    style: TextStyle(color: texteGris, fontSize: 16),
                  ),
                ],
              ),
            ),

          for (final dossier in dossiers) carteDossier(dossier),

          const SizedBox(height: 10),

          const TexteTraduit(
            'Affichage limité à 50 dossiers.',
            textAlign: TextAlign.center,
            style: TextStyle(color: texteGris, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // AFFICHER LES ERREURS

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
              style: const TextStyle(color: texteBlanc, fontSize: 16),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: chargerDossiers,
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
        title: const TexteTraduit('Dossiers en attente'),
        actions: [
          IconButton(
            onPressed: chargement || consultationEnCours
                ? null
                : chargerDossiers,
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
            : afficherDossiers(),
      ),
    );
  }
}

// =====================================
// PAGE CONSULTATION DOCUMENT PRIVE
// =====================================

class DocumentPrivePage extends StatelessWidget {
  final String titre;
  final Uint8List image;
  final String uidAdmin;

  const DocumentPrivePage({
    super.key,
    required this.titre,
    required this.image,
    required this.uidAdmin,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        final sessionValide =
            snapshot.hasData &&
            snapshot.data?.uid == uidAdmin &&
            FirebaseAuth.instance.currentUser?.uid == uidAdmin;

        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: const Color(0xFFD9B451),
            title: TexteTraduit(titre),
          ),
          body: SafeArea(
            child: !sessionValide
                ? const Center(
                    child: TexteTraduit(
                      'Session indisponible',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: InteractiveViewer(
                            minScale: 1,
                            maxScale: 5,
                            child: Image.memory(
                              image,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return const TexteTraduit(
                                  'Image invalide',
                                  style: TextStyle(color: Colors.white),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: TexteTraduit(
                          'Document privé — Consultation administrateur',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFAAA7B0),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

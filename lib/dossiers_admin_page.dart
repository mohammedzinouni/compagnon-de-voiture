import 'configuration_api.dart' show fiftyFiftyApiUrl;
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'textes_traduits.dart';
import 'decision_admin_service.dart';

// =====================================
// PAGE DOSSIERS ADMINISTRATEUR
// =====================================

class DossiersAdminPage extends StatefulWidget {
  const DossiersAdminPage({super.key});

  @override
  State<DossiersAdminPage> createState() =>
      _DossiersAdminPageState();
}

class _DossiersAdminPageState
    extends State<DossiersAdminPage> {
  // =====================================
  // COULEURS FIFTYFIFTY
  // =====================================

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

  // =====================================
  // INITIALISATION
  // =====================================

  @override
  void initState() {
    super.initState();

    abonnementAuth = FirebaseAuth.instance
        .authStateChanges()
        .listen((user) {
      chargerDossiers();
    });
  }

  @override
  void dispose() {
    versionSession++;
    abonnementAuth?.cancel();
    super.dispose();
  }

  // =====================================
  // VERIFIER SESSION ADMIN
  // =====================================

  bool sessionValide(
      int version,
      String uidAdmin,
      ) {
    return mounted &&
        version == versionSession &&
        FirebaseAuth.instance.currentUser?.uid ==
            uidAdmin;
  }

  // =====================================
  // TYPE VEHICULE
  // =====================================

  bool estMoto(Map<String, dynamic> dossier) {
    return dossier['typeVehicule'] == 'moto';
  }

  // =====================================
  // DOCUMENTS REQUIS
  // =====================================

  Map<String, String> documentsRequis(
      Map<String, dynamic> dossier,
      ) {
    return {
      for (final document
      in nomsDocuments.entries)
        if (!estMoto(dossier) ||
            document.key != 'permis')
          document.key: document.value,
    };
  }

  // =====================================
  // NOMBRE DOCUMENTS OBLIGATOIRES
  // =====================================

  int nombreDocumentsRequis(
      Map<String, dynamic> dossier,
      ) {
    return documentsRequis(dossier).length;
  }

  // =====================================
  // COMPTER DOCUMENTS DEPOSES
  // =====================================

  int nombreDocuments(
      Map<String, dynamic> dossier,
      ) {
    final documents = dossier['documents'];

    if (documents is! Map) return 0;

    return documentsRequis(dossier)
        .keys
        .where(
          (categorie) =>
      documents[categorie] == true,
    )
        .length;
  }

  // =====================================
  // VERIFIER DOSSIER COMPLET
  // =====================================

  bool dossierComplet(
      Map<String, dynamic> dossier,
      ) {
    final type = dossier['typeVehicule'];

    if (type != 'moto' && type != 'voiture') {
      return false;
    }

    final requis = nombreDocumentsRequis(
      dossier,
    );

    final nombre = nombreDocuments(dossier);

    return dossier['modeDemo'] == true &&
        dossier['statut'] == 'en_attente' &&
        dossier['dossierComplet'] == true &&
        dossier['nombreDocumentsRequis'] ==
            requis &&
        nombre == requis;
  }

  // =====================================
  // CHARGER DOSSIERS
  // =====================================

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
      final utilisateur =
          FirebaseAuth.instance.currentUser;

      if (utilisateur == null) {
        throw Exception(
          'Utilisateur non connecté',
        );
      }

      final uidInitial = utilisateur.uid;

      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Token Firebase introuvable',
        );
      }

      if (!sessionValide(version, uidInitial)) {
        return;
      }

      final response = await http
          .get(
        Uri.parse(
          '$adresseApi/admin/dossiers',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      )
          .timeout(const Duration(seconds: 20));

      if (!sessionValide(version, uidInitial)) {
        return;
      }

      if (response.statusCode == 401) {
        throw Exception(
          'Session non autorisée',
        );
      }

      if (response.statusCode == 403) {
        throw Exception(
          'Accès administrateur interdit',
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Erreur serveur : ${response.statusCode}',
        );
      }

      final resultat = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (resultat is! Map<String, dynamic> ||
          resultat['uid'] != uidInitial ||
          resultat['dossiers'] is! List) {
        throw Exception(
          'Réponse serveur invalide',
        );
      }

      final nouveauxDossiers =
      <Map<String, dynamic>>[];

      for (final dossier
      in resultat['dossiers']) {
        if (dossier is! Map<String, dynamic> ||
            dossier['uid'] is! String ||
            dossier['statut'] != 'en_attente' ||
            dossier['modeDemo'] != true ||
            dossier['documents'] is! Map) {
          continue;
        }

        final type = dossier['typeVehicule'];

        if (type != 'moto' &&
            type != 'voiture') {
          throw Exception(
            'Type de véhicule absent. '
                'Vérifiez la version du serveur.',
          );
        }

        nouveauxDossiers.add(dossier);
      }

      setState(() {
        dossiers = nouveauxDossiers;
      });
    } catch (e) {
      if (!mounted ||
          version != versionSession) {
        return;
      }

      setState(() {
        dossiers = [];

        erreur = e is TimeoutException
            ? 'Le serveur ne répond pas'
            : e.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });
    } finally {
      if (mounted &&
          version == versionSession) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // =====================================
  // MESSAGE ADMINISTRATEUR
  // =====================================

  void afficherMessage(
      String texte, {
        Color couleur = carteNoire,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: couleur,
        content: TexteTraduit(texte),
      ),
    );
  }

  // =====================================
  // CONSULTER DOCUMENT PRIVE
  // =====================================

  Future<void> consulterDocument(
      String uid,
      String categorie,
      String titre,
      ) async {
    if (consultationEnCours || chargement) {
      return;
    }

    final utilisateur =
        FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final version = versionSession;
    final uidAdmin = utilisateur.uid;

    setState(() {
      consultationEnCours = true;
    });

    final client = http.Client();

    try {
      final token =
      await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Token Firebase introuvable',
        );
      }

      if (!sessionValide(version, uidAdmin)) {
        return;
      }

      final adresse = Uri.parse(
        adresseApi,
      ).replace(
        pathSegments: [
          'admin',
          'dossiers',
          uid,
          'documents',
          categorie,
        ],
      );

      final requete = http.Request(
        'GET',
        adresse,
      );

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
        throw Exception(
          'Document introuvable',
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Erreur serveur : ${response.statusCode}',
        );
      }

      final type = response
          .headers['content-type']
          ?.split(';')
          .first
          .trim();

      if (type != 'image/jpeg' &&
          type != 'image/png') {
        throw Exception(
          'Format du document invalide',
        );
      }

      const tailleMax = 2000000;

      if ((response.contentLength ?? 0) >
          tailleMax) {
        throw Exception(
          'Document trop volumineux',
        );
      }

      final octets = <int>[];

      await for (final bloc
      in response.stream.timeout(
        const Duration(seconds: 20),
      )) {
        if (octets.length + bloc.length >
            tailleMax) {
          throw Exception(
            'Document trop volumineux',
          );
        }

        octets.addAll(bloc);
      }

      if (octets.isEmpty) {
        throw Exception('Document vide');
      }

      if (!mounted ||
          !sessionValide(version, uidAdmin)) {
        return;
      }

      final image = Uint8List.fromList(octets);

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DocumentPrivePage(
            titre: titre,
            image: image,
            uidAdmin: uidAdmin,
          ),
        ),
      );
    } catch (e) {
      if (!sessionValide(version, uidAdmin)) {
        return;
      }

      afficherMessage(
        e is TimeoutException
            ? 'Le serveur ne répond pas'
            : e.toString().replaceFirst(
          'Exception: ',
          '',
        ),
      );
    } finally {
      client.close();

      if (mounted &&
          version == versionSession) {
        setState(() {
          consultationEnCours = false;
        });
      }
    }
  }

  // =====================================
  // DECISION ADMINISTRATEUR
  // =====================================

  Future<void> traiterDecision(
      Map<String, dynamic> dossier,
      String decision,
      ) async {
    if (consultationEnCours || chargement) {
      return;
    }

    if (decision != 'accepte' &&
        decision != 'refuse') {
      return;
    }

    final accepter = decision == 'accepte';

    if (accepter && !dossierComplet(dossier)) {
      afficherMessage('Dossier incomplet');
      return;
    }

    final utilisateur =
        FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final uid = dossier['uid'] as String;

    final uidAdmin = utilisateur.uid;

    final version = versionSession;

    String motif = '';

    setState(() {
      consultationEnCours = true;
    });

    try {
      final confirmer = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          String? erreurMotif;

          return StatefulBuilder(
            builder: (context, actualiser) {
              return AlertDialog(
                backgroundColor: carteNoire,

                title: TexteTraduit(
                  accepter
                      ? 'Accepter le dossier'
                      : 'Refuser le dossier',
                  style: const TextStyle(
                    color: texteBlanc,
                  ),
                ),

                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize:
                    MainAxisSize.min,
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      TexteTraduit(
                        estMoto(dossier)
                            ? 'Dossier Moto'
                            : 'Dossier Voiture',
                        style: const TextStyle(
                          color: jaunePrincipal,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 16),

                      if (accepter)
                        const TexteTraduit(
                          'Confirmer la validation de ce dossier de démonstration ?',
                          style: TextStyle(
                            color: texteBlanc,
                          ),
                        ),

                      if (!accepter)
                        TextField(
                          maxLines: 4,
                          maxLength: 500,
                          style: const TextStyle(
                            color: texteBlanc,
                          ),
                          onChanged: (valeur) {
                            motif = valeur.trim();

                            if (erreurMotif != null) {
                              actualiser(() {
                                erreurMotif = null;
                              });
                            }
                          },
                          decoration:
                          InputDecoration(
                            hintText:
                            'Motif du refus',
                            hintStyle:
                            const TextStyle(
                              color: texteGris,
                            ),
                            errorText:
                            erreurMotif,
                            border:
                            const OutlineInputBorder(),
                          ),
                        ),
                    ],
                  ),
                ),

                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(
                        dialogContext,
                        false,
                      );
                    },
                    child: const TexteTraduit(
                      'Annuler',
                      style: TextStyle(
                        color: texteGris,
                      ),
                    ),
                  ),

                  TextButton(
                    onPressed: () {
                      if (!accepter &&
                          motif.isEmpty) {
                        actualiser(() {
                          erreurMotif =
                          'Motif obligatoire';
                        });

                        return;
                      }

                      Navigator.pop(
                        dialogContext,
                        true,
                      );
                    },
                    child: TexteTraduit(
                      accepter
                          ? 'Accepter'
                          : 'Refuser',
                      style: TextStyle(
                        color: accepter
                            ? Colors.greenAccent
                            : Colors.redAccent,
                        fontWeight:
                        FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!sessionValide(version, uidAdmin) ||
          confirmer != true) {
        return;
      }

      await DecisionAdminService.envoyerDecision(
        uidConducteur: uid,
        uidAdmin: uidAdmin,
        decision: decision,
        motif: motif,
      );

      if (!sessionValide(version, uidAdmin)) {
        return;
      }

      afficherMessage(
        accepter
            ? 'Dossier accepté avec succès'
            : 'Dossier refusé',
        couleur: accepter
            ? Colors.green.shade700
            : Colors.red.shade700,
      );

      await chargerDossiers();
    } catch (e) {
      if (!sessionValide(version, uidAdmin)) {
        return;
      }

      afficherMessage(
        e.toString().replaceFirst(
          'Exception: ',
          '',
        ),
      );
    } finally {
      if (mounted &&
          version == versionSession) {
        setState(() {
          consultationEnCours = false;
        });
      }
    }
  }

  // =====================================
  // BOUTONS ACCEPTER ET REFUSER
  // =====================================

  Widget boutonsDecision(
      Map<String, dynamic> dossier,
      ) {
    final complet = dossierComplet(dossier);

    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed:
            consultationEnCours || !complet
                ? null
                : () => traiterDecision(
              dossier,
              'accepte',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor:
              Colors.green.shade700,
              foregroundColor: Colors.white,
              disabledBackgroundColor:
              Colors.white12,
              disabledForegroundColor:
              texteGris,
            ),
            icon: const Icon(
              Icons.check,
              size: 18,
            ),
            label: const TexteTraduit(
              'Accepter',
            ),
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: ElevatedButton.icon(
            onPressed: consultationEnCours
                ? null
                : () => traiterDecision(
              dossier,
              'refuse',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor:
              Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(
              Icons.close,
              size: 18,
            ),
            label: const TexteTraduit(
              'Refuser',
            ),
          ),
        ),
      ],
    );
  }

  // =====================================
  // STATISTIQUES
  // =====================================

  Widget statistique({
    required String titre,
    required int nombre,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: carteNoire,
          borderRadius:
          BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white12,
          ),
        ),
        child: Column(
          children: [
            Text(
              '$nombre',
              style: const TextStyle(
                color: jaunePrincipal,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 5),

            TexteTraduit(
              titre,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: texteGris,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // LIGNE DOCUMENT
  // =====================================

  Widget ligneDocument({
    required String uid,
    required String categorie,
    required String titre,
    required bool present,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 5,
      ),
      child: Row(
        children: [
          Icon(
            present
                ? Icons.check_circle_outline
                : Icons.cancel_outlined,
            color: present
                ? Colors.greenAccent
                : Colors.redAccent,
            size: 22,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: TexteTraduit(
              titre,
              style: const TextStyle(
                color: texteBlanc,
                fontSize: 14,
              ),
            ),
          ),

          IconButton(
            onPressed:
            !present || consultationEnCours
                ? null
                : () => consulterDocument(
              uid,
              categorie,
              titre,
            ),
            icon: Icon(
              Icons.visibility_outlined,
              color: present
                  ? jaunePrincipal
                  : texteGris,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // CARTE DOSSIER MOTO OU VOITURE
  // =====================================

  Widget carteDossier(
      Map<String, dynamic> dossier,
      ) {
    final uid = dossier['uid'] as String;

    final uidCourt = uid.length > 10
        ? '${uid.substring(0, 10)}...'
        : uid;

    final moto = estMoto(dossier);

    final nombre = nombreDocuments(dossier);

    final requis = nombreDocumentsRequis(
      dossier,
    );

    final complet = dossierComplet(dossier);

    final documents = dossier['documents'] as Map;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white12,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor:
                const Color(0xFF29251C),
                child: Icon(
                  moto
                      ? Icons.two_wheeler
                      : Icons.directions_car,
                  color: jaunePrincipal,
                  size: 29,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    TexteTraduit(
                      moto
                          ? 'Conducteur Moto'
                          : 'Conducteur Voiture',
                      style: const TextStyle(
                        color: texteBlanc,
                        fontSize: 17,
                        fontWeight:
                        FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      'ID : $uidCourt',
                      style: const TextStyle(
                        color: texteGris,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                complet
                    ? Icons.verified_outlined
                    : Icons.pending_outlined,
                color: complet
                    ? Colors.greenAccent
                    : Colors.orange,
              ),
            ],
          ),

          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF29251C),
              borderRadius:
              BorderRadius.circular(12),
            ),
            child: const TexteTraduit(
              'En attente de validation',
              style: TextStyle(
                color: jaunePrincipal,
                fontSize: 12,
              ),
            ),
          ),

          const SizedBox(height: 16),

          const Divider(color: Colors.white12),

          const SizedBox(height: 10),

          const TexteTraduit(
            'Documents déposés',
            style: TextStyle(
              color: texteBlanc,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          // DOCUMENTS DYNAMIQUES

          for (final document
          in documentsRequis(dossier).entries)
            ligneDocument(
              uid: uid,
              categorie: document.key,
              titre: document.value,
              present:
              documents[document.key] == true,
            ),

          const SizedBox(height: 16),

          // PROGRESSION 4/4 OU 5/5

          ClipRRect(
            borderRadius:
            BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: nombre / requis,
              minHeight: 7,
              backgroundColor: Colors.white12,
              color: complet
                  ? Colors.greenAccent
                  : jaunePrincipal,
            ),
          ),

          const SizedBox(height: 10),

          TexteTraduit(
            '$nombre/$requis documents déposés',
            style: TextStyle(
              color: complet
                  ? Colors.greenAccent
                  : jaunePrincipal,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          boutonsDecision(dossier),
        ],
      ),
    );
  }

  // =====================================
  // AFFICHER DOSSIERS
  // =====================================

  Widget afficherDossiers() {
    final dossiersComplets =
        dossiers.where(dossierComplet).length;

    return RefreshIndicator(
      color: jaunePrincipal,
      backgroundColor: carteNoire,
      onRefresh: () async {
        if (!consultationEnCours) {
          await chargerDossiers();
        }
      },
      child: ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const TexteTraduit(
            'Vérification des conducteurs',
            style: TextStyle(
              color: texteBlanc,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              statistique(
                titre: 'Dossiers en attente',
                nombre: dossiers.length,
              ),

              const SizedBox(width: 12),

              statistique(
                titre: 'Dossiers complets',
                nombre: dossiersComplets,
              ),
            ],
          ),

          const SizedBox(height: 25),

          const TexteTraduit(
            'Dossiers de démonstration uniquement',
            style: TextStyle(
              color: jaunePrincipal,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 20),

          if (dossiers.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 70),
              child: Column(
                children: [
                  Icon(
                    Icons.folder_open,
                    color: texteGris,
                    size: 65,
                  ),

                  SizedBox(height: 15),

                  TexteTraduit(
                    'Aucun dossier en attente',
                    style: TextStyle(
                      color: texteGris,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),

          for (final dossier in dossiers)
            carteDossier(dossier),

          const SizedBox(height: 15),

          const TexteTraduit(
            'Affichage limité à 50 dossiers.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: texteGris,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // AFFICHER ERREUR
  // =====================================

  Widget afficherErreur() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.redAccent,
              size: 65,
            ),

            const SizedBox(height: 15),

            TexteTraduit(
              erreur ??
                  'Impossible de charger les dossiers',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: texteBlanc,
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: chargerDossiers,
              style: ElevatedButton.styleFrom(
                backgroundColor: jaunePrincipal,
                foregroundColor: Colors.black,
              ),
              icon: const Icon(Icons.refresh),
              label: const TexteTraduit(
                'Réessayer',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // INTERFACE PRINCIPALE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fondNoir,

      appBar: AppBar(
        backgroundColor: fondNoir,
        foregroundColor: texteBlanc,

        title: const TexteTraduit(
          'Dossiers en attente',
        ),

        actions: [
          IconButton(
            onPressed:
            chargement || consultationEnCours
                ? null
                : chargerDossiers,
            icon: const Icon(
              Icons.refresh,
              color: jaunePrincipal,
            ),
          ),
        ],
      ),

      body: SafeArea(
        child: chargement
            ? const Center(
          child: CircularProgressIndicator(
            color: jaunePrincipal,
          ),
        )
            : erreur != null
            ? afficherErreur()
            : afficherDossiers(),
      ),
    );
  }
}

// =====================================
// CONSULTATION DOCUMENT PRIVE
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
      stream: FirebaseAuth.instance
          .authStateChanges(),
      builder: (context, snapshot) {
        final sessionValide =
            snapshot.hasData &&
                snapshot.data?.uid == uidAdmin &&
                FirebaseAuth.instance.currentUser
                    ?.uid ==
                    uidAdmin;

        return Scaffold(
          backgroundColor: Colors.black,

          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor:
            const Color(0xFFD9B451),
            title: TexteTraduit(titre),
          ),

          body: SafeArea(
            child: !sessionValide
                ? const Center(
              child: TexteTraduit(
                'Session indisponible',
                style: TextStyle(
                  color: Colors.white,
                ),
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
                        errorBuilder: (
                            context,
                            error,
                            stackTrace,
                            ) {
                          return const TexteTraduit(
                            'Image invalide',
                            style: TextStyle(
                              color:
                              Colors.white,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.all(
                    20,
                  ),
                  child: TexteTraduit(
                    'Document privé — Consultation administrateur',
                    textAlign:
                    TextAlign.center,
                    style: TextStyle(
                      color: Color(
                        0xFFAAA7B0,
                      ),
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
import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'main.dart';
import 'vehicule_page.dart';

const adresseDocuments = '${fiftyFiftyApiUrl}/profil/documents';

const tailleMaxDocument = 2000000;

const titresDocuments = <String, String>{
  'cin-recto': 'Carte nationale — Recto',
  'cin-verso': 'Carte nationale — Verso',
  'permis': 'Permis de conduire',
  'carte-grise': 'Carte grise',
  'assurance': 'Attestation d’assurance',
};

const iconesDocuments = <String, IconData>{
  'cin-recto': Icons.contact_page_outlined,
  'cin-verso': Icons.contact_page_outlined,
  'permis': Icons.credit_card,
  'carte-grise': Icons.description_outlined,
  'assurance': Icons.verified_user_outlined,
};

class VerificationConducteurPage extends StatefulWidget {
  final bool proposerActivation;

  const VerificationConducteurPage({
    super.key,
    this.proposerActivation = false,
  });

  @override
  State<VerificationConducteurPage> createState() =>
      _VerificationConducteurPageState();
}

class _VerificationConducteurPageState
    extends State<VerificationConducteurPage> {
  final picker = ImagePicker();

  final uidInitial = FirebaseAuth.instance.currentUser?.uid;

  StreamSubscription<User?>? abonnement;

  Map<String, bool> documents = {
    for (final categorie in titresDocuments.keys) categorie: false,
  };

  bool chargement = true;
  bool dossierCharge = false;
  bool soumissionEnCours = false;
  bool sessionFermee = false;

  String statut = 'brouillon';
  String motifRefus = '';

  String? documentEnCours;
  String? erreur;

  // =====================================
  // INITIALISATION
  // =====================================

  @override
  void initState() {
    super.initState();

    abonnement = FirebaseAuth.instance.authStateChanges().listen((utilisateur) {
      if (!mounted) return;

      if (utilisateur?.uid != uidInitial) {
        setState(() {
          sessionFermee = true;
          dossierCharge = false;
          documents = {for (final c in titresDocuments.keys) c: false};
        });
      }
    });

    chargerDocuments();
  }

  @override
  void dispose() {
    abonnement?.cancel();
    super.dispose();
  }

  bool get sessionValide =>
      !sessionFermee &&
      uidInitial != null &&
      FirebaseAuth.instance.currentUser?.uid == uidInitial;

  bool get occupe => chargement || documentEnCours != null || soumissionEnCours;

  bool get peutModifier =>
      sessionValide && dossierCharge && !occupe && statut == 'brouillon';

  int get nombreDocuments => documents.values.where((v) => v).length;

  bool get dossierComplet => nombreDocuments == titresDocuments.length;

  // =====================================
  // TOKEN FIREBASE
  // =====================================

  Future<String> recupererToken() async {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null || !sessionValide) {
      throw Exception('Session non autorisée');
    }

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty || !sessionValide) {
      throw Exception('Session invalide');
    }

    return token;
  }

  // =====================================
  // LIRE REPONSE
  // =====================================

  Map<String, dynamic> lireReponse(http.Response response, int codeAttendu) {
    dynamic resultat;

    try {
      resultat = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw Exception('Erreur serveur : ${response.statusCode}');
    }

    if (resultat is! Map<String, dynamic>) {
      throw Exception('Réponse serveur invalide');
    }

    if (response.statusCode != codeAttendu) {
      throw Exception(
        resultat['erreur'] ?? resultat['message'] ?? 'Erreur serveur',
      );
    }

    if (resultat['uid'] != uidInitial) {
      throw Exception('Réponse non autorisée');
    }

    return resultat;
  }

  // =====================================
  // MESSAGE
  // =====================================

  void message(String texte, {bool succes = false}) {
    if (!mounted || !sessionValide) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(texte),
        backgroundColor: succes ? Colors.green : Colors.redAccent,
      ),
    );
  }

  // =====================================
  // RECUPERER DOSSIER
  // =====================================

  Future<void> chargerDocuments() async {
    if (!mounted ||
        !sessionValide ||
        documentEnCours != null ||
        soumissionEnCours) {
      return;
    }

    setState(() {
      chargement = true;
      dossierCharge = false;
      motifRefus = '';
      erreur = null;
    });

    try {
      final token = await recupererToken();

      final response = await http
          .get(
            Uri.parse(adresseDocuments),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 45));

      if (!mounted || !sessionValide) return;

      final resultat = lireReponse(response, 200);

      final recus = resultat['documents'];

      if (recus is! Map || resultat['statut'] is! String) {
        throw Exception('Dossier invalide');
      }

      final nouveauxDocuments = <String, bool>{};

      for (final c in titresDocuments.keys) {
        if (recus[c] is! bool) {
          throw Exception('Version du serveur incompatible');
        }

        nouveauxDocuments[c] = recus[c] as bool;
      }

      setState(() {
        statut = resultat['statut'] as String;
        motifRefus = resultat['motifRefus'] is String
            ? resultat['motifRefus'] as String
            : '';
        documents = nouveauxDocuments;
        dossierCharge = true;
      });
    } catch (e) {
      if (!mounted || !sessionValide) return;

      setState(() {
        erreur = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // =====================================
  // DETECTER FORMAT
  // =====================================

  String? detecterType(Uint8List image) {
    if (image.length >= 3 &&
        image[0] == 255 &&
        image[1] == 216 &&
        image[2] == 255) {
      return 'image/jpeg';
    }

    if (image.length >= 8 &&
        image[0] == 137 &&
        image[1] == 80 &&
        image[2] == 78 &&
        image[3] == 71 &&
        image[4] == 13 &&
        image[5] == 10 &&
        image[6] == 26 &&
        image[7] == 10) {
      return 'image/png';
    }

    return null;
  }

  // =====================================
  // AJOUTER DOCUMENT
  // =====================================

  Future<void> ajouterDocument(String categorie) async {
    if (!peutModifier ||
        !titresDocuments.containsKey(categorie) ||
        documents[categorie] == true) {
      return;
    }

    setState(() {
      documentEnCours = categorie;
      erreur = null;
    });

    bool actualiser = false;

    try {
      // Galerie directe, sans popup repetitif

      final fichier = await picker.pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );

      if (fichier == null) return;

      if (!mounted || !sessionValide) return;

      if (await fichier.length() > tailleMaxDocument) {
        throw Exception('Maximum 2 MB');
      }

      final image = await fichier.readAsBytes();

      if (image.isEmpty || image.length > tailleMaxDocument) {
        throw Exception('Document invalide');
      }

      final type = detecterType(image);

      if (type == null) {
        throw Exception('Formats autorisés : JPEG et PNG');
      }

      final token = await recupererToken();

      if (!mounted || !sessionValide) return;

      actualiser = true;

      final response = await http
          .post(
            Uri.parse('$adresseDocuments/$categorie'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': type,
              'Accept': 'application/json',
            },
            body: image,
          )
          .timeout(const Duration(seconds: 90));

      if (!mounted || !sessionValide) return;

      final resultat = lireReponse(response, 201);

      if (resultat['categorie'] != categorie ||
          resultat['documentEnregistre'] != true) {
        throw Exception('Enregistrement non confirmé');
      }

      message('Document enregistré', succes: true);
    } catch (e) {
      if (!mounted || !sessionValide) return;

      message(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          documentEnCours = null;
        });
      }

      if (mounted && sessionValide && actualiser) {
        await chargerDocuments();
      }
    }
  }

  // =====================================
  // SOUMETTRE LE DOSSIER
  // =====================================

  Future<void> soumettreDossier() async {
    if (!peutModifier || !dossierComplet) return;

    setState(() {
      soumissionEnCours = true;
      erreur = null;
    });

    try {
      final token = await recupererToken();

      final response = await http
          .post(
            Uri.parse('$adresseDocuments/soumettre'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 60));

      if (!mounted || !sessionValide) return;

      final resultat = lireReponse(response, 200);

      if (resultat['statut'] != 'en_attente') {
        throw Exception('Soumission non confirmée');
      }

      setState(() {
        statut = 'en_attente';
      });

      message('Dossier envoyé à l’administration', succes: true);
    } catch (e) {
      if (!mounted || !sessionValide) return;

      message(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          soumissionEnCours = false;
        });
      }

      if (mounted && sessionValide) {
        await chargerDocuments();
      }
    }
  }

  // =====================================
  // CARTE DOCUMENT
  // =====================================

  Widget carteDocument(String categorie) {
    final enregistre = documents[categorie] == true;

    final enCours = documentEnCours == categorie;

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),

        border: Border.all(
          color: enregistre
              ? Colors.greenAccent.withAlpha(100)
              : texteGris.withAlpha(50),
        ),
      ),

      child: Column(
        children: [
          Row(
            children: [
              Icon(iconesDocuments[categorie], color: jaunePrincipal, size: 32),

              const SizedBox(width: 15),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    TexteTraduit(
                      titresDocuments[categorie]!,
                      style: const TextStyle(
                        color: texteBlanc,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 6),

                    TexteTraduit(
                      enregistre ? 'Document enregistré' : 'Document à ajouter',

                      style: TextStyle(
                        color: enregistre ? Colors.greenAccent : texteGris,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                enregistre ? Icons.check_circle : Icons.radio_button_unchecked,

                color: enregistre ? Colors.greenAccent : texteGris,
              ),
            ],
          ),

          if (enCours) ...[
            const SizedBox(height: 15),

            const LinearProgressIndicator(color: jaunePrincipal),
          ] else if (!enregistre) ...[
            const SizedBox(height: 15),

            SizedBox(
              width: double.infinity,

              child: OutlinedButton.icon(
                onPressed: peutModifier
                    ? () => ajouterDocument(categorie)
                    : null,

                icon: const Icon(Icons.upload_file, color: jaunePrincipal),

                label: const TexteTraduit(
                  'Choisir depuis la galerie',
                  style: TextStyle(color: jaunePrincipal),
                ),
              ),
            ),

            const TexteTraduit(
              'JPEG ou PNG — Maximum 2 MB',
              style: TextStyle(color: texteGris, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  // =====================================
  // STATUT DU DOSSIER
  // =====================================

  Widget blocDecision() {
    if (!sessionValide || !dossierCharge) {
      return const SizedBox.shrink();
    }

    if (statut != 'accepte' && statut != 'refuse') {
      return const SizedBox.shrink();
    }

    final accepte = statut == 'accepte';

    final couleur = accepte ? Colors.greenAccent : Colors.redAccent;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 15),
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: couleur.withAlpha(100)),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Icon(
                accepte ? Icons.verified_user_outlined : Icons.error_outline,
                color: couleur,
                size: 28,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: TexteTraduit(
                  accepte ? 'Validation du dossier' : 'Motif du refus',
                  style: TextStyle(
                    color: couleur,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          TexteTraduit(
            accepte
                ? 'Votre dossier de demonstration a ete valide par administration.'
                : motifRefus.trim().isEmpty
                ? 'Motif non disponible.'
                : motifRefus,
            activer: accepte || motifRefus.trim().isEmpty,
            style: const TextStyle(color: texteBlanc, fontSize: 15),
          ),

          if (accepte && widget.proposerActivation) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: sessionValide && dossierCharge && !occupe
                  ? () => Navigator.pop(context, true)
                  : null,
              child: const TexteTraduit('Activer le mode conducteur'),
            ),
          ],
        ],
      ),
    );
  }

  Widget blocStatut() {
    String texte;
    Color couleur;
    IconData icone;

    switch (statut) {
      case 'en_attente':
        texte = 'En attente de validation';
        couleur = Colors.orangeAccent;
        icone = Icons.schedule;
        break;

      case 'accepte':
        texte = 'Dossier accepté';
        couleur = Colors.greenAccent;
        icone = Icons.check_circle;
        break;

      case 'refuse':
        texte = 'Dossier refusé';
        couleur = Colors.redAccent;
        icone = Icons.cancel_outlined;
        break;

      default:
        texte = 'Dossier en préparation';
        couleur = jaunePrincipal;
        icone = Icons.edit_document;
    }

    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),
      ),

      child: Row(
        children: [
          Icon(icone, color: couleur),

          const SizedBox(width: 12),

          Expanded(
            child: TexteTraduit(
              texte,

              style: TextStyle(color: couleur, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // INTERFACE PRINCIPALE
  // =====================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !soumissionEnCours && documentEnCours == null,

      child: Scaffold(
        backgroundColor: fondNoir,

        appBar: AppBar(
          backgroundColor: fondNoir,
          foregroundColor: texteBlanc,

          title: const TexteTraduit('Vérification conducteur'),

          actions: [
            IconButton(
              onPressed: occupe ? null : chargerDocuments,

              icon: const Icon(Icons.refresh, color: jaunePrincipal),
            ),
          ],
        ),

        body: SafeArea(
          child: !sessionValide
              ? const Center(
                  child: TexteTraduit(
                    'Session non autorisée',
                    style: TextStyle(color: texteGris),
                  ),
                )
              : chargement
              ? const Center(
                  child: CircularProgressIndicator(color: jaunePrincipal),
                )
              : ListView(
                  padding: const EdgeInsets.all(24),

                  children: [
                    const TexteTraduit(
                      'Mon dossier conducteur',

                      style: TextStyle(
                        color: texteBlanc,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 20),

                    blocStatut(),
                    blocDecision(),

                    if (widget.proposerActivation &&
                        dossierCharge &&
                        statut == 'brouillon')
                      OutlinedButton.icon(
                        onPressed: occupe
                            ? null
                            : () async {
                                await Navigator.push<void>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const VehiculePage(),
                                  ),
                                );
                                if (mounted) await chargerDocuments();
                              },
                        icon: const Icon(Icons.directions_car_outlined),
                        label: const TexteTraduit('Mon véhicule'),
                      ),

                    const SizedBox(height: 20),

                    LinearProgressIndicator(
                      value: nombreDocuments / 5,
                      color: jaunePrincipal,
                      backgroundColor: carteNoire,
                    ),

                    const SizedBox(height: 12),

                    TexteTraduit(
                      '$nombreDocuments / 5 documents',

                      style: const TextStyle(
                        color: jaunePrincipal,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 20),

                    for (final c in titresDocuments.keys) carteDocument(c),

                    const Row(
                      children: [
                        Icon(Icons.lock_outline, color: Colors.greenAccent),

                        SizedBox(width: 10),

                        Expanded(
                          child: TexteTraduit(
                            'Documents confidentiels. '
                            'Tests avec pièces fictives uniquement.',

                            style: TextStyle(color: texteGris, fontSize: 12),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    if (erreur != null) ...[
                      TexteTraduit(
                        erreur!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),

                      TextButton(
                        onPressed: chargerDocuments,
                        child: const TexteTraduit('Réessayer'),
                      ),
                    ],

                    if (statut == 'brouillon')
                      SizedBox(
                        height: 55,

                        child: ElevatedButton(
                          onPressed: peutModifier && dossierComplet
                              ? soumettreDossier
                              : null,

                          style: ElevatedButton.styleFrom(
                            backgroundColor: jaunePrincipal,
                            foregroundColor: Colors.black,

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),

                          child: soumissionEnCours
                              ? const CircularProgressIndicator(
                                  color: Colors.black,
                                )
                              : const TexteTraduit(
                                  'Soumettre mon dossier',

                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),

                    if (statut == 'en_attente')
                      const TexteTraduit(
                        'Votre dossier a été transmis. '
                        'Veuillez attendre la décision '
                        'de l’administration.',

                        textAlign: TextAlign.center,

                        style: TextStyle(color: Colors.orangeAccent),
                      ),

                    const SizedBox(height: 20),
                  ],
                ),
        ),
      ),
    );
  }
}

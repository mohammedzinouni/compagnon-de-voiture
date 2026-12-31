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

// =====================================
// DOCUMENTS
// =====================================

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

  final uidInitial =
      FirebaseAuth.instance.currentUser?.uid;

  StreamSubscription<User?>? abonnement;

  Map<String, bool> documents = {};

  bool chargement = true;
  bool dossierCharge = false;
  bool soumissionEnCours = false;
  bool sessionFermee = false;

  String statut = 'brouillon';
  String motifRefus = '';
  String typeVehicule = '';

  String? documentEnCours;
  String? erreur;

  // =====================================
  // INITIALISATION
  // =====================================

  @override
  void initState() {
    super.initState();

    abonnement = FirebaseAuth.instance
        .authStateChanges()
        .listen((utilisateur) {
      if (!mounted) return;

      if (utilisateur?.uid != uidInitial) {
        setState(() {
          sessionFermee = true;
          dossierCharge = false;
          documents = {};
          typeVehicule = '';
          motifRefus = '';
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

  // =====================================
  // CONTROLES
  // =====================================

  bool get sessionValide =>
      !sessionFermee &&
          uidInitial != null &&
          FirebaseAuth.instance.currentUser?.uid ==
              uidInitial;

  bool get occupe =>
      chargement ||
          soumissionEnCours ||
          documentEnCours != null;

  bool get peutModifier =>
      sessionValide &&
          dossierCharge &&
          !occupe &&
          statut == 'brouillon';

  bool get estMoto => typeVehicule == 'moto';

  int get nombreDocuments =>
      documents.values.where((v) => v).length;

  int get nombreDocumentsRequis =>
      documents.length;

  bool get dossierComplet =>
      documents.isNotEmpty &&
          nombreDocuments == nombreDocumentsRequis;

  double get progression {
    if (nombreDocumentsRequis == 0) {
      return 0;
    }

    return nombreDocuments /
        nombreDocumentsRequis;
  }

  // =====================================
  // RECUPERER TOKEN FIREBASE
  // =====================================

  Future<String> recupererToken() async {
    final utilisateur =
        FirebaseAuth.instance.currentUser;

    if (utilisateur == null ||
        !sessionValide) {
      throw Exception('Session non autorisée');
    }

    final token = await utilisateur.getIdToken();

    if (token == null ||
        token.isEmpty ||
        !sessionValide) {
      throw Exception('Session Firebase invalide');
    }

    return token;
  }

  // =====================================
  // LIRE REPONSE BACKEND
  // =====================================

  Map<String, dynamic> lireReponse(
      http.Response response,
      int codeAttendu,
      ) {
    dynamic resultat;

    try {
      resultat = jsonDecode(
        utf8.decode(response.bodyBytes),
      );
    } catch (_) {
      throw Exception(
        'Erreur serveur : ${response.statusCode}',
      );
    }

    if (resultat is! Map<String, dynamic>) {
      throw Exception('Réponse serveur invalide');
    }

    if (response.statusCode != codeAttendu) {
      throw Exception(
        resultat['erreur'] ??
            resultat['message'] ??
            'Erreur serveur',
      );
    }

    if (resultat['uid'] != uidInitial) {
      throw Exception('Réponse non autorisée');
    }

    return resultat;
  }

  // =====================================
  // MESSAGE UTILISATEUR
  // =====================================

  void message(
      String texte, {
        bool succes = false,
      }) {
    if (!mounted || !sessionValide) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(texte),
        backgroundColor: succes
            ? Colors.green
            : Colors.redAccent,
      ),
    );
  }

  // =====================================
  // CHARGER DOCUMENTS
  // =====================================

  Future<void> chargerDocuments() async {
    if (!mounted || !sessionValide) return;

    setState(() {
      chargement = true;
      dossierCharge = false;
      erreur = null;
    });

    try {
      final token = await recupererToken();

      if (!mounted || !sessionValide) return;

      final response = await http
          .get(
        Uri.parse(adresseDocuments),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      )
          .timeout(const Duration(seconds: 30));

      if (!mounted || !sessionValide) return;

      final resultat = lireReponse(response, 200);

      final recus = resultat['documents'];

      final type = resultat['typeVehicule'];

      if (type != 'moto' && type != 'voiture') {
        throw Exception(
          'Enregistrez votre véhicule avant la vérification.',
        );
      }

      if (recus is! Map ||
          resultat['statut'] is! String) {
        throw Exception('Dossier invalide');
      }

      // =====================================
      // DOCUMENTS SELON TYPE VEHICULE
      // =====================================

      final nouveauxDocuments = <String, bool>{};

      for (final categorie
      in titresDocuments.keys) {
        if (type == 'moto' &&
            categorie == 'permis') {
          continue;
        }

        if (recus[categorie] is! bool) {
          throw Exception(
            'Version du serveur incompatible',
          );
        }

        nouveauxDocuments[categorie] =
        recus[categorie] as bool;
      }

      final nombreAttendu =
      type == 'moto' ? 4 : 5;

      if (nouveauxDocuments.length !=
          nombreAttendu ||
          resultat['nombreDocumentsRequis'] !=
              nombreAttendu) {
        throw Exception(
          'Nombre de documents incorrect',
        );
      }

      setState(() {
        typeVehicule = type as String;

        statut = resultat['statut'] as String;

        motifRefus =
        resultat['motifRefus'] is String
            ? resultat['motifRefus'] as String
            : '';

        documents = nouveauxDocuments;

        dossierCharge = true;
        erreur = null;
      });
    } catch (e) {
      if (!mounted || !sessionValide) return;

      setState(() {
        erreur = e
            .toString()
            .replaceFirst('Exception: ', '');

        dossierCharge = false;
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
  // DETECTER FORMAT IMAGE
  // =====================================

  String? detecterType(Uint8List image) {
    if (image.length >= 3 &&
        image[0] == 255 &&
        image[1] == 216 &&
        image[2] == 255) {
      return 'image/jpeg';
    }

    const signaturePng = [
      137,
      80,
      78,
      71,
      13,
      10,
      26,
      10,
    ];

    if (image.length >= 8 &&
        List.generate(
          8,
              (i) => image[i] == signaturePng[i],
        ).every((v) => v)) {
      return 'image/png';
    }

    return null;
  }

  // =====================================
  // AJOUTER DOCUMENT
  // =====================================

  Future<void> ajouterDocument(
      String categorie,
      ) async {
    if (!peutModifier ||
        !documents.containsKey(categorie) ||
        documents[categorie] == true) {
      return;
    }

    if (estMoto && categorie == 'permis') {
      return;
    }

    bool actualiser = false;

    setState(() {
      documentEnCours = categorie;
      erreur = null;
    });

    try {
      final fichier = await picker.pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );

      if (fichier == null) return;

      if (!mounted || !sessionValide) return;

      if (await fichier.length() >
          tailleMaxDocument) {
        throw Exception('Maximum 2 MB');
      }

      final image = await fichier.readAsBytes();

      if (image.isEmpty ||
          image.length > tailleMaxDocument) {
        throw Exception('Document invalide');
      }

      final typeImage = detecterType(image);

      if (typeImage == null) {
        throw Exception(
          'Formats autorisés : JPEG et PNG',
        );
      }

      final token = await recupererToken();

      if (!mounted || !sessionValide) return;

      actualiser = true;

      final response = await http
          .post(
        Uri.parse(
          '$adresseDocuments/$categorie',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': typeImage,
          'Accept': 'application/json',
        },
        body: image,
      )
          .timeout(const Duration(seconds: 90));

      if (!mounted || !sessionValide) return;

      final resultat = lireReponse(
        response,
        201,
      );

      if (resultat['categorie'] != categorie ||
          resultat['documentEnregistre'] !=
              true) {
        throw Exception(
          'Enregistrement non confirmé',
        );
      }

      message(
        'Document enregistré',
        succes: true,
      );
    } catch (e) {
      if (!mounted || !sessionValide) return;

      message(
        e.toString().replaceFirst(
          'Exception: ',
          '',
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          documentEnCours = null;
        });
      }

      if (mounted &&
          sessionValide &&
          actualiser) {
        await chargerDocuments();
      }
    }
  }

  // =====================================
  // SOUMETTRE DOSSIER
  // =====================================

  Future<void> soumettreDossier() async {
    if (!peutModifier || !dossierComplet) {
      return;
    }

    setState(() {
      soumissionEnCours = true;
      erreur = null;
    });

    try {
      final token = await recupererToken();

      if (!mounted || !sessionValide) return;

      final response = await http
          .post(
        Uri.parse(
          '$adresseDocuments/soumettre',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      )
          .timeout(const Duration(seconds: 60));

      if (!mounted || !sessionValide) return;

      final resultat = lireReponse(
        response,
        200,
      );

      if (resultat['statut'] != 'en_attente') {
        throw Exception(
          'Soumission non confirmée',
        );
      }

      setState(() {
        statut = 'en_attente';
      });

      message(
        'Dossier envoyé avec succès',
        succes: true,
      );
    } catch (e) {
      if (!mounted || !sessionValide) return;

      message(
        e.toString().replaceFirst(
          'Exception: ',
          '',
        ),
      );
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
  // CARTE TYPE VEHICULE
  // =====================================

  Widget carteVehicule() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: jaunePrincipal,
        ),
      ),
      child: Row(
        children: [
          Icon(
            estMoto
                ? Icons.two_wheeler
                : Icons.directions_car_rounded,
            color: jaunePrincipal,
            size: 38,
          ),

          const SizedBox(width: 16),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                TexteTraduit(
                  estMoto ? 'Moto' : 'Voiture',
                  style: const TextStyle(
                    color: texteBlanc,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 5),

                TexteTraduit(
                  estMoto
                      ? '4 documents obligatoires'
                      : '5 documents obligatoires',
                  style: const TextStyle(
                    color: texteGris,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // CARTE DOCUMENT
  // =====================================

  Widget carteDocument(String categorie) {
    final enregistre =
        documents[categorie] == true;

    final enCours =
        documentEnCours == categorie;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: enregistre
              ? Colors.greenAccent
              : Colors.white12,
        ),
      ),
      child: Row(
        children: [
          Icon(
            iconesDocuments[categorie],
            color: jaunePrincipal,
            size: 30,
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                TexteTraduit(
                  titresDocuments[categorie]!,
                  style: const TextStyle(
                    color: texteBlanc,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                TexteTraduit(
                  enregistre
                      ? 'Document enregistré'
                      : 'JPEG ou PNG — 2 MB max',
                  style: TextStyle(
                    color: enregistre
                        ? Colors.greenAccent
                        : texteGris,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          if (enCours)
            const SizedBox(
              width: 25,
              height: 25,
              child: CircularProgressIndicator(
                color: jaunePrincipal,
                strokeWidth: 2,
              ),
            )
          else if (enregistre)
            const Icon(
              Icons.check_circle,
              color: Colors.greenAccent,
              size: 28,
            )
          else
            IconButton(
              onPressed: peutModifier
                  ? () => ajouterDocument(
                categorie,
              )
                  : null,
              icon: const Icon(
                Icons.add_a_photo_outlined,
                color: jaunePrincipal,
              ),
            ),
        ],
      ),
    );
  }

  // =====================================
  // STATUT DOSSIER
  // =====================================

  Widget blocStatut() {
    String texte;
    Color couleur;
    IconData icone;

    switch (statut) {
      case 'en_attente':
        texte = 'En attente de validation';
        couleur = Colors.orange;
        icone = Icons.hourglass_top_rounded;
        break;

      case 'accepte':
        texte = 'Dossier accepté';
        couleur = Colors.greenAccent;
        icone = Icons.verified_outlined;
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: couleur),
      ),
      child: Row(
        children: [
          Icon(
            icone,
            color: couleur,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: TexteTraduit(
              texte,
              style: TextStyle(
                color: couleur,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // DECISION ADMINISTRATEUR
  // =====================================

  Widget blocDecision() {
    if (statut != 'accepte' &&
        statut != 'refuse') {
      return const SizedBox.shrink();
    }

    final accepte = statut == 'accepte';

    final couleur = accepte
        ? Colors.greenAccent
        : Colors.redAccent;

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: couleur),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                accepte
                    ? Icons.verified_user_outlined
                    : Icons.error_outline,
                color: couleur,
              ),

              const SizedBox(width: 10),

              Expanded(
                child: TexteTraduit(
                  accepte
                      ? 'Validation du dossier'
                      : 'Motif du refus',
                  style: TextStyle(
                    color: couleur,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          TexteTraduit(
            accepte
                ? 'Votre dossier de démonstration a été validé.'
                : motifRefus.trim().isEmpty
                ? 'Aucun motif disponible'
                : motifRefus,
            activer:
            accepte || motifRefus.trim().isEmpty,
            style: const TextStyle(
              color: texteBlanc,
              fontSize: 14,
              height: 1.5,
            ),
          ),

          if (accepte) ...[
            const SizedBox(height: 12),

            const TexteTraduit(
              'Validation en mode démonstration uniquement.',
              style: TextStyle(
                color: texteGris,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =====================================
  // BOUTON SOUMISSION
  // =====================================

  Widget boutonSoumission() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        onPressed:
        peutModifier && dossierComplet
            ? soumettreDossier
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: jaunePrincipal,
          foregroundColor: Colors.black,
          disabledBackgroundColor: carteNoire,
          disabledForegroundColor: texteGris,
          shape: RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(16),
          ),
        ),
        child: soumissionEnCours
            ? const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            color: jaunePrincipal,
            strokeWidth: 2,
          ),
        )
            : const TexteTraduit(
          'Soumettre mon dossier',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // =====================================
  // CONTENU PRINCIPAL
  // =====================================

  Widget contenu() {
    if (!sessionValide) {
      return const Center(
        child: TexteTraduit(
          'Session non autorisée',
          style: TextStyle(color: texteGris),
        ),
      );
    }

    if (chargement) {
      return const Center(
        child: CircularProgressIndicator(
          color: jaunePrincipal,
        ),
      );
    }

    if (!dossierCharge) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: jaunePrincipal,
              ),

              const SizedBox(height: 16),

              TexteTraduit(
                erreur ??
                    'Impossible de charger le dossier',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: texteGris,
                ),
              ),

              const SizedBox(height: 16),

              TextButton(
                onPressed: chargerDocuments,
                child: const TexteTraduit(
                  'Réessayer',
                  style: TextStyle(
                    color: jaunePrincipal,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: jaunePrincipal,
      backgroundColor: carteNoire,
      onRefresh: () async {
        if (!occupe) {
          await chargerDocuments();
        }
      },
      child: ListView(
        physics:
        const AlwaysScrollableScrollPhysics(),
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

          carteVehicule(),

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

          if (statut == 'accepte' &&
              widget.proposerActivation) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: sessionValide && dossierCharge && !occupe
                  ? () => Navigator.pop(context, true)
                  : null,
              child: const TexteTraduit(
                'Activer le mode conducteur',
              ),
            ),
          ],

          const SizedBox(height: 24),

          // PROGRESSION

          ClipRRect(
            borderRadius:
            BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progression,
              minHeight: 8,
              color: dossierComplet
                  ? Colors.greenAccent
                  : jaunePrincipal,
              backgroundColor: carteNoire,
            ),
          ),

          const SizedBox(height: 12),

          TexteTraduit(
            '$nombreDocuments / '
                '$nombreDocumentsRequis documents',
            style: const TextStyle(
              color: jaunePrincipal,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          // DOCUMENTS DYNAMIQUES

          for (final categorie in documents.keys)
            carteDocument(categorie),

          const SizedBox(height: 10),

          // CONFIDENTIALITE

          const Row(
            children: [
              Icon(
                Icons.lock_outline,
                color: Colors.greenAccent,
              ),

              SizedBox(width: 10),

              Expanded(
                child: TexteTraduit(
                  'Documents confidentiels. '
                      'Tests avec pièces fictives uniquement.',
                  style: TextStyle(
                    color: texteGris,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          const Row(
            children: [
              Icon(
                Icons.info_outline,
                color: jaunePrincipal,
              ),

              SizedBox(width: 10),

              Expanded(
                child: TexteTraduit(
                  'Ajoutez également la photo de votre véhicule dans Mon véhicule.',
                  style: TextStyle(
                    color: texteGris,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          if (statut == 'brouillon')
            boutonSoumission(),

          if (statut == 'en_attente')
            const TexteTraduit(
              'Votre dossier est en cours de vérification.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.orange,
                fontSize: 14,
              ),
            ),

          const SizedBox(height: 30),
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
      canPop: !soumissionEnCours &&
          documentEnCours == null,
      child: Scaffold(
        backgroundColor: fondNoir,

        appBar: AppBar(
          backgroundColor: fondNoir,
          foregroundColor: texteBlanc,
          title: const TexteTraduit(
            'Vérification conducteur',
          ),
          actions: [
            IconButton(
              onPressed:
              occupe ? null : chargerDocuments,
              icon: const Icon(
                Icons.refresh,
                color: jaunePrincipal,
              ),
            ),
          ],
        ),

        body: SafeArea(
          child: contenu(),
        ),
      ),
    );
  }
}
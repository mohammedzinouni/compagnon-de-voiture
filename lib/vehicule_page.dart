import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'main.dart';
import 'photo_vehicule.dart';

const adresseApiVehicule = '${fiftyFiftyApiUrl}/profil/vehicule';

class VehiculePage extends StatefulWidget {
  const VehiculePage({super.key});

  @override
  State<VehiculePage> createState() => _VehiculePageState();
}

class _VehiculePageState extends State<VehiculePage> {
  final formulaire = GlobalKey<FormState>();

  final marqueController = TextEditingController();
  final modeleController = TextEditingController();
  final couleurController = TextEditingController();

  final uidInitial = FirebaseAuth.instance.currentUser?.uid;

  String type = 'voiture';

  int nombrePlaces = 3;

  bool chargement = true;
  bool enregistrement = false;
  bool vehiculeExistant = false;
  bool profilCharge = false;
  bool photoEnCours = false;

  String? erreur;

  Map<String, dynamic>? vehiculeEnregistre;

  int versionPhoto = 0;

  @override
  void initState() {
    super.initState();
    chargerVehicule();
  }

  @override
  void dispose() {
    marqueController.dispose();
    modeleController.dispose();
    couleurController.dispose();

    super.dispose();
  }

  // =====================================
  // VERIFICATION SESSION
  // =====================================

  bool get sessionValide =>
      uidInitial != null &&
      FirebaseAuth.instance.currentUser?.uid == uidInitial;

  bool get occupe => chargement || enregistrement || photoEnCours;

  bool get peutModifier => sessionValide && profilCharge && !occupe;

  int get maximumPlaces => type == 'moto' ? 1 : 4;

  // =====================================
  // VERIFIER MODIFICATIONS NON ENREGISTREES
  // =====================================

  bool get modificationsNonEnregistrees {
    final ancien = vehiculeEnregistre;

    if (ancien == null) return true;

    return ancien['type'] != type ||
        ancien['marque'] != marqueController.text.trim() ||
        ancien['modele'] != modeleController.text.trim() ||
        ancien['couleur'] != couleurController.text.trim() ||
        ancien['nombrePlaces'] != nombrePlaces;
  }

  bool get peutAfficherPhoto =>
      sessionValide &&
      profilCharge &&
      vehiculeExistant &&
      !modificationsNonEnregistrees &&
      !chargement &&
      !enregistrement;

  // =====================================
  // AFFICHER MESSAGE
  // =====================================

  void afficherMessage(String texte, {bool succes = false}) {
    if (!mounted || !sessionValide) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(texte),

        backgroundColor: succes ? Colors.green : Colors.redAccent,
      ),
    );
  }

  // =====================================
  // COMMUNICATION AVEC BACKEND
  // =====================================

  Future<Map<String, dynamic>> requete(
    String methode, {
    Map<String, dynamic>? donnees,
  }) async {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null || !sessionValide) {
      throw Exception('Session non autorisée');
    }

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token introuvable');
    }

    if (!sessionValide) {
      throw Exception('Session modifiée');
    }

    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    final url = Uri.parse(adresseApiVehicule);

    final http.Response response;

    if (methode == 'GET') {
      response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 45));
    } else if (methode == 'PATCH') {
      response = await http
          .patch(url, headers: headers, body: jsonEncode(donnees))
          .timeout(const Duration(seconds: 60));
    } else {
      throw Exception('Méthode HTTP invalide');
    }

    if (!sessionValide) {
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

    if (response.statusCode != 200) {
      throw Exception(resultat['erreur'] ?? 'Erreur serveur');
    }

    if (resultat['uid'] != uidInitial) {
      throw Exception('Réponse non autorisée');
    }

    return resultat;
  }

  // =====================================
  // APPLIQUER DONNEES VEHICULE
  // =====================================

  void appliquerVehicule(dynamic vehicule) {
    if (vehicule == null) {
      vehiculeExistant = false;
      vehiculeEnregistre = null;

      type = 'voiture';
      nombrePlaces = 3;

      marqueController.clear();
      modeleController.clear();
      couleurController.clear();

      return;
    }

    if (vehicule is! Map<String, dynamic> ||
        vehicule['conducteurId'] != uidInitial ||
        vehicule['marque'] is! String ||
        vehicule['modele'] is! String ||
        vehicule['couleur'] is! String ||
        vehicule['nombrePlaces'] is! int) {
      throw Exception('Véhicule invalide');
    }

    final typeRecu = vehicule['type'];

    if (typeRecu != 'voiture' && typeRecu != 'moto') {
      throw Exception('Type de véhicule invalide');
    }

    final placesRecues = vehicule['nombrePlaces'] as int;

    if (placesRecues < 1 || placesRecues > (typeRecu == 'moto' ? 1 : 4)) {
      throw Exception('Nombre de places invalide');
    }

    type = typeRecu as String;
    nombrePlaces = placesRecues;

    marqueController.text = vehicule['marque'] as String;

    modeleController.text = vehicule['modele'] as String;

    couleurController.text = vehicule['couleur'] as String;

    vehiculeExistant = true;

    vehiculeEnregistre = Map<String, dynamic>.from(vehicule);

    versionPhoto++;
  }

  // =====================================
  // GET /profil/vehicule
  // =====================================

  Future<void> chargerVehicule() async {
    if (!mounted || enregistrement || photoEnCours) {
      return;
    }

    setState(() {
      chargement = true;
      erreur = null;
      profilCharge = false;
    });

    try {
      final resultat = await requete('GET');

      if (!mounted || !sessionValide) return;

      if (!resultat.containsKey('vehicule')) {
        throw Exception('Réponse serveur incomplète');
      }

      setState(() {
        appliquerVehicule(resultat['vehicule']);
        profilCharge = true;
      });
    } catch (e) {
      if (!mounted) return;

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
  // CHOISIR MOTO OU VOITURE
  // =====================================

  void changerType(String nouveauType) {
    if (!peutModifier || nouveauType == type) {
      return;
    }

    setState(() {
      type = nouveauType;

      if (type == 'moto') {
        nombrePlaces = 1;
      } else {
        nombrePlaces = 3;
      }
    });
  }

  // =====================================
  // PATCH /profil/vehicule
  // =====================================

  Future<void> enregistrerVehicule() async {
    if (!peutModifier) return;

    if (formulaire.currentState?.validate() != true) {
      return;
    }

    if (nombrePlaces < 1 || nombrePlaces > maximumPlaces) {
      afficherMessage('Nombre de places invalide');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      enregistrement = true;
      erreur = null;
    });

    try {
      final donnees = {
        'type': type,
        'marque': marqueController.text.trim(),
        'modele': modeleController.text.trim(),
        'couleur': couleurController.text.trim(),
        'nombrePlaces': nombrePlaces,
      };

      final resultat = await requete('PATCH', donnees: donnees);

      if (!mounted || !sessionValide) return;

      if (resultat['vehicule'] == null) {
        throw Exception('Enregistrement non confirmé');
      }

      setState(() {
        appliquerVehicule(resultat['vehicule']);
      });

      afficherMessage('Véhicule enregistré avec succès', succes: true);
    } catch (e) {
      if (!mounted || !sessionValide) return;

      setState(() {
        erreur = e.toString().replaceFirst('Exception: ', '');
      });

      afficherMessage(erreur!);
    } finally {
      if (mounted) {
        setState(() {
          enregistrement = false;
        });
      }
    }
  }

  // =====================================
  // SELECTION TYPE VEHICULE
  // =====================================

  Widget carteType(String valeur, String titre, IconData icone) {
    final selectionne = type == valeur;

    return Expanded(
      child: InkWell(
        onTap: peutModifier ? () => changerType(valeur) : null,

        borderRadius: BorderRadius.circular(20),

        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),

          padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 12),

          decoration: BoxDecoration(
            color: selectionne ? jaunePrincipal.withAlpha(25) : carteNoire,

            borderRadius: BorderRadius.circular(20),

            border: Border.all(
              color: selectionne ? jaunePrincipal : texteGris.withAlpha(50),

              width: selectionne ? 2 : 1,
            ),
          ),

          child: Column(
            children: [
              Icon(icone, color: jaunePrincipal, size: 55),

              const SizedBox(height: 15),

              TexteTraduit(
                titre,

                style: const TextStyle(
                  color: texteBlanc,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              Icon(
                selectionne ? Icons.check_circle : Icons.radio_button_unchecked,

                color: selectionne ? jaunePrincipal : texteGris,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================
  // CHAMPS DU FORMULAIRE
  // =====================================

  Widget champ(
    TextEditingController controller,
    String titre,
    String exemple,
    IconData icone,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        TexteTraduit(
          titre,

          style: const TextStyle(
            color: texteBlanc,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),

        const SizedBox(height: 10),

        TextFormField(
          controller: controller,

          enabled: peutModifier,

          maxLength: 60,

          onChanged: (_) {
            setState(() {});
          },

          style: const TextStyle(color: texteBlanc),

          decoration: InputDecoration(
            hint: TexteTraduit(exemple),

            hintStyle: const TextStyle(color: texteGris),

            prefixIcon: Icon(icone, color: jaunePrincipal),

            counterText: '',

            filled: true,
            fillColor: carteNoire,

            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),

              borderSide: BorderSide.none,
            ),

            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),

              borderSide: const BorderSide(color: jaunePrincipal),
            ),
          ),

          validator: (valeur) {
            if (valeur == null || valeur.trim().isEmpty) {
              return traduireValidation('$titre obligatoire');
            }

            if (valeur.trim().length > 60) {
              return traduireValidation('$titre trop long');
            }

            return null;
          },
        ),
      ],
    );
  }

  // =====================================
  // SELECTION NOMBRE DE PLACES
  // =====================================

  Widget selectionPlaces() {
    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: carteNoire,

        borderRadius: BorderRadius.circular(20),
      ),

      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                const TexteTraduit(
                  'Places passagers',

                  style: TextStyle(
                    color: texteBlanc,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                TexteTraduit(
                  'Maximum $maximumPlaces',

                  style: const TextStyle(color: texteGris, fontSize: 12),
                ),
              ],
            ),
          ),

          IconButton(
            onPressed: peutModifier && nombrePlaces > 1
                ? () {
                    setState(() {
                      nombrePlaces--;
                    });
                  }
                : null,

            icon: const Icon(
              Icons.remove_circle_outline,
              color: jaunePrincipal,
            ),
          ),

          TexteTraduit(
            '$nombrePlaces',

            style: const TextStyle(
              color: texteBlanc,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),

          IconButton(
            onPressed: peutModifier && nombrePlaces < maximumPlaces
                ? () {
                    setState(() {
                      nombrePlaces++;
                    });
                  }
                : null,

            icon: const Icon(Icons.add_circle_outline, color: jaunePrincipal),
          ),
        ],
      ),
    );
  }

  // =====================================
  // SECTION PHOTO VEHICULE
  // =====================================

  Widget sectionPhoto() {
    if (peutAfficherPhoto) {
      return PhotoVehicule(
        key: ValueKey('$uidInitial-$versionPhoto'),

        uid: uidInitial!,

        onOccupationChanged: (valeur) {
          if (!mounted) return;

          setState(() {
            photoEnCours = valeur;
          });
        },
      );
    }

    // VEHICULE PAS ENCORE ENREGISTRE

    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(20),
      ),

      child: const Column(
        children: [
          Icon(Icons.photo_camera_outlined, color: jaunePrincipal, size: 42),

          SizedBox(height: 12),

          TexteTraduit(
            'Photo du véhicule',

            style: TextStyle(
              color: texteBlanc,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),

          SizedBox(height: 10),

          TexteTraduit(
            'Enregistrez les informations du véhicule '
            'avant d’ajouter sa photo.',

            textAlign: TextAlign.center,

            style: TextStyle(color: texteGris),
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
      canPop: !enregistrement && !photoEnCours,

      child: Scaffold(
        backgroundColor: fondNoir,

        appBar: AppBar(
          backgroundColor: fondNoir,
          foregroundColor: texteBlanc,

          title: const TexteTraduit('Mon véhicule'),

          actions: [
            IconButton(
              onPressed: occupe ? null : chargerVehicule,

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
              : Form(
                  key: formulaire,

                  child: ListView(
                    padding: const EdgeInsets.all(24),

                    children: [
                      TexteTraduit(
                        vehiculeExistant
                            ? 'Modifier mon véhicule'
                            : 'Ajouter mon véhicule',

                        style: const TextStyle(
                          color: texteBlanc,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      const TexteTraduit(
                        'Choisissez votre moyen de transport.',

                        style: TextStyle(color: texteGris),
                      ),

                      const SizedBox(height: 25),

                      // TYPE DU VEHICULE
                      Row(
                        children: [
                          carteType(
                            'voiture',
                            'Voiture',
                            Icons.directions_car_outlined,
                          ),

                          const SizedBox(width: 15),

                          carteType('moto', 'Moto', Icons.two_wheeler),
                        ],
                      ),

                      const SizedBox(height: 30),

                      // MARQUE
                      champ(
                        marqueController,
                        'Marque',

                        type == 'voiture' ? 'Ex : Renault' : 'Ex : Yamaha',

                        Icons.business_outlined,
                      ),

                      const SizedBox(height: 20),

                      // MODELE
                      champ(
                        modeleController,
                        'Modèle',

                        type == 'voiture' ? 'Ex : Clio' : 'Ex : NMAX',

                        Icons.directions_car_outlined,
                      ),

                      const SizedBox(height: 20),

                      // COULEUR
                      champ(
                        couleurController,
                        'Couleur',
                        'Ex : Noir',
                        Icons.palette_outlined,
                      ),

                      const SizedBox(height: 25),

                      // NOMBRE DE PLACES
                      selectionPlaces(),

                      const SizedBox(height: 25),

                      // NOUVELLE SECTION PHOTO
                      sectionPhoto(),

                      const SizedBox(height: 25),

                      // ERREURS
                      if (erreur != null) ...[
                        TexteTraduit(
                          erreur!,

                          textAlign: TextAlign.center,

                          style: const TextStyle(color: Colors.redAccent),
                        ),

                        TextButton(
                          onPressed: occupe ? null : chargerVehicule,

                          child: const TexteTraduit(
                            'Actualiser',

                            style: TextStyle(color: jaunePrincipal),
                          ),
                        ),

                        const SizedBox(height: 15),
                      ],

                      // BOUTON ENREGISTRER
                      SizedBox(
                        height: 55,

                        child: ElevatedButton(
                          onPressed: peutModifier ? enregistrerVehicule : null,

                          style: ElevatedButton.styleFrom(
                            backgroundColor: jaunePrincipal,

                            foregroundColor: Colors.black,

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),

                          child: enregistrement
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,

                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: jaunePrincipal,
                                  ),
                                )
                              : const TexteTraduit(
                                  'Enregistrer mon véhicule',

                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      if (vehiculeExistant && !modificationsNonEnregistrees)
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,

                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              color: Colors.greenAccent,
                              size: 18,
                            ),

                            SizedBox(width: 8),

                            TexteTraduit(
                              'Véhicule enregistré',

                              style: TextStyle(color: Colors.greenAccent),
                            ),
                          ],
                        ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

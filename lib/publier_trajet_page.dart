import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';
import 'langue_service.dart';

import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'carte_trajet_page.dart';
import 'etapes_trajet.dart';
import 'point_itineraire.dart';
import 'main.dart';
import 'navigation.dart';

// =====================================
// PAGE 9 : PUBLIER UN TRAJET
// =====================================

class PublierTrajetPage extends StatefulWidget {
  const PublierTrajetPage({super.key});

  @override
  State<PublierTrajetPage> createState() => _PublierTrajetPageState();
}

class _PublierTrajetPageState extends State<PublierTrajetPage> {
  final departController = TextEditingController();

  final arriveeController = TextEditingController();

  final prixController = TextEditingController();
  LatLng? departCarte;
  LatLng? destinationCarte;
  List<PointItineraire> etapes = [];

  DateTime dateChoisie = DateTime.now();

  TimeOfDay heureChoisie = TimeOfDay.now();

  int places = 1;
  int maximumPlaces = 1;
  String? typeVehicule;
  bool chargementVehicule = true;
  String? erreurVehicule;
  final uidInitial = FirebaseAuth.instance.currentUser?.uid;

  bool get estMoto => typeVehicule == 'moto';
  bool get sessionValide =>
      uidInitial != null &&
      FirebaseAuth.instance.currentUser?.uid == uidInitial;

  String tr(String fr, String en, String ar) =>
      LangueService.traduire(context, fr: fr, en: en, ar: ar);

  @override
  void initState() {
    super.initState();
    chargerVehicule();
  }

  Future<void> chargerVehicule() async {
    if (!mounted || publicationEnCours) return;
    setState(() {
      chargementVehicule = true;
      erreurVehicule = null;
      typeVehicule = null;
    });
    try {
      final utilisateur = FirebaseAuth.instance.currentUser;
      if (utilisateur == null || !sessionValide) {
        throw Exception('Session non autorisée');
      }
      final token = await utilisateur.getIdToken();
      if (token == null || token.isEmpty || !sessionValide) {
        throw Exception('Session non autorisée');
      }
      final response = await http
          .get(
            Uri.parse('${fiftyFiftyApiUrl}/profil/vehicule'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 45));
      if (!mounted || !sessionValide) return;
      final resultat = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200 ||
          resultat is! Map<String, dynamic> ||
          resultat['uid'] != uidInitial) {
        throw Exception('Impossible de charger le véhicule');
      }
      final vehicule = resultat['vehicule'];
      if (vehicule is! Map || vehicule['conducteurId'] != uidInitial) {
        throw Exception('Enregistrez votre véhicule avant de publier');
      }
      final type = vehicule['type'];
      final capacite = vehicule['nombrePlaces'];
      if ((type != 'moto' && type != 'voiture') ||
          capacite is! int ||
          capacite < 1 ||
          capacite > (type == 'moto' ? 1 : 4)) {
        throw Exception('Véhicule invalide');
      }
      setState(() {
        typeVehicule = type as String;
        maximumPlaces = capacite;
        places = capacite < 3 ? capacite : 3;
        arriveeController.clear();
        departCarte = null;
        destinationCarte = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        erreurVehicule = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => chargementVehicule = false);
    }
  }

  bool publicationEnCours = false;

  // =====================================
  // LIBERER LES CONTROLLERS
  // =====================================

  @override
  void dispose() {
    departController.dispose();
    arriveeController.dispose();
    prixController.dispose();

    super.dispose();
  }

  // =====================================
  // MESSAGE
  // =====================================

  void afficherMessage(String texte, {bool succes = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(texte),
        backgroundColor: succes ? Colors.green : null,
      ),
    );
  }

  // =====================================
  // CHOISIR LA DATE
  // =====================================

  Future<void> choisirDate() async {
    if (publicationEnCours) return;

    final maintenant = DateTime.now();

    final minimum = DateTime(maintenant.year, maintenant.month, maintenant.day);

    final resultat = await showDatePicker(
      context: context,

      initialDate: dateChoisie.isBefore(minimum) ? minimum : dateChoisie,

      firstDate: minimum,

      lastDate: DateTime(2035),
    );

    if (resultat != null && mounted) {
      setState(() {
        dateChoisie = resultat;
      });
    }
  }

  // =====================================
  // CHOISIR L'HEURE
  // =====================================

  Future<void> choisirHeure() async {
    if (publicationEnCours) return;

    final resultat = await showTimePicker(
      context: context,
      initialTime: heureChoisie,
    );

    if (resultat != null && mounted) {
      setState(() {
        heureChoisie = resultat;
      });
    }
  }

  Future<void> selectionnerSurCarte(PointCarteTrajet point) async {
    final selection = await Navigator.of(context).push<SelectionCarteTrajet>(
      MaterialPageRoute(
        builder: (_) => CarteTrajetPage(
          departInitial: departCarte,
          destinationInitiale: destinationCarte,
          pointSelectionneInitial: point,
          villeDepartInitiale: departCarte == null
              ? null
              : departController.text,
          villeDestinationInitiale: destinationCarte == null
              ? null
              : arriveeController.text,
          pourMoto: estMoto,
          quartiers: estMoto,
          etapes: etapes,
        ),
      ),
    );
    if (!mounted || selection == null) return;
    setState(() {
      if (selection.departModifie) {
        final nom = selection.villeDepartEnregistrable;
        departController.text =
            nom ?? (departCarte == null ? departController.text : '');
      }
      if (selection.destinationModifie) {
        final nom = selection.villeDestinationEnregistrable;
        arriveeController.text =
            nom ?? (destinationCarte == null ? arriveeController.text : '');
      }
      departCarte = selection.depart;
      destinationCarte = selection.destination;
    });
    if ((selection.departModifie && departController.text.trim().isEmpty) ||
        (selection.destinationModifie &&
            arriveeController.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            estMoto
                ? 'Indiquez le quartier si le nom ne peut pas être enregistré automatiquement.'
                : 'Indiquez le nom du lieu si le nom ne peut pas être enregistré automatiquement.',
          ),
        ),
      );
    }
  }

  String textePointCarte(LatLng? point) => point == null
      ? tr('Choisir sur la carte', 'Choose on map', 'اختر على الخريطة')
      : '${tr('Carte', 'Map', 'الخريطة')} : '
            '${point.latitude.toStringAsFixed(5)}, '
            '${point.longitude.toStringAsFixed(5)}';

  // =====================================
  // PUBLIER UN VRAI TRAJET
  // POST /trajets
  // =====================================

  Future<void> publierTrajet() async {
    if (publicationEnCours ||
        chargementVehicule ||
        typeVehicule == null ||
        !sessionValide) {
      return;
    }

    // 1. RECUPERER LES INFORMATIONS

    final depart = departController.text.trim();

    final arrivee = arriveeController.text.trim();

    final prixTexte = prixController.text.trim();

    final itineraire = preparerItineraire(
      depart,
      departCarte,
      etapes,
      arrivee,
      destinationCarte,
    );
    if (itineraire.isEmpty) {
      afficherMessage('Choisissez le départ et la destination sur la carte');
      return;
    }

    // 2. VERIFIER LES CHAMPS

    if (depart.isEmpty || arrivee.isEmpty || prixTexte.isEmpty) {
      afficherMessage('Veuillez remplir tous les champs');

      return;
    }

    if (depart.length > 150 || arrivee.length > 150) {
      afficherMessage('Maximum 150 caractères par lieu');

      return;
    }

    // 3. VERIFIER DEPART ET ARRIVEE

    if (!estMoto && depart.toLowerCase() == arrivee.toLowerCase()) {
      afficherMessage('Le départ et la destination doivent être différents');

      return;
    }

    // 4. VERIFIER LE PRIX

    final prix = double.tryParse(prixTexte.replaceAll(',', '.'));

    if (prix == null || !prix.isFinite || prix <= 0 || prix > 1000) {
      afficherMessage('Veuillez entrer un prix valide entre 0 et 1000 DH');

      return;
    }

    // 5. VERIFIER LE NOMBRE DE PLACES

    if (places < 1 || places > maximumPlaces || (estMoto && places != 1)) {
      afficherMessage(
        tr(
          'Nombre de places invalide',
          'Invalid seat count',
          'عدد المقاعد غير صالح',
        ),
      );

      return;
    }

    // 6. COMBINER LA DATE ET L'HEURE

    final dateDepart = DateTime(
      dateChoisie.year,
      dateChoisie.month,
      dateChoisie.day,
      heureChoisie.hour,
      heureChoisie.minute,
    );

    // VERIFIER QUE LA DATE EST FUTURE

    if (!dateDepart.isAfter(DateTime.now())) {
      afficherMessage('Choisissez une date et une heure futures');

      return;
    }

    // 7. DEMARRER LE CHARGEMENT

    setState(() {
      publicationEnCours = true;
    });

    try {
      // 8. RECUPERER UTILISATEUR CONNECTE

      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null || !sessionValide) {
        throw Exception('Vous devez vous connecter');
      }

      // 9. RECUPERER ID TOKEN FIREBASE

      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Token introuvable');
      }

      if (!mounted ||
          FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
        return;
      }

      // 10. PREPARER LES DONNEES JSON

      final donnees = {
        'depart': depart,

        'destination': arrivee,

        'dateDepart': dateDepart.toUtc().toIso8601String(),

        'prix': prix,

        'placesTotales': places,
        'itineraire': itineraire,
      };

      // 11. ENVOYER LA REQUETE AU SERVEUR DART

      final response = await http
          .post(
            Uri.parse('${fiftyFiftyApiUrl}/trajets'),

            headers: {
              'Authorization': 'Bearer $token',

              'Content-Type': 'application/json',

              'Accept': 'application/json',
            },

            body: jsonEncode(donnees),
          )
          .timeout(const Duration(seconds: 45));

      if (!mounted ||
          FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
        return;
      }

      // 12. RECUPERER LA REPONSE DU SERVEUR

      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is! Map<String, dynamic>) {
        throw Exception('Réponse serveur invalide');
      }

      // 13. VERIFIER LES ERREURS

      if (response.statusCode == 401) {
        throw Exception('Session non valide. Reconnectez-vous.');
      }

      if (response.statusCode == 403) {
        throw Exception(resultat['erreur'] ?? 'Publication non autorisée');
      }

      if (response.statusCode == 404) {
        throw Exception('Profil utilisateur introuvable');
      }

      if (response.statusCode != 201) {
        throw Exception(resultat['erreur'] ?? 'Erreur de publication');
      }

      // 14. VERIFIER LA CREATION DU TRAJET

      if (resultat['trajetId'] is! String ||
          (resultat['trajetId'] as String).isEmpty ||
          resultat['conducteurId'] != utilisateur.uid) {
        throw Exception('Publication non confirmée');
      }

      // 15. MESSAGE DE SUCCES

      afficherMessage('Trajet publié avec succès', succes: true);

      // 16. VIDER LE FORMULAIRE

      departController.clear();

      arriveeController.clear();

      prixController.clear();

      setState(() {
        departCarte = null;
        destinationCarte = null;
        etapes = [];
        places = maximumPlaces < 3 ? maximumPlaces : 3;

        dateChoisie = DateTime.now();

        heureChoisie = TimeOfDay.now();
      });
    } on TimeoutException {
      if (!mounted) return;

      afficherMessage('Délai dépassé. Vérifiez Firestore avant de réessayer.');
    } catch (e) {
      if (!mounted) return;

      afficherMessage(
        'Publication impossible : '
        '${e.toString().replaceFirst('Exception: ', '')}',
      );
    } finally {
      if (mounted) {
        setState(() {
          publicationEnCours = false;
        });
      }
    }
  }

  // =====================================
  // CHAMP DE TEXTE
  // =====================================

  Widget champ(
    String titre,
    IconData icone,
    TextEditingController controller, {
    TextInputType clavier = TextInputType.text,
    PointCarteTrajet? pointCarte,
  }) {
    final coordonnees = pointCarte == PointCarteTrajet.depart
        ? departCarte
        : pointCarte == PointCarteTrajet.destination
        ? destinationCarte
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),

      child: TextField(
        controller: controller,

        enabled: !publicationEnCours,

        keyboardType: clavier,

        style: const TextStyle(color: texteBlanc, fontSize: 16),

        decoration: InputDecoration(
          label: TexteTraduit(titre),

          labelStyle: const TextStyle(color: texteGris),

          prefixIcon: Icon(icone, color: jaunePrincipal),
          helperText: coordonnees == null ? null : textePointCarte(coordonnees),
          helperStyle: const TextStyle(color: jaunePrincipal),
          suffixIcon: pointCarte == null
              ? null
              : IconButton(
                  tooltip: tr(
                    'Choisir sur la carte',
                    'Choose on map',
                    'اختر على الخريطة',
                  ),
                  onPressed: publicationEnCours
                      ? null
                      : () => selectionnerSurCarte(pointCarte),
                  icon: Icon(
                    Icons.map_outlined,
                    color: coordonnees == null ? texteGris : jaunePrincipal,
                  ),
                ),

          filled: true,

          fillColor: carteNoire,

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),

            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  // =====================================
  // DESIGN
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fondNoir,

      bottomNavigationBar: AbsorbPointer(
        absorbing: publicationEnCours,

        child: const BarreNavigation(selection: 2),
      ),

      body: SafeArea(
        child: !sessionValide
            ? const Center(child: TexteTraduit('Session non autorisée'))
            : chargementVehicule
            ? const Center(
                child: CircularProgressIndicator(color: jaunePrincipal),
              )
            : typeVehicule == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TexteTraduit(
                        erreurVehicule ?? 'Véhicule invalide',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: chargerVehicule,
                        child: const TexteTraduit('Réessayer'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 25,
                ),

                children: [
                  // TITRE

                  const TexteTraduit(
                    'Publier un trajet',

                    style: TextStyle(
                      color: texteBlanc,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 5),

                  const TexteTraduit(
                    'Partagez vos frais de gasoil',

                    style: TextStyle(color: texteGris, fontSize: 14),
                  ),

                  const SizedBox(height: 30),

                  Row(
                    children: [
                      Icon(
                        estMoto
                            ? Icons.two_wheeler
                            : Icons.directions_car_outlined,
                        color: jaunePrincipal,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          estMoto
                              ? tr(
                                  'Moto — Oujda',
                                  'Motorcycle — Oujda',
                                  'دراجة نارية — وجدة',
                                )
                              : tr('Voiture', 'Car', 'سيارة'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (estMoto) ...[
                    ListTile(
                      tileColor: carteNoire,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      leading: const Icon(
                        Icons.location_city,
                        color: jaunePrincipal,
                      ),
                      title: Text(tr('Ville', 'City', 'المدينة')),
                      subtitle: const Text('Oujda'),
                      trailing: const Icon(
                        Icons.lock_outline,
                        color: texteGris,
                      ),
                    ),
                    const SizedBox(height: 13),
                    champ(
                      tr(
                        'Quartier de départ',
                        'Pickup neighbourhood',
                        'عنوان الانطلاق',
                      ),
                      Icons.radio_button_checked,
                      departController,
                      pointCarte: PointCarteTrajet.depart,
                    ),
                    champ(
                      tr(
                        'Quartier de destination',
                        'Destination neighbourhood',
                        'عنوان الوجهة',
                      ),
                      Icons.location_on_outlined,
                      arriveeController,
                      pointCarte: PointCarteTrajet.destination,
                    ),
                  ] else ...[
                    champ(
                      'Ville de départ',
                      Icons.radio_button_checked,
                      departController,
                      pointCarte: PointCarteTrajet.depart,
                    ),
                    champ(
                      "Ville d'arrivée",
                      Icons.location_on_outlined,
                      arriveeController,
                      pointCarte: PointCarteTrajet.destination,
                    ),
                  ],

                  EtapesTrajet(
                    etapes: etapes,
                    moto: estMoto,
                    actif: !publicationEnCours,
                    onChange: (nouvelOrdre) =>
                        setState(() => etapes = nouvelOrdre),
                  ),

                  const SizedBox(height: 10),

                  // =====================================
                  // DATE ET HEURE
                  // =====================================
                  Row(
                    children: [
                      // DATE

                      Expanded(
                        child: InkWell(
                          onTap: publicationEnCours ? null : choisirDate,

                          child: Container(
                            padding: const EdgeInsets.all(15),

                            decoration: BoxDecoration(
                              color: carteNoire,

                              borderRadius: BorderRadius.circular(18),
                            ),

                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,

                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_month,
                                      color: jaunePrincipal,
                                      size: 20,
                                    ),

                                    SizedBox(width: 8),

                                    TexteTraduit(
                                      'Date',
                                      style: TextStyle(color: texteGris),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 8),

                                TexteTraduit(
                                  '${dateChoisie.day}/'
                                  '${dateChoisie.month}/'
                                  '${dateChoisie.year}',

                                  style: const TextStyle(
                                    color: texteBlanc,

                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // HEURE
                      Expanded(
                        child: InkWell(
                          onTap: publicationEnCours ? null : choisirHeure,

                          child: Container(
                            padding: const EdgeInsets.all(15),

                            decoration: BoxDecoration(
                              color: carteNoire,

                              borderRadius: BorderRadius.circular(18),
                            ),

                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,

                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.access_time,
                                      color: jaunePrincipal,
                                      size: 20,
                                    ),

                                    SizedBox(width: 8),

                                    TexteTraduit(
                                      'Heure',
                                      style: TextStyle(color: texteGris),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 8),

                                TexteTraduit(
                                  heureChoisie.format(context),

                                  style: const TextStyle(
                                    color: texteBlanc,

                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 15),

                  // =====================================
                  // PLACES DISPONIBLES
                  // =====================================
                  Container(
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
                              TexteTraduit(
                                'Places disponibles',

                                style: TextStyle(
                                  color: texteBlanc,

                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              SizedBox(height: 4),

                              Text(
                                estMoto
                                    ? tr(
                                        '1 passager',
                                        '1 passenger',
                                        'راكب واحد',
                                      )
                                    : tr(
                                        'Maximum $maximumPlaces passagers',
                                        'Maximum $maximumPlaces passengers',
                                        'الحد الأقصى $maximumPlaces ركاب',
                                      ),
                                style: const TextStyle(
                                  color: texteGris,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // BOUTON MOINS
                        IconButton(
                          onPressed: places > 1 && !publicationEnCours
                              ? () {
                                  setState(() {
                                    places--;
                                  });
                                }
                              : null,

                          icon: const Icon(
                            Icons.remove_circle_outline,
                            color: jaunePrincipal,
                          ),
                        ),

                        // NOMBRE DE PLACES
                        TexteTraduit(
                          '$places',

                          style: const TextStyle(
                            color: texteBlanc,

                            fontSize: 20,

                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        // BOUTON PLUS
                        IconButton(
                          onPressed:
                              places < maximumPlaces && !publicationEnCours
                              ? () {
                                  setState(() {
                                    places++;
                                  });
                                }
                              : null,

                          icon: const Icon(
                            Icons.add_circle,
                            color: jaunePrincipal,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 15),

                  // =====================================
                  // PRIX PAR PLACE
                  // =====================================
                  champ(
                    'Prix par place (DH)',

                    Icons.payments_outlined,

                    prixController,

                    clavier: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),

                  if (!estMoto)
                    const TexteTraduit(
                      'Part conseillée pour ce trajet : 35 DH (exemple)',

                      style: TextStyle(color: jaunePrincipal, fontSize: 12),
                    ),

                  const SizedBox(height: 45),

                  // =====================================
                  // BOUTON PUBLIER
                  // =====================================
                  SizedBox(
                    width: double.infinity,
                    height: 56,

                    child: ElevatedButton(
                      onPressed: publicationEnCours ? null : publierTrajet,

                      style: ElevatedButton.styleFrom(
                        backgroundColor: jaunePrincipal,

                        foregroundColor: Colors.black,

                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),

                      child: publicationEnCours
                          ? const SizedBox(
                              width: 25,
                              height: 25,

                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: jaunePrincipal,
                              ),
                            )
                          : const TexteTraduit(
                              'Publier le trajet',

                              style: TextStyle(
                                fontSize: 18,

                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

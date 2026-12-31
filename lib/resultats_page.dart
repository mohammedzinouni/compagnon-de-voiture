import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'main.dart';
import 'etapes_trajet.dart';
import 'point_itineraire.dart';

const adresseApiReservation = fiftyFiftyApiUrl;

class ResultatsPage extends StatefulWidget {
  final String depart;
  final String arrivee;
  final int passagers;
  final String typeVehicule;
  final DateTime? dateRecherche;

  const ResultatsPage({
    super.key,
    required this.depart,
    required this.arrivee,
    required this.passagers,
    this.typeVehicule = 'voiture',
    this.dateRecherche,
  });

  @override
  State<ResultatsPage> createState() => _ResultatsPageState();
}

class _ResultatsPageState extends State<ResultatsPage> {
  bool chargement = false;
  bool reservationEnCours = false;

  String? erreur;
  String? uid;
  String? role;

  List<Map<String, dynamic>> trajets = [];

  @override
  void initState() {
    super.initState();
    chargerTrajets();
  }

  // =====================================
  // AFFICHER MESSAGE
  // =====================================

  void afficherMessage(String texte, {bool succes = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(texte),
        backgroundColor: succes ? Colors.green : null,
      ),
    );
  }

  // =====================================
  // COMMUNICATION AVEC BACKEND
  // =====================================

  Future<Map<String, dynamic>> requete(
    User utilisateur,
    String methode,
    String chemin, {
    Map<String, dynamic>? donnees,
  }) async {
    if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
      throw Exception('Session modifiée');
    }

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token introuvable');
    }

    if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
      throw Exception('Session modifiée');
    }

    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    final url = Uri.parse('$adresseApiReservation$chemin');

    final http.Response response;

    if (methode == 'GET') {
      response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 45));
    } else if (methode == 'POST') {
      response = await http
          .post(url, headers: headers, body: jsonEncode(donnees))
          .timeout(const Duration(seconds: 90));
    } else {
      throw Exception('Méthode HTTP invalide');
    }

    if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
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

    final codeAttendu = methode == 'POST' ? 201 : 200;

    if (response.statusCode != codeAttendu) {
      throw Exception(
        resultat['erreur'] ?? 'Erreur serveur : ${response.statusCode}',
      );
    }

    return resultat;
  }

  // =====================================
  // RECUPERER LE ROLE REEL
  // =====================================

  Future<String> recupererRole(User utilisateur) async {
    final profil = await requete(utilisateur, 'GET', '/profil');

    if (profil['uid'] != utilisateur.uid) {
      throw Exception('Profil utilisateur invalide');
    }

    final roleServeur = profil['role'];

    if (roleServeur != 'passager' && roleServeur != 'conducteur') {
      throw Exception('Rôle utilisateur invalide');
    }

    debugPrint('Role recupere depuis backend : $roleServeur');

    return roleServeur as String;
  }

  // =====================================
  // CHARGER LES TRAJETS
  // =====================================

  Future<void> chargerTrajets() async {
    if (chargement || reservationEnCours) return;

    setState(() {
      chargement = true;
      erreur = null;
      uid = null;
      role = null;
      trajets = [];
    });

    try {
      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null) {
        throw Exception('Vous devez vous connecter');
      }

      final roleServeur = await recupererRole(utilisateur);

      final resultat = await requete(utilisateur, 'GET', '/trajets');

      if (!mounted) return;

      if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
        throw Exception('Session modifiée');
      }

      if (resultat['trajets'] is! List) {
        throw Exception('Liste des trajets invalide');
      }

      final liste = <Map<String, dynamic>>[];

      for (final element in resultat['trajets'] as List) {
        if (element is! Map<String, dynamic>) continue;

        if (element['id'] is! String ||
            element['conducteurId'] is! String ||
            element['depart'] is! String ||
            element['destination'] is! String ||
            element['dateDepart'] is! String ||
            element['placesDisponibles'] is! int ||
            element['prix'] is! num) {
          continue;
        }

        final depart = (element['depart'] as String).trim().toLowerCase();

        final destination = (element['destination'] as String)
            .trim()
            .toLowerCase();

        final date = DateTime.tryParse(element['dateDepart'] as String);

        final places = element['placesDisponibles'] as int;
        final prix = element['prix'] as num;

        if (!prix.isFinite || prix < 0) continue;

        final type = element['typeVehicule'];
        if (type != widget.typeVehicule) continue;
        if (widget.typeVehicule == 'moto' && element['ville'] != 'Oujda') {
          continue;
        }
        final jour = widget.dateRecherche;
        final dateLocale = date?.toLocal();
        if (jour != null &&
            (dateLocale == null ||
                dateLocale.year != jour.year ||
                dateLocale.month != jour.month ||
                dateLocale.day != jour.day)) {
          continue;
        }
        final destinationRecherche = widget.arrivee.trim().toLowerCase();
        final correspondDestination = destination.contains(
          destinationRecherche,
        );
        if (depart.contains(widget.depart.trim().toLowerCase()) &&
            correspondDestination &&
            places > 0 &&
            places >= widget.passagers &&
            date != null &&
            date.isAfter(DateTime.now()) &&
            element['statut'] == 'actif') {
          liste.add(element);
        }
      }

      setState(() {
        uid = utilisateur.uid;
        role = roleServeur;
        trajets = liste;
      });
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        erreur = 'Délai de connexion dépassé';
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
  // VERIFIER LA RAISON DU REFUS
  // =====================================

  String? raisonRefus(Map<String, dynamic> trajet) {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) {
      return 'Vous devez vous connecter.';
    }

    if (uid != utilisateur.uid) {
      return 'Session modifiée. Actualisez la recherche.';
    }

    if (role == null) {
      return 'Impossible de vérifier votre rôle.';
    }

    if (trajet['conducteurId'] == utilisateur.uid) {
      return 'Vous ne pouvez pas réserver votre propre trajet.';
    }

    if (role != 'passager') {
      return 'Votre rôle sur le serveur est : $role. '
          'Passez en mode passager depuis votre profil.';
    }

    if (trajet['statut'] != 'actif') {
      return 'Ce trajet est indisponible.';
    }

    final date = DateTime.tryParse(trajet['dateDepart'].toString());

    if (date == null || !date.isAfter(DateTime.now())) {
      return 'Ce trajet est déjà passé.';
    }

    final places = trajet['placesDisponibles'];

    if (places is! int || places <= 0) {
      return 'Aucune place disponible.';
    }

    return null;
  }

  bool peutReserver(Map<String, dynamic> trajet) {
    return raisonRefus(trajet) == null;
  }

  // =====================================
  // FORMATAGE DATE HEURE PRIX
  // =====================================

  String afficherDate(String valeur) {
    final date = DateTime.tryParse(valeur)?.toLocal();

    if (date == null) return 'Date inconnue';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String afficherHeure(String valeur) {
    final date = DateTime.tryParse(valeur)?.toLocal();

    if (date == null) return '--:--';

    return '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String afficherPrix(num prix) {
    if (prix == prix.toInt()) {
      return '${prix.toInt()} DH';
    }

    return '${prix.toStringAsFixed(2)} DH';
  }

  // =====================================
  // RESERVER UN TRAJET
  // =====================================

  Future<bool> reserverTrajet(
    Map<String, dynamic> trajet,
    int nombrePlaces,
  ) async {
    try {
      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null || utilisateur.uid != uid) {
        throw Exception('Session modifiée');
      }

      // VERIFIER LE ROLE AVANT RESERVATION

      final nouveauRole = await recupererRole(utilisateur);

      if (!mounted) return false;

      setState(() {
        role = nouveauRole;
      });

      final refus = raisonRefus(trajet);

      if (refus != null) {
        afficherMessage(refus);
        return false;
      }

      if (nombrePlaces < 1 ||
          nombrePlaces > 8 ||
          nombrePlaces > (trajet['placesDisponibles'] as int)) {
        throw Exception('Nombre de places invalide');
      }

      // ENVOYER AU BACKEND DART

      final resultat = await requete(
        utilisateur,
        'POST',
        '/reservations',
        donnees: {'trajetId': trajet['id'], 'nombrePlaces': nombrePlaces},
      );

      if (!mounted) return false;

      if (resultat['reservationId'] is! String ||
          resultat['trajetId'] != trajet['id'] ||
          resultat['passagerId'] != utilisateur.uid ||
          resultat['nombrePlaces'] != nombrePlaces ||
          resultat['prixTotal'] is! num ||
          resultat['statut'] != 'confirmee') {
        throw Exception('Réservation non confirmée');
      }

      final prixTotal = resultat['prixTotal'] as num;

      afficherMessage(
        'Réservation confirmée : '
        '$nombrePlaces place(s), '
        '${afficherPrix(prixTotal)}',
        succes: true,
      );

      return true;
    } on TimeoutException {
      afficherMessage(
        'Résultat incertain. Vérifiez votre réservation '
        'avant de réessayer.',
      );

      return false;
    } catch (e) {
      afficherMessage(e.toString().replaceFirst('Exception: ', ''));

      return false;
    }
  }

  // =====================================
  // DETAILS DU TRAJET
  // =====================================

  Future<void> afficherDetails(Map<String, dynamic> trajet) async {
    if (chargement || reservationEnCours) return;

    setState(() {
      reservationEnCours = true;
    });

    bool requeteEnvoyee = false;

    try {
      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null || utilisateur.uid != uid) {
        throw Exception('Session modifiée. Actualisez la page.');
      }

      // ACTUALISER LE ROLE AVANT OUVERTURE

      final nouveauRole = await recupererRole(utilisateur);

      if (!mounted) return;

      setState(() {
        role = nouveauRole;
      });

      final itineraire = PointItineraire.lire(trajet['itineraire']);
      final disponibles = trajet['placesDisponibles'] as int;
      final prix = trajet['prix'] as num;

      final maximum = disponibles > 8 ? 8 : disponibles;

      final refus = raisonRefus(trajet);
      final autorise = refus == null && maximum > 0;

      int nombrePlaces = maximum > 0
          ? widget.passagers.clamp(1, maximum).toInt()
          : 0;

      final confirmation = await showDialog<int>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, actualiser) {
              return AlertDialog(
                backgroundColor: carteNoire,

                title: const TexteTraduit(
                  'Détails du trajet',
                  style: TextStyle(color: texteBlanc),
                ),

                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        '${trajet['depart']} → '
                        '${trajet['destination']}',
                        style: const TextStyle(
                          color: texteBlanc,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 20),

                      information(
                        Icons.calendar_month_outlined,
                        afficherDate(trajet['dateDepart']),
                      ),

                      const SizedBox(height: 12),

                      information(
                        Icons.access_time,
                        afficherHeure(trajet['dateDepart']),
                      ),

                      const SizedBox(height: 12),

                      information(
                        Icons.people_outline,
                        '$disponibles places disponibles',
                      ),

                      const SizedBox(height: 12),

                      information(
                        Icons.payments_outlined,
                        '${afficherPrix(prix)} par place',
                      ),

                      if (itineraire.length > 2)
                        Text(
                          'Via ${itineraire.sublist(1, itineraire.length - 1).map((point) => point.nom).join(' → ')}',
                          style: const TextStyle(color: texteBlanc),
                        ),
                      if (itineraire.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => ouvrirCarteItineraire(
                            dialogContext,
                            itineraire,
                            moto: trajet['typeVehicule'] == 'moto',
                          ),
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('Voir sur la carte'),
                        ),

                      // AFFICHER LE ROLE REEL
                      const SizedBox(height: 15),

                      TexteTraduit(
                        'Votre mode : $role',
                        style: TextStyle(
                          color: role == 'passager'
                              ? Colors.greenAccent
                              : jaunePrincipal,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      if (autorise) ...[
                        const Divider(height: 35),

                        const TexteTraduit(
                          'Nombre de places',
                          style: TextStyle(
                            color: texteBlanc,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,

                          children: [
                            IconButton(
                              onPressed: nombrePlaces > 1
                                  ? () => actualiser(() => nombrePlaces--)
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
                              onPressed: nombrePlaces < maximum
                                  ? () => actualiser(() => nombrePlaces++)
                                  : null,

                              icon: const Icon(
                                Icons.add_circle_outline,
                                color: jaunePrincipal,
                              ),
                            ),
                          ],
                        ),

                        const Divider(height: 30),

                        const TexteTraduit(
                          'Prix total',
                          style: TextStyle(color: texteGris),
                        ),

                        const SizedBox(height: 8),

                        TexteTraduit(
                          afficherPrix(prix * nombrePlaces),
                          style: const TextStyle(
                            color: jaunePrincipal,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 20),

                        TexteTraduit(
                          refus ?? 'Réservation indisponible.',
                          style: const TextStyle(
                            color: Colors.orange,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },

                    child: const TexteTraduit(
                      'Fermer',
                      style: TextStyle(color: texteGris),
                    ),
                  ),

                  if (autorise)
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(dialogContext, nombrePlaces);
                      },

                      style: ElevatedButton.styleFrom(
                        backgroundColor: jaunePrincipal,
                        foregroundColor: Colors.black,
                      ),

                      child: const TexteTraduit(
                        'Confirmer la réservation',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              );
            },
          );
        },
      );

      if (!mounted || confirmation == null) return;

      requeteEnvoyee = true;

      await reserverTrajet(trajet, confirmation);
    } catch (e) {
      afficherMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          reservationEnCours = false;
        });

        if (requeteEnvoyee) {
          await chargerTrajets();
        }
      }
    }
  }

  // =====================================
  // INFORMATION AVEC ICONE
  // =====================================

  Widget information(IconData icone, String texte) {
    return Row(
      children: [
        Icon(icone, color: jaunePrincipal, size: 19),

        const SizedBox(width: 10),

        Expanded(
          child: TexteTraduit(
            texte,
            style: const TextStyle(color: texteGris, fontSize: 14),
          ),
        ),
      ],
    );
  }

  // =====================================
  // CARTE TRAJET
  // =====================================

  Widget carteTrajet(Map<String, dynamic> trajet) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: texteGris.withAlpha(35)),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Icon(
                trajet['typeVehicule'] == 'moto'
                    ? Icons.two_wheeler
                    : Icons.directions_car_outlined,
                color: jaunePrincipal,
                size: 28,
              ),
              const SizedBox(width: 8),
              TexteTraduit(
                trajet['typeVehicule'] == 'moto' ? 'Moto' : 'Voiture',
              ),

              const Spacer(),

              TexteTraduit(
                afficherPrix(trajet['prix'] as num),
                style: const TextStyle(
                  color: jaunePrincipal,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const Divider(height: 30),

          information(Icons.radio_button_checked, trajet['depart']),

          const SizedBox(height: 18),

          information(Icons.location_on_outlined, trajet['destination']),

          const Divider(height: 30),

          information(
            Icons.calendar_month_outlined,
            afficherDate(trajet['dateDepart']),
          ),

          const SizedBox(height: 12),

          information(Icons.access_time, afficherHeure(trajet['dateDepart'])),

          const SizedBox(height: 12),

          information(
            Icons.people_outline,
            '${trajet['placesDisponibles']} places disponibles',
          ),

          const SizedBox(height: 22),

          SizedBox(
            width: double.infinity,
            height: 48,

            child: ElevatedButton(
              onPressed: reservationEnCours
                  ? null
                  : () => afficherDetails(trajet),

              style: ElevatedButton.styleFrom(
                backgroundColor: jaunePrincipal,
                foregroundColor: Colors.black,

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
              ),

              child: TexteTraduit(
                peutReserver(trajet)
                    ? 'Voir les détails et réserver'
                    : 'Voir les détails',

                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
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
      canPop: !reservationEnCours,

      child: Scaffold(
        backgroundColor: fondNoir,

        appBar: AppBar(
          backgroundColor: fondNoir,
          foregroundColor: texteBlanc,

          title: const TexteTraduit('Résultats de recherche'),

          actions: [
            IconButton(
              onPressed: chargement || reservationEnCours
                  ? null
                  : chargerTrajets,

              icon: const Icon(Icons.refresh, color: jaunePrincipal),
            ),
          ],
        ),

        body: SafeArea(
          child: RefreshIndicator(
            color: jaunePrincipal,
            onRefresh: chargerTrajets,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),

              children: [
                Text(
                  '${widget.depart} → ${widget.arrivee}',

                  style: const TextStyle(
                    color: texteBlanc,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                TexteTraduit(
                  '${widget.passagers} passager(s)',
                  style: const TextStyle(color: texteGris),
                ),

                if (widget.dateRecherche case final jour?) ...[
                  const SizedBox(height: 4),
                  Text(
                    MaterialLocalizations.of(context).formatCompactDate(jour),
                    style: const TextStyle(color: texteGris),
                  ),
                ],

                // AFFICHER LE ROLE ACTUEL
                if (role != null) ...[
                  const SizedBox(height: 12),

                  TexteTraduit(
                    'Mode actuel : $role',

                    style: TextStyle(
                      color: role == 'passager'
                          ? Colors.greenAccent
                          : jaunePrincipal,

                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],

                const SizedBox(height: 25),

                if (reservationEnCours) ...[
                  const LinearProgressIndicator(color: jaunePrincipal),

                  const SizedBox(height: 15),
                ],

                if (chargement)
                  const Center(
                    child: CircularProgressIndicator(color: jaunePrincipal),
                  )
                else if (erreur != null)
                  Column(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.redAccent,
                        size: 55,
                      ),

                      const SizedBox(height: 15),

                      TexteTraduit(
                        erreur!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),

                      TextButton(
                        onPressed: chargerTrajets,

                        child: const TexteTraduit(
                          'Réessayer',
                          style: TextStyle(color: jaunePrincipal),
                        ),
                      ),
                    ],
                  )
                else if (trajets.isEmpty)
                  const Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.directions_car_outlined,
                          color: texteGris,
                          size: 65,
                        ),

                        SizedBox(height: 20),

                        TexteTraduit(
                          'Aucun trajet disponible',
                          style: TextStyle(
                            color: texteBlanc,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        SizedBox(height: 10),

                        TexteTraduit(
                          'Essayez une autre recherche.',
                          style: TextStyle(color: texteGris),
                        ),
                      ],
                    ),
                  )
                else ...[
                  TexteTraduit(
                    '${trajets.length} trajet(s) trouvé(s)',

                    style: const TextStyle(
                      color: jaunePrincipal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 18),

                  ...trajets.map(carteTrajet),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

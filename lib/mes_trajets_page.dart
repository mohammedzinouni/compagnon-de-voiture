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
import 'avis_page.dart';
import 'navigation.dart';

const adresseApiTrajets = fiftyFiftyApiUrl;

// =====================================
// COMMUNICATION AVEC LE BACKEND
// =====================================

Future<Map<String, dynamic>> requeteMesTrajets(
  String methode,
  String chemin, {
  Map<String, dynamic>? donnees,
}) async {
  final utilisateur = FirebaseAuth.instance.currentUser;

  if (utilisateur == null) {
    throw Exception('Vous devez vous connecter');
  }

  final token = await utilisateur.getIdToken();

  if (token == null || token.isEmpty) {
    throw Exception('Token introuvable');
  }

  if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
    throw Exception('Session modifiée');
  }

  final url = Uri.parse('$adresseApiTrajets$chemin');

  final headers = {
    'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  final http.Response response;

  if (methode == 'GET') {
    response = await http
        .get(url, headers: headers)
        .timeout(const Duration(seconds: 90));
  } else if (methode == 'PATCH') {
    response = await http
        .patch(
          url,
          headers: headers,
          body: donnees == null ? null : jsonEncode(donnees),
        )
        .timeout(const Duration(seconds: 90));
  } else {
    throw Exception('Méthode HTTP invalide');
  }

  if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
    throw Exception('Session modifiée');
  }

  if (response.statusCode == 401) {
    throw Exception('Session expirée. Reconnectez-vous.');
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
    throw Exception(
      resultat['erreur'] ?? 'Erreur serveur : ${response.statusCode}',
    );
  }

  return resultat;
}

// =====================================
// FORMATAGE DATE, HEURE ET PRIX
// =====================================

String afficherDate(String valeur) {
  final date = DateTime.tryParse(valeur)?.toLocal();

  if (date == null) return 'Date inconnue';

  final maintenant = DateTime.now();

  final aujourdHui = DateTime(
    maintenant.year,
    maintenant.month,
    maintenant.day,
  );

  final demain = DateTime(
    maintenant.year,
    maintenant.month,
    maintenant.day + 1,
  );

  final jour = DateTime(date.year, date.month, date.day);

  if (jour == aujourdHui) return "Aujourd'hui";
  if (jour == demain) return 'Demain';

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
  return prix == prix.toInt()
      ? '${prix.toInt()} DH'
      : '${prix.toStringAsFixed(2)} DH';
}

String messageErreur(Object e) {
  if (e is TimeoutException) {
    return 'Délai dépassé. Actualisez avant de réessayer.';
  }

  return e.toString().replaceFirst('Exception: ', '');
}

// =====================================
// WIDGETS COMMUNS
// =====================================

Widget informationTrajet(IconData icone, String texte) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icone, color: jaunePrincipal, size: 17),
      const SizedBox(width: 5),
      TexteTraduit(
        texte,
        style: const TextStyle(color: texteGris, fontSize: 12),
      ),
    ],
  );
}

Widget panneau(Widget enfant) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    margin: const EdgeInsets.only(bottom: 13),
    decoration: BoxDecoration(
      color: carteNoire,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: texteGris.withAlpha(35)),
    ),
    child: enfant,
  );
}

Widget boutonTrajet(
  String titre,
  IconData icone,
  VoidCallback? action, {
  bool rouge = false,
}) {
  return Padding(
    padding: const EdgeInsets.only(top: 10),
    child: SizedBox(
      width: double.infinity,
      height: 48,
      child: rouge
          ? OutlinedButton.icon(
              onPressed: action,
              icon: Icon(icone),
              label: TexteTraduit(titre),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
            )
          : ElevatedButton.icon(
              onPressed: action,
              icon: Icon(icone),
              label: TexteTraduit(
                titre,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: jaunePrincipal,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
            ),
    ),
  );
}

Widget blocErreur(String erreur, VoidCallback reessayer) {
  return Column(
    children: [
      const Icon(Icons.error_outline, color: Colors.redAccent, size: 55),
      const SizedBox(height: 15),
      TexteTraduit(
        erreur,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.redAccent),
      ),
      TextButton(
        onPressed: reessayer,
        child: const TexteTraduit(
          'Réessayer',
          style: TextStyle(color: jaunePrincipal),
        ),
      ),
    ],
  );
}

// =============================================
//
// PAGE MES TRAJETS
//
// =============================================

class MesTrajetsPage extends StatefulWidget {
  const MesTrajetsPage({super.key});

  @override
  State<MesTrajetsPage> createState() => _MesTrajetsPageState();
}

class _MesTrajetsPageState extends State<MesTrajetsPage> {
  bool aVenir = true;
  bool chargement = false;
  bool actionEnCours = false;

  String? erreur;
  String? uidCharge;

  String role = 'passager';

  List<Map<String, dynamic>> trajets = [];
  List<Map<String, dynamic>> reservations = [];

  StreamSubscription<User?>? abonnementAuth;

  bool get sessionValide =>
      uidCharge != null && FirebaseAuth.instance.currentUser?.uid == uidCharge;

  bool get estConducteur => sessionValide && role == 'conducteur';

  @override
  void initState() {
    super.initState();

    abonnementAuth = FirebaseAuth.instance.authStateChanges().listen((
      utilisateur,
    ) {
      if (!mounted) return;

      if (uidCharge != null && utilisateur?.uid != uidCharge) {
        setState(() {
          uidCharge = null;
          trajets = [];
          reservations = [];
          erreur = 'Session modifiée. Actualisez la page.';
        });
      }
    });

    chargerMesTrajets();
  }

  @override
  void dispose() {
    abonnementAuth?.cancel();
    super.dispose();
  }

  // =====================================
  // AFFICHER MESSAGE
  // =====================================

  void afficherMessage(String message, {bool succes = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(message),
        backgroundColor: succes ? Colors.green : null,
      ),
    );
  }

  bool donneesValides(Map<String, dynamic> e) {
    return e['id'] is String &&
        e['depart'] is String &&
        e['destination'] is String &&
        e['dateDepart'] is String &&
        e['statut'] is String &&
        DateTime.tryParse(e['dateDepart']) != null;
  }

  bool prixValide(dynamic prix) {
    return prix is num && prix.isFinite && prix >= 0;
  }

  // =====================================
  // CHARGER TRAJETS ET RESERVATIONS
  // =====================================

  Future<void> chargerMesTrajets() async {
    if (chargement || actionEnCours) return;

    setState(() {
      chargement = true;
      erreur = null;
      uidCharge = null;
      role = 'passager';
      trajets = [];
      reservations = [];
    });

    try {
      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null) {
        throw Exception('Vous devez vous connecter');
      }

      final uid = utilisateur.uid;

      // RECUPERER LES TRAJETS PUBLIES

      final resultatTrajets = await requeteMesTrajets('GET', '/mes-trajets');

      if (!mounted) return;

      // RECUPERER LES RESERVATIONS

      final resultatReservations = await requeteMesTrajets(
        'GET',
        '/mes-reservations',
      );

      if (!mounted) return;

      if (FirebaseAuth.instance.currentUser?.uid != uid ||
          resultatTrajets['uid'] != uid ||
          resultatReservations['uid'] != uid) {
        throw Exception('Session utilisateur invalide');
      }

      final roleServeur = resultatTrajets['role'];

      if ((roleServeur != 'conducteur' && roleServeur != 'passager') ||
          resultatReservations['role'] != roleServeur) {
        throw Exception('Rôle modifié. Actualisez la page.');
      }

      if (resultatTrajets['trajets'] is! List ||
          resultatReservations['reservations'] is! List) {
        throw Exception('Réponse serveur invalide');
      }

      final publications = <Map<String, dynamic>>[];
      final reservationsUtilisateur = <Map<String, dynamic>>[];

      for (final e in resultatTrajets['trajets'] as List) {
        if (e is! Map<String, dynamic>) continue;
        if (!donneesValides(e)) continue;

        if (e['conducteurId'] != uid ||
            !prixValide(e['prix']) ||
            e['placesTotales'] is! int ||
            e['placesDisponibles'] is! int) {
          continue;
        }

        final total = e['placesTotales'] as int;
        final disponibles = e['placesDisponibles'] as int;

        if (total < 1 || disponibles < 0 || disponibles > total) {
          continue;
        }

        publications.add({...e, 'type': 'publication'});
      }

      for (final e in resultatReservations['reservations'] as List) {
        if (e is! Map<String, dynamic>) continue;
        if (!donneesValides(e)) continue;

        if (e['passagerId'] != uid ||
            e['trajetId'] is! String ||
            e['nombrePlaces'] is! int ||
            (e['nombrePlaces'] as int) < 1 ||
            !prixValide(e['prixTotal']) ||
            !prixValide(e['prixParPlace'])) {
          continue;
        }

        reservationsUtilisateur.add({...e, 'type': 'reservation'});
      }

      setState(() {
        uidCharge = uid;
        role = roleServeur as String;
        trajets = publications;
        reservations = reservationsUtilisateur;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = messageErreur(e);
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
  // TYPE ET FILTRAGE
  // =====================================

  bool estReservation(Map<String, dynamic> trajet) {
    return trajet['type'] == 'reservation';
  }

  bool estAVenir(Map<String, dynamic> trajet) {
    final date = DateTime.tryParse(trajet['dateDepart'] as String);

    if (date == null || !date.isAfter(DateTime.now())) {
      return false;
    }

    return estReservation(trajet)
        ? trajet['statut'] == 'confirmee'
        : trajet['statut'] == 'actif';
  }

  List<Map<String, dynamic>> get trajetsFiltres {
    if (!sessionValide) return [];

    final liste = [...trajets, ...reservations].where((t) {
      return aVenir ? estAVenir(t) : !estAVenir(t);
    }).toList();

    liste.sort((a, b) {
      final dateA = DateTime.parse(a['dateDepart'] as String);
      final dateB = DateTime.parse(b['dateDepart'] as String);

      return aVenir ? dateA.compareTo(dateB) : dateB.compareTo(dateA);
    });

    return liste;
  }

  // =====================================
  // PERMISSIONS CONDUCTEUR
  // =====================================

  bool peutVoirPassagers(Map<String, dynamic> trajet) {
    return !estReservation(trajet) &&
        estConducteur &&
        trajet['conducteurId'] == uidCharge;
  }

  bool peutModifier(Map<String, dynamic> trajet) {
    return peutVoirPassagers(trajet) &&
        estAVenir(trajet) &&
        trajet['placesDisponibles'] == trajet['placesTotales'];
  }

  bool peutAnnuler(Map<String, dynamic> trajet) {
    return peutModifier(trajet);
  }

  // =============================================
  // PARTIE 9 : PERMISSION ANNULER RESERVATION
  // =============================================

  bool peutTerminerTrajet(Map<String, dynamic> trajet) {
    final date = DateTime.tryParse(trajet['dateDepart'] as String);

    return peutVoirPassagers(trajet) &&
        trajet['statut'] == 'actif' &&
        date != null &&
        !date.isAfter(DateTime.now());
  }

  bool peutAnnulerReservation(Map<String, dynamic> trajet) {
    return sessionValide &&
        estReservation(trajet) &&
        trajet['passagerId'] == uidCharge &&
        trajet['statut'] == 'confirmee' &&
        estAVenir(trajet);
  }

  // =====================================
  // FENETRE DE CONFIRMATION
  // =====================================

  Future<bool> confirmer(String titre, String message) async {
    final resultat = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,
        title: TexteTraduit(titre, style: const TextStyle(color: texteBlanc)),
        content: TexteTraduit(
          message,
          style: const TextStyle(color: texteGris),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const TexteTraduit(
              'Retour',
              style: TextStyle(color: texteGris),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const TexteTraduit(
              'Confirmer',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    return resultat == true;
  }

  // =====================================
  // VOIR LES PASSAGERS
  // =====================================

  Future<void> ouvrirPassagers(Map<String, dynamic> trajet) async {
    if (actionEnCours || !peutVoirPassagers(trajet)) {
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PassagersTrajetPage(trajet: trajet)),
    );

    if (!mounted) return;

    await chargerMesTrajets();
  }

  // =====================================
  // MODIFIER TRAJET
  // =====================================

  Future<void> ouvrirModification(Map<String, dynamic> trajet) async {
    if (actionEnCours || !peutModifier(trajet)) {
      return;
    }

    final resultat = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ModifierTrajetPage(trajet: trajet)),
    );

    if (!mounted) return;

    if (resultat == true) {
      afficherMessage('Trajet modifié avec succès', succes: true);
    }

    await chargerMesTrajets();
  }

  // =====================================
  // ANNULER TRAJET CONDUCTEUR
  // =====================================

  Future<void> annulerTrajet(Map<String, dynamic> trajet) async {
    if (actionEnCours || chargement || !peutAnnuler(trajet)) {
      return;
    }

    final confirmation = await confirmer(
      'Annuler le trajet ?',
      'Voulez-vous annuler le trajet '
          '${trajet['depart']} → ${trajet['destination']} ?',
    );

    if (!mounted || !confirmation || actionEnCours || !peutAnnuler(trajet)) {
      return;
    }

    setState(() {
      actionEnCours = true;
    });

    try {
      final id = Uri.encodeComponent(trajet['id'] as String);

      final resultat = await requeteMesTrajets('PATCH', '/trajets/$id/annuler');

      if (!mounted) return;

      final annule = resultat['trajet'];

      if (!sessionValide ||
          resultat['trajetId'] != trajet['id'] ||
          annule is! Map ||
          annule['id'] != trajet['id'] ||
          annule['conducteurId'] != uidCharge ||
          annule['statut'] != 'annule') {
        throw Exception('Annulation non confirmée');
      }

      afficherMessage('Trajet annulé avec succès', succes: true);

      setState(() {
        aVenir = false;
      });
    } catch (e) {
      afficherMessage(messageErreur(e));
    } finally {
      if (mounted) {
        setState(() {
          actionEnCours = false;
        });

        await chargerMesTrajets();
      }
    }
  }

  // =============================================
  //
  // PARTIE 9 : ANNULER RESERVATION PASSAGER
  //
  // =============================================

  Future<void> terminerTrajet(Map<String, dynamic> trajet) async {
    if (actionEnCours || chargement || !peutTerminerTrajet(trajet)) {
      return;
    }

    final confirmation = await confirmer(
      'Terminer le trajet ?',
      'Confirmez-vous que le trajet est termine ? '
          'Les reservations confirmees seront egalement terminees.',
    );

    if (!mounted ||
        !confirmation ||
        actionEnCours ||
        !peutTerminerTrajet(trajet)) {
      return;
    }

    setState(() {
      actionEnCours = true;
    });

    try {
      final id = Uri.encodeComponent(trajet['id'] as String);

      final resultat = await requeteMesTrajets(
        'PATCH',
        '/trajets/$id/terminer',
      );

      if (!mounted) return;

      if (!sessionValide ||
          resultat['trajetId'] != trajet['id'] ||
          resultat['conducteurId'] != uidCharge ||
          resultat['statut'] != 'termine') {
        throw Exception('Cloture non confirmee');
      }

      afficherMessage('Trajet termine avec succes', succes: true);

      setState(() {
        aVenir = false;
      });
    } catch (e) {
      afficherMessage(messageErreur(e));
    } finally {
      if (mounted) {
        setState(() {
          actionEnCours = false;
        });

        await chargerMesTrajets();
      }
    }
  }

  Future<void> annulerReservation(Map<String, dynamic> reservation) async {
    if (actionEnCours || chargement || !peutAnnulerReservation(reservation)) {
      return;
    }

    final nombrePlaces = reservation['nombrePlaces'] as int;

    // DEMANDER CONFIRMATION

    final confirmation = await confirmer(
      'Annuler la réservation ?',
      'Voulez-vous annuler votre réservation '
          '${reservation['depart']} → '
          '${reservation['destination']} ?\n\n'
          '$nombrePlaces place(s) seront libérée(s).',
    );

    if (!mounted ||
        !confirmation ||
        actionEnCours ||
        !peutAnnulerReservation(reservation)) {
      return;
    }

    setState(() {
      actionEnCours = true;
    });

    try {
      // RECUPERER ID RESERVATION

      final id = Uri.encodeComponent(reservation['id'] as String);

      // ENVOYER REQUETE AU BACKEND

      final resultat = await requeteMesTrajets(
        'PATCH',
        '/reservations/$id/annuler',
      );

      if (!mounted) return;

      // VERIFIER RESULTAT

      if (!sessionValide ||
          resultat['reservationId'] != reservation['id'] ||
          resultat['trajetId'] != reservation['trajetId'] ||
          resultat['passagerId'] != uidCharge ||
          resultat['statut'] != 'annulee') {
        throw Exception('Annulation non confirmée');
      }

      final dejaAnnulee = resultat['dejaAnnulee'];
      final placesRestituees = resultat['placesRestituees'];

      if (dejaAnnulee is! bool ||
          placesRestituees is! int ||
          placesRestituees != (dejaAnnulee ? 0 : nombrePlaces)) {
        throw Exception('Réponse inattendue. Vérifiez votre réservation.');
      }

      afficherMessage(
        dejaAnnulee
            ? 'Réservation déjà annulée'
            : 'Réservation annulée avec succès',
        succes: true,
      );

      // PASSER VERS ONGLET PASSES

      setState(() {
        aVenir = false;
      });
    } catch (e) {
      afficherMessage(messageErreur(e));
    } finally {
      if (mounted) {
        setState(() {
          actionEnCours = false;
        });

        // ACTUALISER LES DONNEES

        await chargerMesTrajets();
      }
    }
  }

  // =====================================
  // STATUTS
  // =====================================

  String afficherStatut(Map<String, dynamic> trajet) {
    if (estReservation(trajet)) {
      switch (trajet['statut']) {
        case 'annulee':
          return 'Passager · Annulé';

        case 'terminee':
          return 'Passager · Terminé';

        case 'confirmee':
          return estAVenir(trajet) ? 'Passager · Confirmé' : 'Passager · Passé';

        default:
          return 'Passager · Indisponible';
      }
    }

    switch (trajet['statut']) {
      case 'annule':
        return 'Conducteur · Annulé';

      case 'termine':
        return 'Conducteur · Terminé';

      case 'actif':
        if (!estAVenir(trajet)) {
          return 'Conducteur · Passé';
        }

        return trajet['placesDisponibles'] == 0
            ? 'Conducteur · Complet'
            : 'Conducteur · Publié';

      default:
        return 'Conducteur · Indisponible';
    }
  }

  Color couleurStatut(Map<String, dynamic> trajet) {
    if (trajet['statut'] == 'annule' || trajet['statut'] == 'annulee') {
      return Colors.redAccent;
    }

    if (!estAVenir(trajet)) return texteGris;

    if (estReservation(trajet)) {
      return Colors.greenAccent;
    }

    if (trajet['placesDisponibles'] == 0) {
      return Colors.orange;
    }

    return jaunePrincipal;
  }

  // =====================================
  // CARTE TRAJET
  // =====================================

  Widget carteTrajet(Map<String, dynamic> t) {
    final reservation = estReservation(t);
    final itineraire = PointItineraire.lire(t['itineraire']);

    final prix = reservation ? t['prixTotal'] as num : t['prix'] as num;

    final places = reservation
        ? '${t['nombrePlaces']} place(s) réservée(s)'
        : '${t['placesDisponibles']} / '
              '${t['placesTotales']} places';

    return panneau(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // STATUT ET PRIX

          Row(
            children: [
              Expanded(
                child: TexteTraduit(
                  afficherStatut(t),
                  style: TextStyle(
                    color: couleurStatut(t),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TexteTraduit(
                afficherPrix(prix),
                style: const TextStyle(
                  color: jaunePrincipal,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Text(
            '${t['depart']} → ${t['destination']}',
            style: const TextStyle(
              color: texteBlanc,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 15,
            runSpacing: 8,
            children: [
              informationTrajet(
                Icons.calendar_month_outlined,
                afficherDate(t['dateDepart']),
              ),
              informationTrajet(
                Icons.access_time,
                afficherHeure(t['dateDepart']),
              ),
              informationTrajet(Icons.person_outline, places),
            ],
          ),

          if (itineraire.isNotEmpty)
            TextButton.icon(
              onPressed: () => ouvrirCarteItineraire(
                context,
                itineraire,
                moto: t['typeVehicule'] == 'moto',
              ),
              icon: const Icon(Icons.map_outlined),
              label: const Text('Voir sur la carte'),
            ),

          // =====================================
          // RESERVATION PASSAGER
          // =====================================
          if (reservation) ...[
            const SizedBox(height: 12),

            TexteTraduit(
              '${afficherPrix(t['prixParPlace'])} par place',
              style: const TextStyle(color: texteGris, fontSize: 13),
            ),

            if (estAVenir(t)) ...[
              const Divider(height: 25),

              const Row(
                children: [
                  Icon(Icons.check_circle_outline, color: Colors.greenAccent),
                  SizedBox(width: 8),
                  Expanded(
                    child: TexteTraduit(
                      'Réservation confirmée',
                      style: TextStyle(
                        color: Colors.greenAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            // =====================================
            // NOUVEAU BOUTON ANNULER RESERVATION
            // =====================================
            if (sessionValide &&
                role == 'passager' &&
                t['statut'] == 'terminee')
              boutonTrajet(
                'Noter le conducteur / Mon avis',
                Icons.star_outline,
                actionEnCours
                    ? null
                    : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                AvisPage(reservationId: t['id'] as String),
                          ),
                        );
                      },
              ),

            if (peutAnnulerReservation(t))
              boutonTrajet(
                'Annuler la réservation',
                Icons.cancel_outlined,
                actionEnCours ? null : () => annulerReservation(t),
                rouge: true,
              ),

            if (t['statut'] == 'annulee') ...[
              const Divider(height: 25),

              const Row(
                children: [
                  Icon(Icons.cancel_outlined, color: Colors.redAccent),
                  SizedBox(width: 8),
                  Expanded(
                    child: TexteTraduit(
                      'Réservation annulée',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ],
              ),
            ],
          ],

          // =====================================
          // PUBLICATION CONDUCTEUR
          // =====================================
          if (peutVoirPassagers(t)) ...[
            const Divider(height: 30),

            TexteTraduit(
              '${(t['placesTotales'] as int) - (t['placesDisponibles'] as int)}'
              ' place(s) réservée(s)',
              style: const TextStyle(
                color: Colors.greenAccent,
                fontWeight: FontWeight.bold,
              ),
            ),

            // VOIR PASSAGERS
            boutonTrajet(
              'Voir les passagers',
              Icons.people_outline,
              actionEnCours ? null : () => ouvrirPassagers(t),
            ),

            // MODIFIER
            if (peutTerminerTrajet(t))
              boutonTrajet(
                'Terminer le trajet',
                Icons.check_circle_outline,
                actionEnCours ? null : () => terminerTrajet(t),
              ),

            if (peutModifier(t))
              boutonTrajet(
                'Modifier le trajet',
                Icons.edit_outlined,
                actionEnCours ? null : () => ouvrirModification(t),
              ),

            // ANNULER TRAJET
            if (peutAnnuler(t))
              boutonTrajet(
                'Annuler le trajet',
                Icons.cancel_outlined,
                actionEnCours ? null : () => annulerTrajet(t),
                rouge: true,
              ),

            if (estAVenir(t) &&
                t['placesDisponibles'] != t['placesTotales']) ...[
              const SizedBox(height: 12),

              const TexteTraduit(
                'Modification et annulation indisponibles : '
                'ce trajet contient des réservations.',
                style: TextStyle(color: Colors.orange, fontSize: 12),
              ),
            ],
          ],
        ],
      ),
    );
  }

  // =====================================
  // ONGLETS A VENIR / PASSES
  // =====================================

  Widget boutonOnglet(String titre, bool valeur) {
    final selectionne = aVenir == valeur;

    return Expanded(
      child: GestureDetector(
        onTap: actionEnCours ? null : () => setState(() => aVenir = valeur),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selectionne ? jaunePrincipal : Colors.transparent,
            borderRadius: BorderRadius.circular(25),
          ),
          child: TexteTraduit(
            titre,
            style: TextStyle(
              color: selectionne ? Colors.black : texteGris,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // INTERFACE MES TRAJETS
  // =====================================

  @override
  Widget build(BuildContext context) {
    final liste = trajetsFiltres;

    return PopScope(
      canPop: !actionEnCours,
      child: Scaffold(
        backgroundColor: fondNoir,

        bottomNavigationBar: AbsorbPointer(
          absorbing: actionEnCours,
          child: const BarreNavigation(selection: 1),
        ),

        body: SafeArea(
          child: RefreshIndicator(
            color: jaunePrincipal,
            onRefresh: chargerMesTrajets,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 25),

              children: [
                const TexteTraduit(
                  'Vos voyages',
                  style: TextStyle(
                    color: jaunePrincipal,
                    fontSize: 22,
                    fontFamily: 'serif',
                    fontStyle: FontStyle.italic,
                  ),
                ),

                const SizedBox(height: 5),

                Row(
                  children: [
                    const Expanded(
                      child: TexteTraduit(
                        'Mes trajets',
                        style: TextStyle(
                          color: texteBlanc,
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    IconButton(
                      onPressed: chargement || actionEnCours
                          ? null
                          : chargerMesTrajets,
                      icon: const Icon(Icons.refresh, color: jaunePrincipal),
                    ),
                  ],
                ),

                if (!chargement && erreur == null)
                  TexteTraduit(
                    estConducteur ? 'Mode conducteur' : 'Mode passager',
                    style: const TextStyle(color: texteGris),
                  ),

                const SizedBox(height: 25),

                Container(
                  height: 50,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: carteNoire,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    children: [
                      boutonOnglet('À venir', true),
                      boutonOnglet('Passés', false),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                if (actionEnCours) ...[
                  const LinearProgressIndicator(color: jaunePrincipal),
                  const SizedBox(height: 15),
                ],

                if (chargement)
                  const Center(
                    child: CircularProgressIndicator(color: jaunePrincipal),
                  )
                else if (erreur != null)
                  blocErreur(erreur!, chargerMesTrajets)
                else if (liste.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(25),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.directions_car_outlined,
                          color: texteGris,
                          size: 65,
                        ),

                        const SizedBox(height: 15),

                        TexteTraduit(
                          aVenir
                              ? 'Aucun trajet à venir'
                              : 'Aucun trajet passé ou annulé',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: texteBlanc,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 10),

                        const TexteTraduit(
                          'Vos publications et réservations '
                          'apparaîtront ici.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: texteGris),
                        ),
                      ],
                    ),
                  )
                else
                  ...liste.map(carteTrajet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================
//
// PAGE VOIR LES PASSAGERS
//
// =============================================

class PassagersTrajetPage extends StatefulWidget {
  final Map<String, dynamic> trajet;

  const PassagersTrajetPage({super.key, required this.trajet});

  @override
  State<PassagersTrajetPage> createState() => _PassagersTrajetPageState();
}

class _PassagersTrajetPageState extends State<PassagersTrajetPage> {
  bool chargement = false;

  String? erreur;
  String? uidCharge;

  int nombrePassagers = 0;
  int totalPlaces = 0;

  num montantTotal = 0;

  List<Map<String, dynamic>> passagers = [];

  StreamSubscription<User?>? abonnementAuth;

  @override
  void initState() {
    super.initState();

    abonnementAuth = FirebaseAuth.instance.authStateChanges().listen((
      utilisateur,
    ) {
      if (!mounted) return;

      if (utilisateur?.uid != widget.trajet['conducteurId']) {
        setState(() {
          uidCharge = null;
          passagers = [];
          nombrePassagers = 0;
          totalPlaces = 0;
          montantTotal = 0;
          erreur = 'Session non autorisée';
        });
      }
    });

    chargerPassagers();
  }

  @override
  void dispose() {
    abonnementAuth?.cancel();
    super.dispose();
  }

  // =====================================
  // RECUPERER LES PASSAGERS
  // =====================================

  Future<void> chargerPassagers() async {
    if (chargement) return;

    setState(() {
      chargement = true;
      erreur = null;
      uidCharge = null;
      passagers = [];
      nombrePassagers = 0;
      totalPlaces = 0;
      montantTotal = 0;
    });

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null || widget.trajet['conducteurId'] != uid) {
        throw Exception('Accès non autorisé');
      }

      final trajetId = widget.trajet['id'] as String;
      final id = Uri.encodeComponent(trajetId);

      final resultat = await requeteMesTrajets('GET', '/trajets/$id/passagers');

      if (!mounted) return;

      if (FirebaseAuth.instance.currentUser?.uid != uid ||
          resultat['conducteurId'] != uid ||
          resultat['trajetId'] != trajetId) {
        throw Exception('Réponse non autorisée');
      }

      if (resultat['passagers'] is! List ||
          resultat['nombrePassagers'] is! int ||
          resultat['totalPlacesReservees'] is! int ||
          resultat['montantTotal'] is! num) {
        throw Exception('Réponse serveur invalide');
      }

      final liste = <Map<String, dynamic>>[];

      for (final p in resultat['passagers'] as List) {
        if (p is! Map<String, dynamic> ||
            p['nom'] is! String ||
            p['nombrePlaces'] is! int ||
            p['prixTotal'] is! num ||
            !['confirmee', 'terminee'].contains(p['statut'])) {
          throw Exception('Réservation invalide');
        }

        final places = p['nombrePlaces'] as int;
        final prix = p['prixTotal'] as num;

        if (places < 1 || !prix.isFinite || prix < 0) {
          throw Exception('Réservation invalide');
        }

        liste.add(p);
      }

      final places = liste.fold<int>(
        0,
        (total, p) => total + (p['nombrePlaces'] as int),
      );

      final montant = liste.fold<num>(
        0,
        (total, p) => total + (p['prixTotal'] as num),
      );

      final montantServeur = resultat['montantTotal'] as num;

      if (liste.length != resultat['nombrePassagers'] ||
          places != resultat['totalPlacesReservees'] ||
          !montantServeur.isFinite ||
          (montant * 100).round() != (montantServeur * 100).round()) {
        throw Exception('Totaux incohérents');
      }

      setState(() {
        uidCharge = uid;
        passagers = liste;
        nombrePassagers = liste.length;
        totalPlaces = places;
        montantTotal = montantServeur;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erreur = messageErreur(e);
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
  // STATISTIQUES PASSAGERS
  // =====================================

  Widget statistique(String valeur, String titre) {
    return Expanded(
      child: Column(
        children: [
          Text(
            valeur,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: jaunePrincipal,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 5),

          TexteTraduit(
            titre,
            textAlign: TextAlign.center,
            style: const TextStyle(color: texteGris, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // =====================================
  // CARTE PASSAGER
  // =====================================

  Widget cartePassager(Map<String, dynamic> p) {
    final nom = (p['nom'] as String).trim();

    final initiale = nom.isEmpty
        ? '?'
        : String.fromCharCode(nom.runes.first).toUpperCase();

    return panneau(
      Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: jaunePrincipal,
            child: Text(
              initiale,
              style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TexteTraduit(
                  nom.isEmpty ? 'Passager' : nom,
                  activer: nom.isEmpty,
                  style: const TextStyle(
                    color: texteBlanc,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 5),

                TexteTraduit(
                  '${p['nombrePlaces']} place(s) réservée(s)',
                  style: const TextStyle(color: texteGris),
                ),

                const SizedBox(height: 5),

                TexteTraduit(
                  p['statut'] == 'terminee' ? 'Termin\u00e9' : 'Confirm\u00e9',
                  style: TextStyle(color: Colors.greenAccent),
                ),
              ],
            ),
          ),

          TexteTraduit(
            afficherPrix(p['prixTotal']),
            style: const TextStyle(
              color: jaunePrincipal,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // INTERFACE PASSAGERS
  // =====================================

  @override
  Widget build(BuildContext context) {
    final sessionValide =
        uidCharge != null &&
        FirebaseAuth.instance.currentUser?.uid == uidCharge;

    return Scaffold(
      backgroundColor: fondNoir,

      appBar: AppBar(
        backgroundColor: fondNoir,
        foregroundColor: texteBlanc,
        title: const TexteTraduit('Passagers du trajet'),

        actions: [
          IconButton(
            onPressed: chargement ? null : chargerPassagers,
            icon: const Icon(Icons.refresh, color: jaunePrincipal),
          ),
        ],
      ),

      body: SafeArea(
        child: RefreshIndicator(
          color: jaunePrincipal,
          onRefresh: chargerPassagers,

          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),

            children: [
              Text(
                '${widget.trajet['depart']} → '
                '${widget.trajet['destination']}',
                style: const TextStyle(
                  color: texteBlanc,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              TexteTraduit(
                '${afficherDate(widget.trajet['dateDepart'])} '
                'à ${afficherHeure(widget.trajet['dateDepart'])}',
                style: const TextStyle(color: texteGris),
              ),

              const SizedBox(height: 25),

              if (chargement)
                const Center(
                  child: CircularProgressIndicator(color: jaunePrincipal),
                )
              else if (erreur != null || !sessionValide)
                blocErreur(erreur ?? 'Session non autorisée', chargerPassagers)
              else ...[
                panneau(
                  Row(
                    children: [
                      statistique('$nombrePassagers', 'Comptes'),
                      statistique('$totalPlaces', 'Places'),
                      statistique(
                        afficherPrix(montantTotal),
                        'Montant réservé',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 15),

                const TexteTraduit(
                  'Liste des passagers',
                  style: TextStyle(
                    color: texteBlanc,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 15),

                if (passagers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(25),
                    child: Column(
                      children: [
                        Icon(Icons.people_outline, color: texteGris, size: 65),

                        SizedBox(height: 15),

                        TexteTraduit(
                          'Aucun passager pour le moment',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: texteBlanc, fontSize: 17),
                        ),

                        SizedBox(height: 10),

                        TexteTraduit(
                          'Les réservations confirmées '
                          'apparaîtront ici.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: texteGris),
                        ),
                      ],
                    ),
                  )
                else
                  ...passagers.map(cartePassager),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================
//
// PAGE MODIFIER UN TRAJET
//
// =============================================

class ModifierTrajetPage extends StatefulWidget {
  final Map<String, dynamic> trajet;

  const ModifierTrajetPage({super.key, required this.trajet});

  @override
  State<ModifierTrajetPage> createState() => _ModifierTrajetPageState();
}

class _ModifierTrajetPageState extends State<ModifierTrajetPage> {
  late final TextEditingController departController;
  late final TextEditingController arriveeController;
  late final TextEditingController prixController;
  LatLng? departCarte;
  LatLng? destinationCarte;
  List<PointItineraire> etapes = [];

  late DateTime dateChoisie;
  late TimeOfDay heureChoisie;

  late int places;

  bool modificationEnCours = false;
  bool chargementVehicule = true;
  String? erreurVehicule;
  String? typeVehicule;
  int maximumPlaces = 1;
  final uidInitial = FirebaseAuth.instance.currentUser?.uid;
  bool get estMoto => typeVehicule == 'moto';
  bool get sessionValide =>
      uidInitial != null &&
      FirebaseAuth.instance.currentUser?.uid == uidInitial;
  bool get formulairePret =>
      sessionValide &&
      !chargementVehicule &&
      erreurVehicule == null &&
      typeVehicule != null;

  String tr(String fr, String en, String ar) =>
      LangueService.traduire(context, fr: fr, en: en, ar: ar);

  Future<void> chargerVehicule() async {
    if (!mounted || modificationEnCours) return;
    setState(() {
      chargementVehicule = true;
      erreurVehicule = null;
      typeVehicule = null;
    });
    try {
      if (!sessionValide || widget.trajet['conducteurId'] != uidInitial) {
        throw Exception('Modification interdite');
      }
      final resultat = await requeteVehiculeModification();
      if (!mounted) return;
      if (!sessionValide || resultat['uid'] != uidInitial) {
        throw Exception('Session modifiée');
      }
      final v = resultat['vehicule'];
      if (v is! Map || v['conducteurId'] != uidInitial) {
        throw Exception('Véhicule introuvable');
      }
      final type = v['type'];
      final capacite = v['nombrePlaces'];
      if ((type != 'moto' && type != 'voiture') ||
          capacite is! int ||
          capacite < 1 ||
          capacite > (type == 'moto' ? 1 : 4)) {
        throw Exception('Véhicule invalide');
      }
      final ancienType = widget.trajet['typeVehicule'];
      if (ancienType != null && ancienType != type) {
        throw Exception(
          'Le véhicule a changé. Annulez ce trajet et publiez un nouveau trajet.',
        );
      }
      setState(() {
        typeVehicule = type as String;
        maximumPlaces = capacite;
        places = estMoto ? 1 : places.clamp(1, maximumPlaces).toInt();
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          erreurVehicule = messageErreur(e);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          chargementVehicule = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>> requeteVehiculeModification() =>
      requeteMesTrajets('GET', '/profil/vehicule');

  @override
  void initState() {
    super.initState();

    final itineraire = PointItineraire.lire(widget.trajet['itineraire']);
    if (itineraire.isNotEmpty) {
      departCarte = itineraire.first.position;
      destinationCarte = itineraire.last.position;
      etapes = itineraire.sublist(1, itineraire.length - 1);
    }

    departController = TextEditingController(text: widget.trajet['depart']);

    arriveeController = TextEditingController(
      text: widget.trajet['destination'],
    );

    prixController = TextEditingController(
      text: widget.trajet['prix'].toString(),
    );

    dateChoisie = DateTime.parse(widget.trajet['dateDepart']).toLocal();

    heureChoisie = TimeOfDay.fromDateTime(dateChoisie);

    places = widget.trajet['placesTotales'] as int;
    chargerVehicule();
  }

  @override
  void dispose() {
    departController.dispose();
    arriveeController.dispose();
    prixController.dispose();
    super.dispose();
  }

  void afficherMessage(String texte) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: TexteTraduit(texte)));
  }

  // =====================================
  // CHOISIR DATE
  // =====================================

  Future<void> choisirDate() async {
    if (modificationEnCours) return;

    final maintenant = DateTime.now();

    final minimum = DateTime(maintenant.year, maintenant.month, maintenant.day);

    final limite = DateTime(maintenant.year + 10);

    final maximum = dateChoisie.isAfter(limite) ? dateChoisie : limite;

    final resultat = await showDatePicker(
      context: context,

      initialDate: dateChoisie.isBefore(minimum) ? minimum : dateChoisie,

      firstDate: minimum,
      lastDate: maximum,
    );

    if (!mounted || resultat == null) return;

    setState(() => dateChoisie = resultat);
  }

  // =====================================
  // CHOISIR HEURE
  // =====================================

  Future<void> choisirHeure() async {
    if (modificationEnCours) return;

    final resultat = await showTimePicker(
      context: context,
      initialTime: heureChoisie,
    );

    if (!mounted || resultat == null) return;

    setState(() => heureChoisie = resultat);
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
  // ENREGISTRER MODIFICATION
  // =====================================

  Future<void> modifierTrajet() async {
    if (modificationEnCours || !formulairePret) return;

    final depart = departController.text.trim();
    final destination = arriveeController.text.trim();

    final itineraire = preparerItineraire(
      depart,
      departCarte,
      etapes,
      destination,
      destinationCarte,
    );
    if ((departCarte != null ||
            destinationCarte != null ||
            etapes.isNotEmpty) &&
        itineraire.isEmpty) {
      afficherMessage('Choisissez le départ et la destination sur la carte');
      return;
    }

    final prix = double.tryParse(
      prixController.text.trim().replaceAll(',', '.'),
    );

    if (depart.isEmpty ||
        destination.isEmpty ||
        depart.length > 150 ||
        destination.length > 150 ||
        (!estMoto && depart.toLowerCase() == destination.toLowerCase())) {
      afficherMessage('Départ ou destination invalide');
      return;
    }

    if (prix == null || !prix.isFinite || prix <= 0 || prix > 1000) {
      afficherMessage('Prix invalide');
      return;
    }

    if (places < 1 || places > maximumPlaces || (estMoto && places != 1)) {
      afficherMessage('Nombre de places invalide');
      return;
    }

    final dateDepart = DateTime(
      dateChoisie.year,
      dateChoisie.month,
      dateChoisie.day,
      heureChoisie.hour,
      heureChoisie.minute,
    );

    if (!dateDepart.isAfter(DateTime.now())) {
      afficherMessage('Choisissez une date et une heure futures');
      return;
    }

    final confirmation = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,

        title: const TexteTraduit(
          'Confirmer la modification',
          style: TextStyle(color: texteBlanc),
        ),

        content: const TexteTraduit(
          'Voulez-vous enregistrer les modifications ?',
          style: TextStyle(color: texteGris),
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const TexteTraduit('Retour'),
          ),

          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const TexteTraduit(
              'Confirmer',
              style: TextStyle(color: jaunePrincipal),
            ),
          ),
        ],
      ),
    );

    if (!mounted ||
        confirmation != true ||
        modificationEnCours ||
        !formulairePret) {
      return;
    }

    setState(() {
      modificationEnCours = true;
    });

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null || widget.trajet['conducteurId'] != uid) {
        throw Exception('Modification interdite');
      }

      final id = Uri.encodeComponent(widget.trajet['id'] as String);

      final resultat = await requeteMesTrajets(
        'PATCH',
        '/trajets/$id',
        donnees: {
          'depart': depart,
          'destination': destination,
          'dateDepart': dateDepart.toUtc().toIso8601String(),
          'prix': prix,
          'placesTotales': places,
          if (itineraire.isNotEmpty) 'itineraire': itineraire,
        },
      );

      if (!mounted) return;

      final modifie = resultat['trajet'];

      if (resultat['trajetId'] != widget.trajet['id'] ||
          modifie is! Map ||
          modifie['id'] != widget.trajet['id'] ||
          modifie['conducteurId'] != uid) {
        throw Exception('Modification non confirmée');
      }

      setState(() {
        modificationEnCours = false;
      });

      Navigator.pop(context, true);
    } catch (e) {
      afficherMessage(messageErreur(e));
    } finally {
      if (mounted && modificationEnCours) {
        setState(() {
          modificationEnCours = false;
        });
      }
    }
  }

  // =====================================
  // CHAMP DE SAISIE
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
      padding: const EdgeInsets.only(bottom: 15),

      child: TextField(
        controller: controller,
        keyboardType: clavier,
        enabled: !modificationEnCours,
        style: const TextStyle(color: texteBlanc),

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
                  onPressed: modificationEnCours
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
  // CARTE DATE ET HEURE
  // =====================================

  Widget carteSelection(
    String titre,
    String valeur,
    IconData icone,
    VoidCallback action,
  ) {
    return InkWell(
      onTap: modificationEnCours ? null : action,

      child: panneau(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icone, color: jaunePrincipal, size: 20),

                const SizedBox(width: 8),

                TexteTraduit(titre, style: const TextStyle(color: texteGris)),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              valeur,
              style: const TextStyle(
                color: texteBlanc,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // INTERFACE MODIFICATION
  // =====================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !modificationEnCours,

      child: Scaffold(
        backgroundColor: fondNoir,

        appBar: AppBar(
          backgroundColor: fondNoir,
          foregroundColor: texteBlanc,
          title: const TexteTraduit('Modifier le trajet'),
        ),

        body: SafeArea(
          child: chargementVehicule
              ? const Center(
                  child: CircularProgressIndicator(color: jaunePrincipal),
                )
              : !formulairePret
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TexteTraduit(
                          erreurVehicule ?? 'Session non autorisée',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: texteGris),
                        ),
                        TextButton(
                          onPressed: chargerVehicule,
                          child: const TexteTraduit('Actualiser'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(24),

                  children: [
                    const TexteTraduit(
                      'Modifier votre trajet',
                      style: TextStyle(
                        color: texteBlanc,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 25),

                    panneau(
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
                            child: TexteTraduit(
                              estMoto ? 'Moto' : 'Voiture',
                              style: const TextStyle(color: texteBlanc),
                            ),
                          ),
                          if (estMoto)
                            const Text(
                              'Oujda',
                              style: TextStyle(color: jaunePrincipal),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 15),
                    champ(
                      estMoto
                          ? tr(
                              'Quartier de départ',
                              'Pickup neighbourhood',
                              'عنوان الانطلاق',
                            )
                          : 'Ville de départ',
                      Icons.radio_button_checked,
                      departController,
                      pointCarte: PointCarteTrajet.depart,
                    ),

                    champ(
                      estMoto
                          ? tr(
                              'Quartier de destination',
                              'Destination neighbourhood',
                              'عنوان الوجهة',
                            )
                          : "Ville d'arrivée",
                      Icons.location_on_outlined,
                      arriveeController,
                      pointCarte: PointCarteTrajet.destination,
                    ),

                    EtapesTrajet(
                      etapes: etapes,
                      moto: estMoto,
                      actif: !modificationEnCours,
                      onChange: (nouvelOrdre) =>
                          setState(() => etapes = nouvelOrdre),
                    ),

                    Row(
                      children: [
                        Expanded(
                          child: carteSelection(
                            'Date',
                            '${dateChoisie.day}/'
                                '${dateChoisie.month}/'
                                '${dateChoisie.year}',
                            Icons.calendar_month,
                            choisirDate,
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: carteSelection(
                            'Heure',
                            heureChoisie.format(context),
                            Icons.access_time,
                            choisirHeure,
                          ),
                        ),
                      ],
                    ),

                    panneau(
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const TexteTraduit(
                                  'Places disponibles',
                                  style: TextStyle(
                                    color: texteBlanc,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),

                                TexteTraduit(
                                  estMoto
                                      ? tr(
                                          '1 passager',
                                          '1 passenger',
                                          'راكب واحد',
                                        )
                                      : 'Maximum $maximumPlaces',
                                  style: const TextStyle(
                                    color: texteGris,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          IconButton(
                            onPressed:
                                !estMoto && places > 1 && !modificationEnCours
                                ? () => setState(() => places--)
                                : null,
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              color: jaunePrincipal,
                            ),
                          ),

                          TexteTraduit(
                            '$places',
                            style: const TextStyle(
                              color: texteBlanc,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          IconButton(
                            onPressed:
                                !estMoto &&
                                    places < maximumPlaces &&
                                    !modificationEnCours
                                ? () => setState(() => places++)
                                : null,
                            icon: const Icon(
                              Icons.add_circle_outline,
                              color: jaunePrincipal,
                            ),
                          ),
                        ],
                      ),
                    ),

                    champ(
                      'Prix par place (DH)',
                      Icons.payments_outlined,
                      prixController,
                      clavier: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),

                    const SizedBox(height: 15),

                    if (modificationEnCours)
                      const Center(
                        child: CircularProgressIndicator(color: jaunePrincipal),
                      )
                    else
                      boutonTrajet(
                        'Enregistrer les modifications',
                        Icons.save_outlined,
                        modifierTrajet,
                      ),

                    TextButton(
                      onPressed: modificationEnCours
                          ? null
                          : () => Navigator.pop(context, false),

                      child: const TexteTraduit(
                        'Retour sans modifier',
                        style: TextStyle(color: texteGris),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

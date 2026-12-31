import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;

import 'textes_traduits.dart';
import 'langue_service.dart';
import 'bonjour_utilisateur.dart';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'carte_trajet_page.dart';
import 'main.dart';
import 'navigation.dart';
import 'notifications_page.dart' show NotificationsPage;
import 'resultats_page.dart';

class AccueilPage extends StatefulWidget {
  const AccueilPage({super.key});

  @override
  State<AccueilPage> createState() => _AccueilPageState();
}

class _AccueilPageState extends State<AccueilPage>
    with WidgetsBindingObserver {
  static const _adresseApi = 'http://127.0.0.1:8081';

  int? notificationsNonLues;
  int _versionNotifications = 0;

  StreamSubscription<RemoteMessage>? _abonnementNotifications;
  StreamSubscription<User?>? _session;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _session = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;

      _versionNotifications++;

      setState(() => notificationsNonLues = null);

      if (user != null) {
        unawaited(chargerCompteurNotifications());
      }
    });

    _abonnementNotifications =
        FirebaseMessaging.onMessage.listen((message) {
          if (message.data['destinataireId'] ==
              FirebaseAuth.instance.currentUser?.uid) {
            chargerCompteurNotifications();
          }
        });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(chargerCompteurNotifications());
    }
  }

  Future<void> chargerCompteurNotifications() async {
    if (!mounted) return;

    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final requete = ++_versionNotifications;

    bool valide() =>
        mounted &&
            FirebaseAuth.instance.currentUser?.uid == utilisateur.uid &&
            requete == _versionNotifications;

    try {
      final token = await utilisateur.getIdToken();

      if (!valide()) return;

      if (token == null || token.isEmpty) {
        throw Exception('Session invalide');
      }

      final response = await http.get(
        Uri.parse('$_adresseApi/notifications'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (!valide()) return;

      if (response.statusCode != 200) {
        throw Exception('Erreur HTTP');
      }

      final resultat = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      final nombre =
      resultat is Map ? resultat['nonLues'] : null;

      if (nombre is! int || nombre < 0) {
        throw Exception('Compteur invalide');
      }

      setState(() => notificationsNonLues = nombre);
    } catch (_) {
      if (valide()) {
        setState(() => notificationsNonLues = null);
      }
    }
  }

  Future<void> ouvrirNotifications() async {
    if (FirebaseAuth.instance.currentUser == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NotificationsPage(),
      ),
    );

    if (mounted) {
      await chargerCompteurNotifications();
    }
  }

  final depart = TextEditingController(text: 'Oujda');
  final arrivee = TextEditingController(text: 'Nador');

  DateTime? date;
  int passagers = 1;
  bool moto = false;

  final departMoto = TextEditingController();
  final destinationMoto = TextEditingController();

  LatLng? departVoitureCarte;
  LatLng? destinationVoitureCarte;
  LatLng? departMotoCarte;
  LatLng? destinationMotoCarte;

  String tr(String fr, String en, String ar) =>
      LangueService.traduire(
        context,
        fr: fr,
        en: en,
        ar: ar,
      );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _session?.cancel();
    _abonnementNotifications?.cancel();

    departMoto.dispose();
    destinationMoto.dispose();
    depart.dispose();
    arrivee.dispose();

    super.dispose();
  }

  void message(String texte) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(texte),
      ),
    );
  }

  Future<void> choisirDate() async {
    final maintenant = DateTime.now();

    final minimum = DateTime(
      maintenant.year,
      maintenant.month,
      maintenant.day,
    );

    final selection = date;
    final resultat = await showDatePicker(
      context: context,
      initialDate: selection == null || selection.isBefore(minimum)
          ? minimum
          : selection,
      firstDate: minimum,
      lastDate: DateTime(2035),
    );

    if (resultat != null && mounted) {
      setState(() => date = resultat);
    }
  }

  Future<void> selectionnerSurCarte({
    required bool pourMoto,
    required PointCarteTrajet point,
  }) async {
    final selection =
    await Navigator.of(context).push<SelectionCarteTrajet>(
      MaterialPageRoute(
        builder: (_) => CarteTrajetPage(
          departInitial:
          pourMoto ? departMotoCarte : departVoitureCarte,
          destinationInitiale: pourMoto
              ? destinationMotoCarte
              : destinationVoitureCarte,
          pointSelectionneInitial: point,
          villeDepartInitiale:
              (pourMoto ? departMotoCarte : departVoitureCarte) == null
              ? null
              : (pourMoto ? departMoto : depart).text,
          villeDestinationInitiale:
              (pourMoto ? destinationMotoCarte : destinationVoitureCarte) ==
                  null
              ? null
              : (pourMoto ? destinationMoto : arrivee).text,
          pourMoto: pourMoto,
          quartiers: pourMoto,
        ),
      ),
    );

    if (!mounted || selection == null) return;

    setState(() {
      if (selection.departModifie) {
        (pourMoto ? departMoto : depart).text =
            selection.villeDepart ?? '';
      }

      if (selection.destinationModifie) {
        (pourMoto ? destinationMoto : arrivee).text =
            selection.villeDestination ?? '';
      }

      if (pourMoto) {
        departMotoCarte = selection.depart;
        destinationMotoCarte = selection.destination;
      } else {
        departVoitureCarte = selection.depart;
        destinationVoitureCarte = selection.destination;
      }
    });
  }

  void effacerPointCarte({
    required bool pourMoto,
    required bool departPoint,
  }) {
    setState(() {
      if (pourMoto) {
        if (departPoint) {
          departMotoCarte = null;
        } else {
          destinationMotoCarte = null;
        }
      } else if (departPoint) {
        departVoitureCarte = null;
      } else {
        destinationVoitureCarte = null;
      }
    });
  }

  String textePointCarte(LatLng? point) => point == null
      ? tr(
    'Choisir sur la carte',
    'Choose on map',
    'اختر على الخريطة',
  )
      : '${tr('Carte', 'Map', 'الخريطة')} : '
      '${point.latitude.toStringAsFixed(5)}, '
      '${point.longitude.toStringAsFixed(5)}';

  void rechercher() {
    if (moto) {
      final adresse = departMoto.text.trim();
      final destination = destinationMoto.text.trim();

      if (adresse.isEmpty ||
          destination.isEmpty ||
          adresse.length > 150 ||
          destination.length > 150) {
        message(
          tr(
            'Veuillez remplir tous les champs',
            'Please fill in all fields',
            'يرجى ملء جميع الحقول',
          ),
        );

        return;
      }

      afficherPage(
        context,
        ResultatsPage(
          depart: adresse,
          arrivee: destination,
          passagers: 1,
          typeVehicule: 'moto',
          dateRecherche: date,
        ),
      );

      return;
    }

    String villeDepart = depart.text.trim();
    String villeArrivee = arrivee.text.trim();

    if (villeDepart.isEmpty || villeArrivee.isEmpty) {
      message('Veuillez remplir les villes');
      return;
    }

    if (villeDepart.toLowerCase() ==
        villeArrivee.toLowerCase()) {
      message('Choisissez deux villes différentes');
      return;
    }

    afficherPage(
      context,
      ResultatsPage(
        depart: villeDepart,
        arrivee: villeArrivee,
        passagers: passagers,
        dateRecherche: date,
      ),
    );
  }

  Widget champVille(
      String titre,
      TextEditingController controller,
      IconData icone, {
        required bool pourMoto,
        required bool departPoint,
      }) {
    final point = pourMoto
        ? (departPoint
        ? departMotoCarte
        : destinationMotoCarte)
        : (departPoint
        ? departVoitureCarte
        : destinationVoitureCarte);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: fondNoir,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            icone,
            color: jaunePrincipal,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (_) {
                if (point != null) {
                  effacerPointCarte(
                    pourMoto: pourMoto,
                    departPoint: departPoint,
                  );
                }
              },
              style: const TextStyle(
                color: texteBlanc,
              ),
              decoration: InputDecoration(
                label: TexteTraduit(titre),
                labelStyle: const TextStyle(
                  color: texteGris,
                ),
                border: InputBorder.none,
                helperText:
                point == null ? null : textePointCarte(point),
                helperStyle: const TextStyle(
                  color: jaunePrincipal,
                ),
                suffixIcon: IconButton(
                  tooltip: tr(
                    'Choisir sur la carte',
                    'Choose on map',
                    'اختر على الخريطة',
                  ),
                  onPressed: () => selectionnerSurCarte(
                    pourMoto: pourMoto,
                    point: departPoint
                        ? PointCarteTrajet.depart
                        : PointCarteTrajet.destination,
                  ),
                  icon: Icon(
                    Icons.map_outlined,
                    color: point == null
                        ? texteGris
                        : jaunePrincipal,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget trajetPopulaire(
      String destination,
      String info,
      int prix,
      ) {
    return InkWell(
      onTap: () {
        afficherPage(
          context,
          ResultatsPage(
            depart: 'Oujda',
            arrivee: destination,
            passagers: 1,
          ),
        );
      },
      child: carteSombre(
        Row(
          children: [
            const Icon(
              Icons.directions_car_outlined,
              color: jaunePrincipal,
              size: 32,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Oujda → $destination',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 5),
                  TexteTraduit(
                    info,
                    style: const TextStyle(
                      color: texteGris,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            TexteTraduit(
              '$prix DH',
              style: const TextStyle(
                color: jaunePrincipal,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fondNoir,
      bottomNavigationBar: const BarreNavigation(
        selection: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: BonjourUtilisateur(),
                  ),
                  IconButton(
                    tooltip: tr(
                      'Notifications',
                      'Notifications',
                      'الإشعارات',
                    ),
                    icon: Badge(
                      isLabelVisible:
                      (notificationsNonLues ?? 0) > 0,
                      backgroundColor: const Color(0xFFC62828),
                      textColor: Colors.white,
                      label: Text(
                        (notificationsNonLues ?? 0) > 99
                            ? '99+'
                            : '${notificationsNonLues ?? 0}',
                      ),
                      child: const Icon(
                        Icons.notifications_outlined,
                      ),
                    ),
                    color: jaunePrincipal,
                    iconSize: 28,
                    onPressed: ouvrirNotifications,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              const TexteTraduit(
                'Où allez-vous ?',
                style: TextStyle(
                  fontSize: 29,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 25),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(
                      Icons.directions_car_outlined,
                    ),
                    label: TexteTraduit('Voiture'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.two_wheeler),
                    label: TexteTraduit('Moto'),
                  ),
                ],
                selected: {moto},
                onSelectionChanged: (choix) =>
                    setState(() => moto = choix.first),
              ),
              const SizedBox(height: 15),
              carteSombre(
                Column(
                  children: [
                    if (moto) ...[
                      Row(
                        children: [
                          const Icon(
                            Icons.location_city,
                            color: jaunePrincipal,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${tr('Ville', 'City', 'المدينة')} : Oujda',
                            ),
                          ),
                          const Icon(
                            Icons.lock_outline,
                            color: texteGris,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      champVille(
                        tr(
                          'Adresse de départ',
                          'Pickup address',
                          'عنوان الانطلاق',
                        ),
                        departMoto,
                        Icons.radio_button_checked,
                        pourMoto: true,
                        departPoint: true,
                      ),
                      champVille(
                        tr(
                          'Adresse de destination',
                          'Destination address',
                          'عنوان الوجهة',
                        ),
                        destinationMoto,
                        Icons.location_on_outlined,
                        pourMoto: true,
                        departPoint: false,
                      ),
                    ] else ...[
                      champVille(
                        'Départ',
                        depart,
                        Icons.radio_button_checked,
                        pourMoto: false,
                        departPoint: true,
                      ),
                      IconButton(
                        onPressed: () {
                          final temp = depart.text;
                          final tempCarte = departVoitureCarte;

                          setState(() {
                            depart.text = arrivee.text;
                            arrivee.text = temp;

                            departVoitureCarte =
                                destinationVoitureCarte;

                            destinationVoitureCarte = tempCarte;
                          });
                        },
                        icon: const Icon(
                          Icons.swap_vert,
                          color: jaunePrincipal,
                        ),
                      ),
                      champVille(
                        'Arrivée',
                        arrivee,
                        Icons.location_on_outlined,
                        pourMoto: false,
                        departPoint: false,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: date != null
                              ? InputChip(
                                  label: Text(
                                    MaterialLocalizations.of(context)
                                        .formatCompactDate(date!),
                                  ),
                                  onPressed: choisirDate,
                                  onDeleted: () => setState(() => date = null),
                                  deleteButtonTooltipMessage: tr(
                                    'Effacer la date',
                                    'Clear date',
                                    'مسح التاريخ',
                                  ),
                                )
                              : OutlinedButton.icon(
                                  onPressed: choisirDate,
                                  icon: const Icon(Icons.calendar_month),
                                  label: Text(
                                    tr(
                                      'Toutes les dates',
                                      'All dates',
                                      'جميع التواريخ',
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: moto
                              ? Row(
                            children: [
                              const Icon(
                                Icons.person_outline,
                                color: jaunePrincipal,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  tr(
                                    '1 passager',
                                    '1 passenger',
                                    'راكب واحد',
                                  ),
                                ),
                              ),
                            ],
                          )
                              : DropdownButtonFormField<int>(
                            initialValue: passagers,
                            decoration:
                            const InputDecoration(
                              label: TexteTraduit(
                                'Passagers',
                              ),
                            ),
                            items: [1, 2, 3, 4].map((n) {
                              return DropdownMenuItem(
                                value: n,
                                child: TexteTraduit('$n'),
                              );
                            }).toList(),
                            onChanged: (n) {
                              setState(
                                    () => passagers = n ?? 1,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    boutonOr('Rechercher', rechercher),
                  ],
                ),
              ),
              if (!moto) ...[
                const SizedBox(height: 25),
                Row(
                  mainAxisAlignment:
                  MainAxisAlignment.spaceBetween,
                  children: [
                    const TexteTraduit(
                      'Trajets populaires',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                      ),
                    ),
                    TextButton(
                      onPressed: rechercher,
                      child: const TexteTraduit(
                        'Voir tout',
                      ),
                    ),
                  ],
                ),
                trajetPopulaire(
                  'Nador',
                  "Aujourd'hui · 08:30 · 3 places",
                  35,
                ),
                trajetPopulaire(
                  'Fès',
                  'Demain · 10:00 · 2 places',
                  120,
                ),
                trajetPopulaire(
                  'Berkane',
                  "Aujourd'hui · 17:15 · 4 places",
                  20,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
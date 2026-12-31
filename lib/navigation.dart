import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'main.dart';
import 'accueil_page.dart';
import 'mes_trajets_page.dart';
import 'publier_trajet_page.dart';
import 'messages_page.dart';
import 'profil_page.dart';

// =====================================
// ADRESSE DU BACK-END
// =====================================

const adresseApiNavigation = fiftyFiftyApiUrl;

// =====================================
// AFFICHER UNE PAGE
// =====================================

void afficherPage(BuildContext context, Widget page) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

// =====================================
// ALLER A L'ACCUEIL
// =====================================

void allerAccueil(BuildContext context) {
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const AccueilPage()),
    (route) => false,
  );
}

// =====================================
// CARTE SOMBRE
// =====================================

Widget carteSombre(Widget enfant) {
  return Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: carteNoire,
      borderRadius: BorderRadius.circular(18),
    ),
    child: enfant,
  );
}

// =====================================
// BOUTON OR
// =====================================

Widget boutonOr(String titre, VoidCallback action) {
  return SizedBox(
    width: double.infinity,
    height: 54,
    child: ElevatedButton(
      onPressed: action,
      style: ElevatedButton.styleFrom(
        backgroundColor: jaunePrincipal,
        foregroundColor: Colors.black,
      ),
      child: TexteTraduit(
        titre,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
      ),
    ),
  );
}

// =====================================
// BARRE DE NAVIGATION
// =====================================

class BarreNavigation extends StatefulWidget {
  final int selection;

  const BarreNavigation({super.key, required this.selection});

  @override
  State<BarreNavigation> createState() => _BarreNavigationState();
}

class _BarreNavigationState extends State<BarreNavigation>
    with WidgetsBindingObserver {
  // PAR DEFAUT, MASQUER PUBLIER

  String role = 'passager';

  String? uidRole;

  bool chargementRole = false;

  bool navigationEnCours = false;

  int versionRequete = 0;

  Timer? actualisation;

  StreamSubscription<User?>? abonnementAuth;

  bool get estConducteur {
    final utilisateur = FirebaseAuth.instance.currentUser;

    return utilisateur != null &&
        uidRole == utilisateur.uid &&
        role == 'conducteur';
  }

  // =====================================
  // INITIALISATION
  // =====================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    // VERIFIER LE ROLE A LA CONNEXION

    abonnementAuth = FirebaseAuth.instance.authStateChanges().listen((
      utilisateur,
    ) {
      if (!mounted) return;

      versionRequete++;

      setState(() {
        role = 'passager';
        uidRole = null;
        chargementRole = false;
      });

      if (utilisateur != null) {
        chargerRole();
      }
    });

    // ACTUALISER LE ROLE SUR LA PAGE PROFIL
    // POUR DETECTER UN CHANGEMENT DE MODE

    actualisation = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted ||
          widget.selection != 4 ||
          chargementRole ||
          navigationEnCours) {
        return;
      }

      if (ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      final etat = WidgetsBinding.instance.lifecycleState;

      if (etat != null && etat != AppLifecycleState.resumed) {
        return;
      }

      chargerRole();
    });
  }

  // =====================================
  // ACTUALISER AU RETOUR DANS L'APPLICATION
  // =====================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      chargerRole();
    }
  }

  // =====================================
  // LIBERER LES RESSOURCES
  // =====================================

  @override
  void dispose() {
    actualisation?.cancel();

    abonnementAuth?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    versionRequete++;

    super.dispose();
  }

  // =====================================
  // RECUPERER ROLE DEPUIS BACK-END
  // GET /profil
  // =====================================

  Future<bool> chargerRole() async {
    if (!mounted) return false;

    final version = ++versionRequete;

    chargementRole = true;

    String nouveauRole = 'passager';

    String? uid;

    try {
      // 1. UTILISATEUR CONNECTE

      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null) {
        return false;
      }

      uid = utilisateur.uid;

      // 2. TOKEN FIREBASE

      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        return false;
      }

      if (!mounted ||
          version != versionRequete ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        return false;
      }

      // 3. REQUETE GET /profil

      final response = await http
          .get(
            Uri.parse('$adresseApiNavigation/profil'),

            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      // 4. VERIFIER SESSION

      if (!mounted ||
          version != versionRequete ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        return false;
      }

      // 5. VERIFIER REPONSE

      if (response.statusCode != 200) {
        return false;
      }

      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is! Map<String, dynamic> || resultat['uid'] != uid) {
        return false;
      }

      // 6. RECUPERER ROLE

      final roleServeur = resultat['role'];

      if (roleServeur == 'conducteur') {
        nouveauRole = 'conducteur';
      } else {
        nouveauRole = 'passager';
      }

      return nouveauRole == 'conducteur';
    } catch (_) {
      // EN CAS D'ERREUR, MASQUER PUBLIER

      nouveauRole = 'passager';

      return false;
    } finally {
      if (mounted && version == versionRequete) {
        chargementRole = false;

        final uidActuel = FirebaseAuth.instance.currentUser?.uid;

        if (uid == null || uidActuel != uid) {
          nouveauRole = 'passager';
          uid = null;
        }

        if (role != nouveauRole || uidRole != uid) {
          setState(() {
            role = nouveauRole;
            uidRole = uid;
          });
        }
      }
    }
  }

  // =====================================
  // NAVIGUER VERS UNE PAGE
  // =====================================

  Future<void> ouvrirPage(int index, Widget page) async {
    if (navigationEnCours || widget.selection == index) {
      return;
    }

    navigationEnCours = true;

    try {
      // PROTECTION SUPPLEMENTAIRE DE PUBLIER

      if (index == 2) {
        final autorise = await chargerRole();

        if (!mounted) return;

        if (!autorise || !estConducteur) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: TexteTraduit(
                'Passez en mode conducteur pour publier un trajet',
              ),
            ),
          );

          return;
        }
      }

      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => page),
      );
    } finally {
      navigationEnCours = false;
    }
  }

  // =====================================
  // INTERFACE GRAPHIQUE
  // =====================================

  @override
  Widget build(BuildContext context) {
    // CONSERVER LES INDICES ORIGINAUX

    final pages = <Widget>[
      const AccueilPage(),
      const MesTrajetsPage(),
      const PublierTrajetPage(),
      const MessagesPage(),
      const ProfilPage(),
    ];

    final icones = <IconData>[
      Icons.home_outlined,
      Icons.route_outlined,
      Icons.add_circle_outline,
      Icons.chat_bubble_outline,
      Icons.person_outline,
    ];

    final titres = ['Accueil', 'Trajets', 'Publier', 'Messages', 'Profil'];

    // =====================================
    // AFFICHER SELON LE ROLE
    // =====================================

    final indicesVisibles = <int>[
      0, // Accueil
      1, // Trajets

      if (estConducteur) 2, // Publier uniquement conducteur

      3, // Messages
      4, // Profil
    ];

    return SafeArea(
      child: Container(
        color: carteNoire,

        padding: const EdgeInsets.symmetric(vertical: 10),

        child: Row(
          children: indicesVisibles.map((index) {
            final actif = widget.selection == index;

            return Expanded(
              child: InkWell(
                onTap: () {
                  ouvrirPage(index, pages[index]);
                },

                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Icon(
                      icones[index],

                      color: actif ? jaunePrincipal : texteGris,
                    ),

                    const SizedBox(height: 4),

                    TexteTraduit(
                      titres[index],

                      style: TextStyle(
                        fontSize: 10,

                        color: actif ? jaunePrincipal : texteGris,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

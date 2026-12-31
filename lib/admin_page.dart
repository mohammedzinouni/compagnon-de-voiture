import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';
import 'assistance_page.dart';
import 'utilisateurs_admin_page.dart';
import 'historique_admin_page.dart';
import 'dossiers_admin_page.dart';
import 'mot_de_passe_admin.dart';
import 'notification_service.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'main.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  // =====================================
  // COULEURS FIFTYFIFTY
  // =====================================

  static const fondNoir = Color(0xFF000000);
  static const carteNoire = Color(0xFF141419);
  static const jaunePrincipal = Color(0xFFD9B451);
  static const texteBlanc = Color(0xFFFFFFFF);
  static const texteGris = Color(0xFFAAA7B0);

  static const adresseApi = fiftyFiftyApiUrl;

  bool chargement = true;
  bool adminAutorise = false;
  bool deconnexionEnCours = false;

  String erreur = '';

  int versionSession = 0;

  StreamSubscription<User?>? abonnementAuth;

  // =====================================
  // INITIALISATION
  // =====================================

  @override
  void initState() {
    super.initState();

    abonnementAuth = FirebaseAuth.instance.authStateChanges().listen((user) {
      verifierSession();
    });
  }

  @override
  void dispose() {
    versionSession++;
    abonnementAuth?.cancel();
    super.dispose();
  }

  // =====================================
  // VERIFIER LA SESSION ADMINISTRATEUR
  // =====================================

  Future<void> verifierSession() async {
    if (!mounted || deconnexionEnCours) return;

    final version = ++versionSession;

    setState(() {
      chargement = true;
      adminAutorise = false;
      erreur = '';
    });

    try {
      // 1. Recuperer utilisateur Firebase

      final utilisateur = FirebaseAuth.instance.currentUser;

      if (utilisateur == null) {
        throw Exception('Utilisateur non connecté');
      }

      // 2. Recuperer token Firebase

      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Token Firebase introuvable');
      }

      // 3. Envoyer token au serveur Dart

      final response = await http
          .get(
            Uri.parse('$adresseApi/admin/session'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      // Verifier que la session n'a pas change

      if (!mounted ||
          version != versionSession ||
          FirebaseAuth.instance.currentUser?.uid != utilisateur.uid) {
        return;
      }

      // 4. Verifier la reponse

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

      // 5. Confirmer les droits administrateur

      if (resultat is! Map<String, dynamic> ||
          resultat['admin'] != true ||
          resultat['uid'] != utilisateur.uid) {
        throw Exception('Session administrateur invalide');
      }

      setState(() {
        adminAutorise = true;
      });
    } catch (e) {
      if (!mounted || version != versionSession) return;

      setState(() {
        adminAutorise = false;

        erreur = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted && version == versionSession) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // =====================================
  // DECONNEXION
  // =====================================

  Future<void> seDeconnecter() async {
    if (deconnexionEnCours) return;

    versionSession++;

    setState(() {
      deconnexionEnCours = true;
      adminAutorise = false;
    });

    try {
      await NotificationService.deconnecter();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const PageBienvenue()),
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        deconnexionEnCours = false;
      });

      await verifierSession();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: TexteTraduit('Erreur de déconnexion')),
      );
    }
  }

  // =====================================
  // MESSAGE TEMPORAIRE
  // =====================================

  void fonctionnalite(String titre) {
    if (!adminAutorise || deconnexionEnCours) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit('$titre : bientôt disponible'),
        backgroundColor: carteNoire,
      ),
    );
  }

  // =====================================
  // CARTE ADMINISTRATEUR
  // =====================================

  Widget carteAdmin({
    required IconData icone,
    required String titre,
    required String description,
    required VoidCallback action,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: action,
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: jaunePrincipal.withAlpha(25),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icone, color: jaunePrincipal, size: 27),
                ),

                const SizedBox(width: 15),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TexteTraduit(
                        titre,
                        style: const TextStyle(
                          color: texteBlanc,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      TexteTraduit(
                        description,
                        style: const TextStyle(color: texteGris, fontSize: 13),
                      ),
                    ],
                  ),
                ),

                const Icon(Icons.chevron_right, color: texteGris),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // TABLEAU DE BORD
  // =====================================

  Widget tableauDeBord() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Row(
          children: [
            CircleAvatar(
              radius: 33,
              backgroundColor: carteNoire,
              child: Icon(
                Icons.admin_panel_settings,
                color: jaunePrincipal,
                size: 38,
              ),
            ),

            SizedBox(width: 15),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TexteTraduit(
                    'Administration',
                    style: TextStyle(
                      color: texteBlanc,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  SizedBox(height: 5),

                  TexteTraduit(
                    'Tableau de bord',
                    style: TextStyle(color: texteGris, fontSize: 15),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 25),

        // Session securisee
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: carteNoire,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(Icons.verified_user, color: Colors.greenAccent),

              SizedBox(width: 12),

              Expanded(
                child: TexteTraduit(
                  'Session administrateur vérifiée',
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 30),

        carteAdmin(
          icone: Icons.lock_outline,
          titre: 'Sécurité du compte',
          description: 'Définir un mot de passe',
          action: () async {
            final utilisateur = FirebaseAuth.instance.currentUser;

            if (!adminAutorise || deconnexionEnCours || utilisateur == null) {
              return;
            }

            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MotDePasseAdmin(uidAttendu: utilisateur.uid),
              ),
            );

            if (mounted) {
              await verifierSession();
            }
          },
        ),

        // Dossiers en attente
        carteAdmin(
          icone: Icons.assignment_outlined,
          titre: 'Dossiers en attente',
          description: 'Vérifier les demandes des conducteurs',
          action: () async {
            if (!adminAutorise || deconnexionEnCours) {
              return;
            }

            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DossiersAdminPage()),
            );

            if (mounted) {
              await verifierSession();
            }
          },
        ),

        // Conducteurs acceptes
        carteAdmin(
          icone: Icons.check_circle_outline,
          titre: 'Conducteurs acceptés',
          description: 'Consulter les dossiers validés',
          action: () async {
            if (!adminAutorise || deconnexionEnCours) return;

            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const HistoriqueAdminPage(acceptes: true),
              ),
            );

            if (mounted) {
              await verifierSession();
            }
          },
        ),

        // Dossiers refuses
        carteAdmin(
          icone: Icons.cancel_outlined,
          titre: 'Dossiers refusés',
          description: 'Consulter les demandes refusées',
          action: () async {
            if (!adminAutorise || deconnexionEnCours) return;

            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const HistoriqueAdminPage(acceptes: false),
              ),
            );

            if (mounted) {
              await verifierSession();
            }
          },
        ),

        // Utilisateurs
        carteAdmin(
          icone: Icons.people_outline,
          titre: 'Utilisateurs',
          description: 'Gestion des comptes utilisateurs',
          action: () async {
            if (!adminAutorise || deconnexionEnCours) return;

            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const UtilisateursAdminPage()),
            );

            if (mounted) {
              await verifierSession();
            }
          },
        ),

        // Signalements
        carteAdmin(
          icone: Icons.support_agent,
          titre: 'Signalements',
          description: 'Aide et assistance',
          action: () async {
            if (!adminAutorise || deconnexionEnCours) return;

            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AssistancePage(admin: true),
              ),
            );

            if (mounted) {
              await verifierSession();
            }
          },
        ),

        const SizedBox(height: 20),

        const Center(
          child: TexteTraduit(
            'FiftyFifty • Espace sécurisé',
            style: TextStyle(color: texteGris, fontSize: 12),
          ),
        ),
      ],
    );
  }

  // =====================================
  // PAGE ACCES REFUSE
  // =====================================

  Widget accesRefuse() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.gpp_bad_outlined,
              color: Colors.redAccent,
              size: 80,
            ),

            const SizedBox(height: 20),

            const TexteTraduit(
              'Accès indisponible',
              style: TextStyle(
                color: texteBlanc,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            TexteTraduit(
              erreur,
              textAlign: TextAlign.center,
              style: const TextStyle(color: texteGris),
            ),

            const SizedBox(height: 25),

            ElevatedButton(
              onPressed: verifierSession,
              style: ElevatedButton.styleFrom(
                backgroundColor: jaunePrincipal,
                foregroundColor: fondNoir,
              ),
              child: const TexteTraduit('Réessayer'),
            ),

            TextButton(
              onPressed: seDeconnecter,
              child: const TexteTraduit(
                'Se déconnecter',
                style: TextStyle(color: jaunePrincipal),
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
        automaticallyImplyLeading: false,

        title: const TexteTraduit(
          'FiftyFifty',
          style: TextStyle(
            color: jaunePrincipal,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),

        actions: [
          IconButton(
            onPressed: deconnexionEnCours ? null : seDeconnecter,
            icon: const Icon(Icons.logout, color: jaunePrincipal),
          ),
        ],
      ),

      body: SafeArea(
        child: chargement || deconnexionEnCours
            ? const Center(
                child: CircularProgressIndicator(color: jaunePrincipal),
              )
            : adminAutorise
            ? tableauDeBord()
            : accesRefuse(),
      ),
    );
  }
}

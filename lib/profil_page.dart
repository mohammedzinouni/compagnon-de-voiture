import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';
import 'langue_service.dart';
import 'langue_page.dart';
import 'assistance_page.dart';
import 'notifications_page.dart';
import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'notification_service.dart';
import 'main.dart';
import 'navigation.dart';
import 'photo_profil.dart';
import 'vehicule_page.dart';
import 'verification_conducteur_page.dart';

const _adresseProfil = fiftyFiftyApiUrl;

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  bool deconnexionEnCours = false;
  bool chargementProfil = false;
  bool modificationEnCours = false;

  Map<String, dynamic>? profil;
  String? erreurProfil;

  int? nombreTrajets;
  int? notificationsNonLues;
  int _versionNotifications = 0;
  StreamSubscription<RemoteMessage>? _abonnementNotifications;

  StreamSubscription<User?>? abonnement;
  int versionSession = 0;

  // ==========================================
  // INITIALISATION
  // ==========================================

  @override
  void initState() {
    super.initState();

    _abonnementNotifications = FirebaseMessaging.onMessage.listen((message) {
      if (message.data['destinataireId'] ==
          FirebaseAuth.instance.currentUser?.uid) {
        chargerCompteurNotifications();
      }
    });

    abonnement = FirebaseAuth.instance.authStateChanges().listen((utilisateur) {
      if (!mounted) return;

      versionSession++;
      _versionNotifications++;

      setState(() {
        profil = null;
        nombreTrajets = null;
        notificationsNonLues = null;
        chargementProfil = false;
        modificationEnCours = false;
        erreurProfil = null;
      });

      if (utilisateur != null && !deconnexionEnCours) {
        chargerProfil();
      }
    });
  }

  @override
  void dispose() {
    abonnement?.cancel();
    _abonnementNotifications?.cancel();
    super.dispose();
  }

  // ==========================================
  // ROLE ET SESSION
  // ==========================================

  bool get profilValide =>
      profil != null &&
          profil?['uid'] == FirebaseAuth.instance.currentUser?.uid;

  bool get estConducteur => profilValide && profil?['role'] == 'conducteur';

  bool get optionsBloquees =>
      chargementProfil ||
          modificationEnCours ||
          deconnexionEnCours ||
          !profilValide;

  bool sessionValide(String uid, int version) {
    return mounted &&
        !deconnexionEnCours &&
        version == versionSession &&
        FirebaseAuth.instance.currentUser?.uid == uid;
  }

  Future<void> chargerCompteurNotifications() async {
    if (!mounted || deconnexionEnCours) return;

    final utilisateur = FirebaseAuth.instance.currentUser;
    if (utilisateur == null) return;

    final version = versionSession;
    final requete = ++_versionNotifications;

    bool valide() =>
        sessionValide(utilisateur.uid, version) &&
            requete == _versionNotifications;

    try {
      final token = await utilisateur.getIdToken();

      if (!valide()) return;

      if (token == null || token.isEmpty) {
        throw Exception('Session invalide');
      }

      final response = await http.get(
        Uri.parse('$_adresseProfil/notifications'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));

      if (!valide()) return;

      debugPrint('BADGE HTTP : ${response.statusCode}');

      if (response.statusCode != 200) {
        throw Exception('Erreur HTTP ${response.statusCode}');
      }

      final resultat = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      final nombre =
      resultat is Map ? resultat['nonLues'] : null;

      debugPrint('BADGE NON LUES : $nombre');

      if (nombre is! int || nombre < 0) {
        throw Exception('Compteur invalide');
      }

      setState(() {
        notificationsNonLues = nombre;
      });
    } catch (e) {
      debugPrint('ERREUR BADGE : $e');

      if (valide()) {
        setState(() {
          notificationsNonLues = null;
        });
      }
    }
  }

  Future<void> ouvrirNotifications() async {
    if (optionsBloquees) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsPage()),
    );
    if (mounted) await chargerCompteurNotifications();
  }

  // ==========================================
  // COMPTER LES TRAJETS TERMINES
  // ==========================================

  Future<int?> compterTrajets(
      String route,
      String liste,
      String statut,
      String token,
      String uid,
      ) async {
    try {
      final response = await http
          .get(
        Uri.parse('$_adresseProfil$route'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200 ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        return null;
      }

      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is! Map ||
          resultat['uid'] != uid ||
          resultat[liste] is! List) {
        return null;
      }

      return (resultat[liste] as List)
          .where((element) => element is Map && element['statut'] == statut)
          .length;
    } catch (_) {
      return null;
    }
  }

  // ==========================================
  // CHARGER LE PROFIL
  // GET /profil
  // ==========================================

  Future<void> chargerProfil() async {
    if (!mounted ||
        chargementProfil ||
        modificationEnCours ||
        deconnexionEnCours) {
      return;
    }

    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final version = versionSession;
    unawaited(chargerCompteurNotifications());

    setState(() {
      chargementProfil = true;
      erreurProfil = null;
      nombreTrajets = null;
    });

    try {
      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Token introuvable');
      }

      final response = await http
          .get(
        Uri.parse('$_adresseProfil/profil'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      )
          .timeout(const Duration(seconds: 30));

      if (!sessionValide(utilisateur.uid, version)) {
        return;
      }

      if (response.statusCode != 200) {
        throw Exception('Erreur serveur : ${response.statusCode}');
      }

      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is! Map<String, dynamic> ||
          resultat['uid'] != utilisateur.uid) {
        throw Exception('Réponse serveur invalide');
      }

      final role = resultat['role'];

      // STATISTIQUES SELON LE ROLE ACTIF

      int? trajets;

      if (role == 'conducteur') {
        trajets = await compterTrajets(
          '/mes-trajets',
          'trajets',
          'termine',
          token,
          utilisateur.uid,
        );
      } else if (role == 'passager') {
        trajets = await compterTrajets(
          '/mes-reservations',
          'reservations',
          'terminee',
          token,
          utilisateur.uid,
        );
      }

      if (!sessionValide(utilisateur.uid, version)) {
        return;
      }

      setState(() {
        profil = resultat;
        nombreTrajets = trajets;
      });
    } catch (e) {
      if (!sessionValide(utilisateur.uid, version)) {
        return;
      }

      setState(() {
        profil = null;
        nombreTrajets = null;

        erreurProfil = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (sessionValide(utilisateur.uid, version)) {
        setState(() {
          chargementProfil = false;
        });
      }
    }
  }

  // ==========================================
  // AFFICHER UN MESSAGE
  // ==========================================

  void message(String texte, {bool erreur = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(texte),
        backgroundColor: erreur ? Colors.redAccent : Colors.green,
      ),
    );
  }

  // ==========================================
  // MODIFICATION VIA LE BACK-END
  // ==========================================

  Future<bool> modifierProfil(
      String route,
      Map<String, dynamic> donnees,
      ) async {
    if (optionsBloquees) return false;

    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return false;

    final version = versionSession;

    setState(() {
      modificationEnCours = true;
    });

    bool succes = false;

    try {
      final token = await utilisateur.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Token introuvable');
      }

      final response = await http
          .patch(
        Uri.parse('$_adresseProfil$route'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(donnees),
      )
          .timeout(const Duration(seconds: 30));

      if (!sessionValide(utilisateur.uid, version)) {
        return false;
      }

      if (response.statusCode != 200) {
        final resultat = jsonDecode(utf8.decode(response.bodyBytes));

        throw Exception(
          resultat is Map
              ? resultat['erreur'] ?? 'Erreur serveur'
              : 'Erreur serveur',
        );
      }

      succes = true;
    } catch (e) {
      if (sessionValide(utilisateur.uid, version)) {
        message(e.toString().replaceFirst('Exception: ', ''), erreur: true);
      }
    } finally {
      if (sessionValide(utilisateur.uid, version)) {
        setState(() {
          modificationEnCours = false;
        });

        await chargerProfil();
      }
    }

    return succes && sessionValide(utilisateur.uid, version);
  }

  // ==========================================
  // CHANGER DE ROLE
  // ==========================================

  Future<void> changerRole() async {
    if (optionsBloquees) return;

    final uid = profil!['uid'];
    final roleActuel = profil!['role'];

    if (roleActuel != 'passager' && roleActuel != 'conducteur') {
      return;
    }

    final nouveauRole = estConducteur ? 'passager' : 'conducteur';

    if (nouveauRole == 'conducteur') {
      final dossierValide = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const VerificationConducteurPage(proposerActivation: true),
        ),
      );

      if (!mounted ||
          dossierValide != true ||
          optionsBloquees ||
          profil?['uid'] != uid ||
          profil?['role'] != roleActuel) {
        return;
      }
    }

    final confirmation = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,

        title: const TexteTraduit('Changer de mode'),

        content: TexteTraduit('Voulez-vous passer en mode $nouveauRole ?'),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const TexteTraduit('Annuler'),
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
        optionsBloquees ||
        profil?['uid'] != uid ||
        profil?['role'] != roleActuel) {
      return;
    }

    final succes = await modifierProfil('/profil/role', {'role': nouveauRole});

    if (succes && mounted) {
      message('Vous êtes maintenant en mode $nouveauRole');
    }
  }

  // ==========================================
  // MES INFORMATIONS
  // ==========================================

  Future<void> afficherInformations() async {
    if (optionsBloquees) return;

    final donnees = profil!;

    final modifier = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,

        title: const TexteTraduit('Mes informations'),

        content: Column(
          mainAxisSize: MainAxisSize.min,

          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            TexteTraduit('Nom : ${donnees['nom'] ?? ''}'),

            const SizedBox(height: 12),

            TexteTraduit('Email : ${donnees['email'] ?? ''}'),

            const SizedBox(height: 12),

            TexteTraduit('Téléphone : ${donnees['telephone'] ?? ''}'),

            const SizedBox(height: 12),

            TexteTraduit('Rôle : ${donnees['role'] ?? ''}'),
          ],
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const TexteTraduit('Fermer'),
          ),

          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const TexteTraduit(
              'Modifier',
              style: TextStyle(color: jaunePrincipal),
            ),
          ),
        ],
      ),
    );

    if (mounted && modifier == true && profil?['uid'] == donnees['uid']) {
      await modifierInformations();
    }
  }

  // ==========================================
  // MODIFIER MES INFORMATIONS
  // ==========================================

  Future<void> modifierInformations() async {
    if (optionsBloquees) return;

    final uid = profil!['uid'];

    String nom = profil?['nom']?.toString() ?? '';

    String telephone = profil?['telephone']?.toString() ?? '';

    final formulaire = GlobalKey<FormState>();

    final donnees = await showDialog<Map<String, dynamic>>(
      context: context,

      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,

        title: const TexteTraduit('Modifier mes informations'),

        content: SingleChildScrollView(
          child: Form(
            key: formulaire,

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                TextFormField(
                  initialValue: nom,

                  decoration: const InputDecoration(
                    label: TexteTraduit('Nom complet'),
                  ),

                  onChanged: (valeur) {
                    nom = valeur;
                  },

                  validator: (valeur) {
                    if (valeur == null ||
                        valeur.trim().isEmpty ||
                        valeur.trim().length > 100) {
                      return traduireValidation('Nom invalide');
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 15),

                TextFormField(
                  initialValue: telephone,

                  keyboardType: TextInputType.phone,

                  decoration: const InputDecoration(
                    label: TexteTraduit('Téléphone (+212)'),
                  ),

                  onChanged: (valeur) {
                    telephone = valeur;
                  },

                  validator: (valeur) {
                    if (valeur == null ||
                        !RegExp(r'^\+212[67]\d{8}$').hasMatch(valeur.trim())) {
                      return traduireValidation('Téléphone invalide');
                    }

                    return null;
                  },
                ),
              ],
            ),
          ),
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const TexteTraduit('Annuler'),
          ),

          TextButton(
            onPressed: () {
              if (formulaire.currentState?.validate() == true) {
                Navigator.pop(dialogContext, {
                  'nom': nom.trim(),
                  'telephone': telephone.trim(),
                });
              }
            },

            child: const TexteTraduit(
              'Enregistrer',
              style: TextStyle(color: jaunePrincipal),
            ),
          ),
        ],
      ),
    );

    if (!mounted ||
        donnees == null ||
        optionsBloquees ||
        profil?['uid'] != uid) {
      return;
    }

    final succes = await modifierProfil('/profil', donnees);

    if (succes && mounted) {
      message('Profil modifié avec succès');
    }
  }

  // ==========================================
  // MON VEHICULE
  // ==========================================

  Future<void> ouvrirVehicule() async {
    if (optionsBloquees || !estConducteur) return;

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const VehiculePage()),
    );

    if (mounted) {
      await chargerProfil();
    }
  }

  // ==========================================
  // VERIFICATION CONDUCTEUR
  // ==========================================

  Future<void> ouvrirVerification() async {
    if (optionsBloquees || !estConducteur) return;

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const VerificationConducteurPage()),
    );

    if (mounted) {
      await chargerProfil();
    }
  }

  // ==========================================
  // DECONNEXION
  // ==========================================

  Future<void> seDeconnecter() async {
    if (deconnexionEnCours || modificationEnCours) {
      return;
    }

    setState(() {
      deconnexionEnCours = true;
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

      message('Erreur de déconnexion', erreur: true);

      await chargerProfil();
    }
  }

  // ==========================================
  // CARTE SOMBRE
  // ==========================================

  Widget carteProfil(Widget enfant) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Material(
        color: carteNoire,
        borderRadius: BorderRadius.circular(20),
        child: Padding(padding: const EdgeInsets.all(16), child: enfant),
      ),
    );
  }

  // ==========================================
  // OPTION DU PROFIL
  // ==========================================

  Widget option(IconData icone, String titre, VoidCallback? action, {int? badge}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,

      leading: Icon(icone, color: jaunePrincipal),

      title: TexteTraduit(
        titre,
        style: const TextStyle(color: texteBlanc, fontSize: 14),
      ),

      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge != null && badge > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: jaunePrincipal,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                badge > 99 ? '99+' : '$badge',
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          const Icon(Icons.chevron_right, color: texteGris),
        ],
      ),

      onTap: action,
    );
  }

  // ==========================================
  // STATISTIQUES
  // ==========================================

  Widget blocStatistique(String valeur, String titre) {
    return Column(
      children: [
        Text(
          valeur,

          style: const TextStyle(
            color: jaunePrincipal,
            fontSize: 24,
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
    );
  }

  String afficherNote() {
    final note = profil?['note'];

    if (!profilValide ||
        note is! num ||
        !note.isFinite ||
        note <= 0 ||
        note > 5) {
      return '—';
    }

    return '${note.toStringAsFixed(1)} ★';
  }

  // ==========================================
  // INTERFACE GRAPHIQUE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final utilisateur = FirebaseAuth.instance.currentUser;

    final nomFirestore = profilValide
        ? (profil?['nom']?.toString().trim())
        : null;
    final nomFirebase = utilisateur?.displayName?.trim();

    final nomUtilisateur = nomFirestore != null && nomFirestore.isNotEmpty
        ? nomFirestore
        : nomFirebase != null && nomFirebase.isNotEmpty
        ? nomFirebase
        : 'Utilisateur';

    final emailUtilisateur = utilisateur?.email ?? '';

    final initiale = nomUtilisateur[0].toUpperCase();

    final conducteur = estConducteur;

    final role = profilValide ? (profil?['role']) : null;

    final roleAffiche = role == 'conducteur'
        ? 'Conducteur'
        : role == 'passager'
        ? 'Passager'
        : 'Rôle non disponible';

    return Scaffold(
      backgroundColor: fondNoir,

      bottomNavigationBar: const BarreNavigation(selection: 4),

      body: SafeArea(
        child: RefreshIndicator(
          color: jaunePrincipal,

          onRefresh: chargerProfil,

          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),

            padding: const EdgeInsets.all(24),

            children: [
              const SizedBox(height: 20),

              // ==================================
              // PHOTO DE PROFIL
              // ==================================
              if (utilisateur != null)
                Center(
                  child: PhotoProfil(
                    key: ValueKey(utilisateur.uid),
                    initiale: initiale,
                  ),
                ),

              const SizedBox(height: 15),

              // NOM UTILISATEUR
              Center(
                child: Text(
                  nomUtilisateur,

                  style: const TextStyle(
                    color: texteBlanc,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(height: 5),

              // EMAIL
              Center(
                child: Text(
                  emailUtilisateur,

                  style: const TextStyle(color: texteGris),
                ),
              ),

              const SizedBox(height: 10),

              // ROLE
              Center(
                child: Chip(
                  backgroundColor: carteNoire,

                  label: TexteTraduit(
                    roleAffiche,

                    style: const TextStyle(color: jaunePrincipal),
                  ),
                ),
              ),

              const SizedBox(height: 22),

              // ==================================
              // CHARGEMENT
              // ==================================
              if (chargementProfil || modificationEnCours)
                const Padding(
                  padding: EdgeInsets.only(bottom: 20),

                  child: Center(
                    child: CircularProgressIndicator(color: jaunePrincipal),
                  ),
                ),

              // ==================================
              // ERREUR
              // ==================================
              if (erreurProfil != null)
                carteProfil(
                  Column(
                    children: [
                      TexteTraduit(
                        erreurProfil!,

                        style: const TextStyle(color: Colors.redAccent),
                      ),

                      TextButton(
                        onPressed: chargerProfil,

                        child: const TexteTraduit(
                          'Réessayer',

                          style: TextStyle(color: jaunePrincipal),
                        ),
                      ),
                    ],
                  ),
                ),

              // ==================================
              // STATISTIQUES CORRIGEES
              // ==================================
              if (profilValide)
                carteProfil(
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,

                    children: [
                      // TRAJETS SELON LE MODE ACTIF

                      Expanded(
                        child: blocStatistique(
                          nombreTrajets?.toString() ?? '—',

                          'Trajets effectués',
                        ),
                      ),

                      // NOTE UNIQUEMENT CONDUCTEUR
                      if (conducteur)
                        Expanded(
                          child: blocStatistique(
                            afficherNote(),
                            'Note moyenne',
                          ),
                        ),

                      // ECONOMISES SUPPRIME
                    ],
                  ),
                ),

              // ==================================
              // OPTIONS DU PROFIL
              // ==================================
              carteProfil(
                Column(
                  children: [
                    option(
                      Icons.person_outline,

                      'Mes informations',

                      optionsBloquees ? null : afficherInformations,
                    ),

                    const Divider(),

                    // ==============================
                    // OPTIONS CONDUCTEUR UNIQUEMENT
                    // ==============================
                    if (conducteur) ...[
                      option(
                        Icons.directions_car_outlined,

                        'Mon véhicule',

                        optionsBloquees ? null : ouvrirVehicule,
                      ),

                      const Divider(),

                      option(
                        Icons.verified_user_outlined,

                        'Vérification conducteur',

                        optionsBloquees ? null : ouvrirVerification,
                      ),

                      const Divider(),
                    ],

                    // CHANGEMENT DE MODE
                    option(
                      Icons.swap_horiz,

                      conducteur
                          ? 'Passer en mode passager'
                          : 'Passer en mode conducteur',

                      optionsBloquees ? null : changerRole,
                    ),

                    const Divider(),

                    option(
                      Icons.notifications_outlined,
                      'Notifications',
                      optionsBloquees ? null : ouvrirNotifications,
                      badge: profilValide && !deconnexionEnCours
                          ? notificationsNonLues
                          : null,
                    ),
                    const Divider(),

                    option(
                      Icons.language,

                      '${LangueService.traduire(context, fr: 'Langue', ar: 'اللغة', en: 'Language')} · ${LangueService.nomLangue(LangueService.locale.value.languageCode)}',

                          () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const LanguePage()),
                        );

                        if (mounted) {
                          setState(() {});
                        }
                      },
                    ),

                    const Divider(),

                    option(Icons.help_outline, 'Aide et assistance', () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AssistancePage(),
                        ),
                      );
                    }),
                  ],
                ),
              ),

              // ==================================
              // DECONNEXION
              // ==================================
              OutlinedButton.icon(
                onPressed: deconnexionEnCours || modificationEnCours
                    ? null
                    : seDeconnecter,

                icon: const Icon(Icons.logout, color: Colors.redAccent),

                label: TexteTraduit(
                  deconnexionEnCours
                      ? 'Déconnexion en cours...'
                      : 'Se déconnecter',

                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

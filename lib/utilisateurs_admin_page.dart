import 'textes_traduits.dart';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'utilisateurs_admin_service.dart';

class UtilisateursAdminPage extends StatefulWidget {
  const UtilisateursAdminPage({super.key});

  @override
  State<UtilisateursAdminPage> createState() => _UtilisateursAdminPageState();
}

class _UtilisateursAdminPageState extends State<UtilisateursAdminPage> {
  static const fondNoir = Color(0xFF000000);
  static const carteNoire = Color(0xFF141419);
  static const jaunePrincipal = Color(0xFFD9B451);
  static const texteBlanc = Color(0xFFFFFFFF);
  static const texteGris = Color(0xFFAAA7B0);

  List<Map<String, dynamic>> utilisateurs = [];

  bool chargement = true;
  String erreur = '';
  String recherche = '';
  String filtre = 'Tous';

  int total = 0;
  int conducteurs = 0;
  int passagers = 0;
  int version = 0;

  String? uidSession;

  @override
  void initState() {
    super.initState();
    uidSession = FirebaseAuth.instance.currentUser?.uid;
    chargerUtilisateurs();
  }

  bool get sessionValide =>
      uidSession != null &&
      FirebaseAuth.instance.currentUser?.uid == uidSession;

  Future<void> chargerUtilisateurs() async {
    final versionActuelle = ++version;

    setState(() {
      chargement = true;
      erreur = '';
      utilisateurs = [];
    });

    try {
      if (!sessionValide) {
        throw Exception('Session invalide');
      }

      final resultat = await UtilisateursAdminService.recupererUtilisateurs();

      if (!mounted || versionActuelle != version) return;

      if (!sessionValide || resultat['uid'] != uidSession) {
        throw Exception('Session administrateur invalide');
      }

      final liste = resultat['utilisateurs'] as List;

      setState(() {
        utilisateurs = liste
            .map((u) => Map<String, dynamic>.from(u as Map))
            .toList();

        total = (resultat['total'] as num?)?.toInt() ?? 0;

        conducteurs = (resultat['conducteurs'] as num?)?.toInt() ?? 0;

        passagers = (resultat['passagers'] as num?)?.toInt() ?? 0;
      });
    } catch (e) {
      if (!mounted || versionActuelle != version) return;

      setState(() {
        utilisateurs = [];
        erreur = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted && versionActuelle == version) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // =====================================
  // RECHERCHE ET FILTRES
  // =====================================

  List<Map<String, dynamic>> get utilisateursFiltres {
    return utilisateurs.where((u) {
      final nom = (u['nom'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();
      final telephone = (u['telephone'] ?? '').toString();

      final texte = recherche.trim().toLowerCase();

      final correspondRecherche =
          nom.contains(texte) ||
          email.contains(texte) ||
          telephone.contains(texte);

      bool correspondFiltre = true;

      if (filtre == 'Conducteurs') {
        correspondFiltre = u['role'] == 'conducteur' && u['admin'] != true;
      }

      if (filtre == 'Passagers') {
        correspondFiltre = u['role'] == 'passager' && u['admin'] != true;
      }

      return correspondRecherche && correspondFiltre;
    }).toList();
  }

  String roleUtilisateur(Map<String, dynamic> u) {
    if (u['admin'] == true) return 'Administrateur';
    if (u['role'] == 'conducteur') return 'Conducteur';
    if (u['role'] == 'passager') return 'Passager';
    return 'Non défini';
  }

  Color couleurRole(Map<String, dynamic> u) {
    if (u['admin'] == true) return jaunePrincipal;
    if (u['role'] == 'conducteur') return Colors.greenAccent;
    if (u['role'] == 'passager') return Colors.lightBlueAccent;
    return texteGris;
  }

  // =====================================
  // DETAILS UTILISATEUR
  // =====================================

  Future<void> consulterDetails(String uid) async {
    try {
      if (!sessionValide) {
        throw Exception('Session invalide');
      }

      final u = await UtilisateursAdminService.consulterUtilisateur(uid);

      if (!mounted || !sessionValide) return;

      await showModalBottomSheet(
        context: context,
        backgroundColor: carteNoire,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        builder: (context) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(25),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircleAvatar(
                    radius: 35,
                    backgroundColor: fondNoir,
                    child: Icon(Icons.person, color: jaunePrincipal, size: 38),
                  ),

                  const SizedBox(height: 15),

                  Text(
                    (u['nom'] ?? '').toString(),
                    style: const TextStyle(
                      color: texteBlanc,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 25),

                  ligneDetail(Icons.email_outlined, 'Email', u['email']),

                  ligneDetail(
                    Icons.phone_outlined,
                    'Téléphone',
                    u['telephone'],
                  ),

                  ligneDetail(Icons.badge_outlined, 'Rôle', roleUtilisateur(u)),

                  ligneDetail(
                    Icons.assignment_outlined,
                    'Dossier conducteur',
                    u['statutDossier'],
                  ),

                  ligneDetail(
                    Icons.calendar_today_outlined,
                    'Date de création',
                    u['dateCreation'],
                  ),

                  ligneDetail(Icons.fingerprint, 'UID', u['uid']),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: jaunePrincipal,
                        foregroundColor: fondNoir,
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const TexteTraduit('Fermer'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TexteTraduit(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Widget ligneDetail(IconData icone, String titre, dynamic valeur) {
    final texte = valeur?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Icon(icone, color: jaunePrincipal),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TexteTraduit(
                  titre,
                  style: const TextStyle(color: texteGris, fontSize: 12),
                ),
                const SizedBox(height: 5),
                SelectableText(
                  texte.isEmpty ? 'Non renseigné' : texte,
                  style: const TextStyle(color: texteBlanc),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // STATISTIQUES
  // =====================================

  Widget statistique(String titre, int valeur, Color couleur) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 18),
        decoration: BoxDecoration(
          color: carteNoire,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            TexteTraduit(
              '$valeur',
              style: TextStyle(
                color: couleur,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            TexteTraduit(
              titre,
              style: const TextStyle(color: texteGris, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // FILTRES
  // =====================================

  Widget boutonFiltre(String titre) {
    final selectionne = filtre == titre;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: TexteTraduit(titre),
        selected: selectionne,
        showCheckmark: false,
        selectedColor: jaunePrincipal,
        backgroundColor: carteNoire,
        side: BorderSide.none,
        labelStyle: TextStyle(color: selectionne ? fondNoir : texteBlanc),
        onSelected: (_) {
          setState(() {
            filtre = titre;
          });
        },
      ),
    );
  }

  // =====================================
  // CARTE UTILISATEUR
  // =====================================

  bool modificationEnCours = false;

  Future<void> modifierStatutUtilisateur(Map<String, dynamic> u) async {
    if (modificationEnCours || !sessionValide || u['admin'] == true) {
      return;
    }

    final suspendu = u['suspendu'] == true;
    final nouveauStatut = !suspendu;

    final confirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: carteNoire,
        title: TexteTraduit(
          suspendu ? 'Reactiver le compte' : 'Suspendre le compte',
          style: const TextStyle(color: texteBlanc),
        ),
        content: TexteTraduit(
          suspendu
              ? 'Autoriser de nouveau cet utilisateur ?'
              : 'Bloquer les nouvelles requetes de cet utilisateur ?',
          style: const TextStyle(color: texteGris),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const TexteTraduit(
              'Annuler',
              style: TextStyle(color: texteGris),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: TexteTraduit(
              suspendu ? 'Reactiver' : 'Suspendre',
              style: TextStyle(
                color: suspendu ? Colors.greenAccent : Colors.redAccent,
              ),
            ),
          ),
        ],
      ),
    );

    if (!mounted ||
        confirmation != true ||
        !sessionValide ||
        modificationEnCours) {
      return;
    }

    setState(() {
      modificationEnCours = true;
    });

    try {
      await UtilisateursAdminService.modifierStatut(
        u['uid'].toString(),
        nouveauStatut,
      );

      if (!mounted || !sessionValide) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TexteTraduit(
            nouveauStatut
                ? 'Compte suspendu avec succes'
                : 'Compte reactive avec succes',
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );

      await chargerUtilisateurs();
    } catch (e) {
      if (!mounted || !sessionValide) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TexteTraduit(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          modificationEnCours = false;
        });
      }
    }
  }

  Widget carteUtilisateur(Map<String, dynamic> u) {
    final nom = (u['nom'] ?? '').toString();
    final email = (u['email'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: fondNoir,
                child: Icon(
                  u['admin'] == true
                      ? Icons.admin_panel_settings
                      : Icons.person_outline,
                  color: jaunePrincipal,
                  size: 28,
                ),
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TexteTraduit(
                      nom.isEmpty ? 'Utilisateur' : nom,
                      activer: nom.isEmpty,
                      style: const TextStyle(
                        color: texteBlanc,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      email,
                      style: const TextStyle(color: texteGris, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),

                    const SizedBox(height: 7),

                    TexteTraduit(
                      roleUtilisateur(u),
                      style: TextStyle(color: couleurRole(u), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          const Divider(color: Colors.white12),

          if (u['admin'] != true) ...[
            const SizedBox(height: 8),

            Row(
              children: [
                Icon(
                  u['suspendu'] == true
                      ? Icons.block
                      : Icons.check_circle_outline,
                  color: u['suspendu'] == true
                      ? Colors.redAccent
                      : Colors.greenAccent,
                  size: 19,
                ),

                const SizedBox(width: 7),

                TexteTraduit(
                  u['suspendu'] == true ? 'Suspendu' : 'Actif',
                  style: TextStyle(
                    color: u['suspendu'] == true
                        ? Colors.redAccent
                        : Colors.greenAccent,
                  ),
                ),

                const Spacer(),

                OutlinedButton.icon(
                  onPressed: modificationEnCours
                      ? null
                      : () => modifierStatutUtilisateur(u),

                  icon: Icon(
                    u['suspendu'] == true ? Icons.lock_open : Icons.block,
                    size: 18,
                  ),

                  label: TexteTraduit(
                    u['suspendu'] == true ? 'Reactiver' : 'Suspendre',
                  ),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: u['suspendu'] == true
                        ? Colors.greenAccent
                        : Colors.redAccent,
                    side: BorderSide(
                      color: u['suspendu'] == true
                          ? Colors.greenAccent
                          : Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
          ],

          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => consulterDetails(u['uid'].toString()),
              icon: const Icon(
                Icons.visibility_outlined,
                color: jaunePrincipal,
                size: 19,
              ),
              label: const TexteTraduit(
                'Voir détails',
                style: TextStyle(color: jaunePrincipal),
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
    return Scaffold(
      backgroundColor: fondNoir,

      appBar: AppBar(
        backgroundColor: fondNoir,
        foregroundColor: jaunePrincipal,
        title: const TexteTraduit(
          'Utilisateurs',
          style: TextStyle(color: jaunePrincipal, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: chargement ? null : chargerUtilisateurs,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (!sessionValide) {
            return const Center(
              child: TexteTraduit(
                'Session invalide',
                style: TextStyle(color: texteBlanc),
              ),
            );
          }

          if (chargement) {
            return const Center(
              child: CircularProgressIndicator(color: jaunePrincipal),
            );
          }

          if (erreur.isNotEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.redAccent,
                      size: 55,
                    ),
                    const SizedBox(height: 15),
                    TexteTraduit(
                      erreur,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: texteBlanc),
                    ),
                    const SizedBox(height: 15),
                    TextButton(
                      onPressed: chargerUtilisateurs,
                      child: const TexteTraduit(
                        'Réessayer',
                        style: TextStyle(color: jaunePrincipal),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final liste = utilisateursFiltres;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        statistique('Total', total, jaunePrincipal),

                        const SizedBox(width: 8),

                        statistique(
                          'Conducteurs',
                          conducteurs,
                          Colors.greenAccent,
                        ),

                        const SizedBox(width: 8),

                        statistique(
                          'Passagers',
                          passagers,
                          Colors.lightBlueAccent,
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    TextField(
                      style: const TextStyle(color: texteBlanc),
                      onChanged: (valeur) {
                        setState(() {
                          recherche = valeur;
                        });
                      },
                      decoration: InputDecoration(
                        hint: TexteTraduit('Rechercher nom ou email...'),
                        hintStyle: const TextStyle(color: texteGris),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: jaunePrincipal,
                        ),
                        filled: true,
                        fillColor: carteNoire,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          boutonFiltre('Tous'),
                          boutonFiltre('Conducteurs'),
                          boutonFiltre('Passagers'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: liste.isEmpty
                    ? const Center(
                        child: TexteTraduit(
                          'Aucun utilisateur trouvé',
                          style: TextStyle(color: texteGris),
                        ),
                      )
                    : RefreshIndicator(
                        color: jaunePrincipal,
                        onRefresh: chargerUtilisateurs,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: liste.length,
                          itemBuilder: (context, index) {
                            return carteUtilisateur(liste[index]);
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

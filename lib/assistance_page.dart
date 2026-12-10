import 'textes_traduits.dart';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'assistance_service.dart';

class AssistancePage extends StatefulWidget {
  final bool admin;

  const AssistancePage({super.key, this.admin = false});

  @override
  State<AssistancePage> createState() => _AssistancePageState();
}

class _AssistancePageState extends State<AssistancePage> {
  static const fondNoir = Color(0xFF000000);
  static const carteNoire = Color(0xFF141419);
  static const jaunePrincipal = Color(0xFFD9B451);
  static const texteBlanc = Color(0xFFFFFFFF);
  static const texteGris = Color(0xFFAAA7B0);

  final sujetController = TextEditingController();
  final messageController = TextEditingController();

  String categorie = 'Compte';
  String filtre = 'Tous';

  String erreur = '';
  String? uidSession;

  bool chargement = true;
  bool actionEnCours = false;

  int version = 0;

  List<Map<String, dynamic>> demandes = [];

  final categories = const {
    'Compte': 'Compte',
    'Reservation': 'Réservation',
    'Trajet': 'Trajet',
    'Securite': 'Sécurité',
    'Autre': 'Autre',
  };

  bool get sessionValide =>
      uidSession != null &&
      FirebaseAuth.instance.currentUser?.uid == uidSession;

  @override
  void initState() {
    super.initState();

    uidSession = FirebaseAuth.instance.currentUser?.uid;

    chargerDemandes();
  }

  @override
  void dispose() {
    version++;
    sujetController.dispose();
    messageController.dispose();
    super.dispose();
  }

  // =====================================
  // AFFICHER UN MESSAGE
  // =====================================

  void afficherMessage(String message, {bool succes = true}) {
    if (!mounted || !sessionValide) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(message),
        backgroundColor: succes ? Colors.green.shade700 : Colors.red.shade700,
      ),
    );
  }

  // =====================================
  // CHARGER LES DEMANDES
  // =====================================

  Future<void> chargerDemandes() async {
    if (!mounted || !sessionValide) return;

    final versionActuelle = ++version;

    setState(() {
      chargement = true;
      erreur = '';
      demandes = [];
    });

    try {
      final resultat = await AssistanceService.recupererDemandes(
        admin: widget.admin,
      );

      if (!mounted || !sessionValide || versionActuelle != version) {
        return;
      }

      setState(() {
        demandes = resultat;
      });
    } catch (e) {
      if (!mounted || versionActuelle != version) {
        return;
      }

      setState(() {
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
  // ENVOYER UNE DEMANDE
  // =====================================

  Future<void> envoyerDemande() async {
    if (actionEnCours || widget.admin || !sessionValide) {
      return;
    }

    final sujet = sujetController.text.trim();
    final message = messageController.text.trim();

    if (sujet.isEmpty || message.isEmpty) {
      afficherMessage('Veuillez remplir tous les champs', succes: false);
      return;
    }

    if (sujet.length > 120 || message.length > 2000) {
      afficherMessage('Votre demande est trop longue', succes: false);
      return;
    }

    setState(() {
      actionEnCours = true;
    });

    try {
      await AssistanceService.envoyerDemande(
        categorie: categorie,
        sujet: sujet,
        message: message,
      );

      if (!mounted || !sessionValide) return;

      sujetController.clear();
      messageController.clear();

      afficherMessage('Demande envoyée avec succès');

      await chargerDemandes();
    } catch (e) {
      afficherMessage(
        e.toString().replaceFirst('Exception: ', ''),
        succes: false,
      );
    } finally {
      if (mounted) {
        setState(() {
          actionEnCours = false;
        });
      }
    }
  }

  // =====================================
  // REPONSE ADMINISTRATEUR
  // =====================================

  Future<void> repondreDemande(Map<String, dynamic> demande) async {
    if (!widget.admin || actionEnCours || !sessionValide) {
      return;
    }

    String texte = '';

    final confirmation = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: carteNoire,
          title: const TexteTraduit(
            'Répondre à la demande',
            style: TextStyle(color: texteBlanc),
          ),
          content: TextField(
            maxLines: 5,
            maxLength: 2000,
            style: const TextStyle(color: texteBlanc),
            onChanged: (valeur) {
              texte = valeur;
            },
            decoration: const InputDecoration(
              hint: TexteTraduit('Votre réponse...'),
              hintStyle: TextStyle(color: texteGris),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const TexteTraduit(
                'Annuler',
                style: TextStyle(color: texteGris),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const TexteTraduit(
                'Envoyer',
                style: TextStyle(color: jaunePrincipal),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmation != true || !sessionValide || actionEnCours) {
      return;
    }

    if (texte.trim().isEmpty || texte.length > 2000) {
      afficherMessage('Réponse invalide', succes: false);
      return;
    }

    setState(() {
      actionEnCours = true;
    });

    try {
      await AssistanceService.repondre(demande['id'].toString(), texte.trim());

      if (!mounted || !sessionValide) return;

      afficherMessage('Réponse envoyée');

      await chargerDemandes();
    } catch (e) {
      afficherMessage(
        e.toString().replaceFirst('Exception: ', ''),
        succes: false,
      );
    } finally {
      if (mounted) {
        setState(() {
          actionEnCours = false;
        });
      }
    }
  }

  // =====================================
  // CLOTURER UNE DEMANDE
  // =====================================

  Future<void> cloturerDemande(Map<String, dynamic> demande) async {
    if (!widget.admin || actionEnCours || !sessionValide) {
      return;
    }

    final confirmation = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: carteNoire,
        title: const TexteTraduit(
          'Clôturer la demande ?',
          style: TextStyle(color: texteBlanc),
        ),
        content: const TexteTraduit(
          'Cette demande sera marquée comme terminée.',
          style: TextStyle(color: texteGris),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const TexteTraduit('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const TexteTraduit(
              'Clôturer',
              style: TextStyle(color: jaunePrincipal),
            ),
          ),
        ],
      ),
    );

    if (!mounted || confirmation != true || !sessionValide || actionEnCours) {
      return;
    }

    setState(() {
      actionEnCours = true;
    });

    try {
      await AssistanceService.cloturer(demande['id'].toString());

      if (!mounted || !sessionValide) return;

      afficherMessage('Demande clôturée');

      await chargerDemandes();
    } catch (e) {
      afficherMessage(
        e.toString().replaceFirst('Exception: ', ''),
        succes: false,
      );
    } finally {
      if (mounted) {
        setState(() {
          actionEnCours = false;
        });
      }
    }
  }

  // =====================================
  // STATUT DES DEMANDES
  // =====================================

  String afficherStatut(String statut) {
    switch (statut) {
      case 'en_attente':
        return 'En attente';
      case 'repondu':
        return 'Répondu';
      case 'cloture':
        return 'Clôturé';
      default:
        return 'Inconnu';
    }
  }

  Color couleurStatut(String statut) {
    switch (statut) {
      case 'en_attente':
        return jaunePrincipal;
      case 'repondu':
        return Colors.greenAccent;
      case 'cloture':
        return texteGris;
      default:
        return Colors.redAccent;
    }
  }

  String afficherDate(dynamic valeur) {
    final date = DateTime.tryParse(valeur?.toString() ?? '')?.toLocal();

    if (date == null) return '';

    return '${date.day}/${date.month}/${date.year}';
  }

  // =====================================
  // DESIGN DES CHAMPS
  // =====================================

  InputDecoration decoration(String titre) {
    return InputDecoration(
      label: TexteTraduit(titre),
      labelStyle: const TextStyle(color: texteGris),
      filled: true,
      fillColor: fondNoir,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }

  // =====================================
  // FORMULAIRE UTILISATEUR
  // =====================================

  Widget formulaire() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.support_agent, color: jaunePrincipal, size: 45),

          const SizedBox(height: 12),

          const TexteTraduit(
            'Comment pouvons-nous vous aider ?',
            style: TextStyle(
              color: texteBlanc,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),

          const SizedBox(height: 8),

          const TexteTraduit(
            'Décrivez votre problème à notre équipe.',
            style: TextStyle(color: texteGris),
          ),

          const SizedBox(height: 20),

          DropdownButtonFormField<String>(
            initialValue: categorie,
            dropdownColor: carteNoire,
            style: const TextStyle(color: texteBlanc),
            decoration: decoration('Catégorie'),
            items: categories.entries.map((element) {
              return DropdownMenuItem(
                value: element.key,
                child: TexteTraduit(element.value),
              );
            }).toList(),
            onChanged: actionEnCours
                ? null
                : (valeur) {
                    if (valeur != null) {
                      setState(() {
                        categorie = valeur;
                      });
                    }
                  },
          ),

          const SizedBox(height: 15),

          TextField(
            controller: sujetController,
            maxLength: 120,
            enabled: !actionEnCours,
            style: const TextStyle(color: texteBlanc),
            decoration: decoration('Sujet'),
          ),

          const SizedBox(height: 8),

          TextField(
            controller: messageController,
            maxLines: 5,
            maxLength: 2000,
            enabled: !actionEnCours,
            style: const TextStyle(color: texteBlanc),
            decoration: decoration('Décrivez votre problème'),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: actionEnCours ? null : envoyerDemande,
              style: ElevatedButton.styleFrom(
                backgroundColor: jaunePrincipal,
                foregroundColor: fondNoir,
              ),
              icon: actionEnCours
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined),
              label: TexteTraduit(
                actionEnCours ? 'Envoi...' : 'Envoyer la demande',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // FILTRES
  // =====================================

  Widget filtres() {
    const options = {
      'Tous': 'Tous',
      'en_attente': 'En attente',
      'repondu': 'Répondus',
      'cloture': 'Clôturés',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.entries.map((option) {
          final selectionne = filtre == option.key;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: TexteTraduit(option.value),
              selected: selectionne,
              showCheckmark: false,
              selectedColor: jaunePrincipal,
              backgroundColor: carteNoire,
              side: BorderSide.none,
              labelStyle: TextStyle(color: selectionne ? fondNoir : texteBlanc),
              onSelected: (_) {
                setState(() {
                  filtre = option.key;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  // =====================================
  // CARTE DEMANDE
  // =====================================

  Widget carteDemande(Map<String, dynamic> demande) {
    final statut = demande['statut']?.toString() ?? '';

    final reponse = demande['reponse']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TexteTraduit(
                  afficherStatut(statut),
                  style: TextStyle(
                    color: couleurStatut(statut),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TexteTraduit(
                afficherDate(demande['dateCreation']),
                style: const TextStyle(color: texteGris, fontSize: 12),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            demande['sujet']?.toString() ?? '',
            style: const TextStyle(
              color: texteBlanc,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 6),

          TexteTraduit(
            categories[demande['categorie']] ?? 'Autre',
            style: const TextStyle(color: jaunePrincipal),
          ),

          if (widget.admin) ...[
            const SizedBox(height: 8),
            TexteTraduit(
              'UID : ${demande['utilisateurId']}',
              style: const TextStyle(color: texteGris, fontSize: 11),
            ),
          ],

          const Divider(color: Colors.white12),

          Text(
            demande['message']?.toString() ?? '',
            style: const TextStyle(color: texteBlanc, height: 1.5),
          ),

          if (reponse.isNotEmpty) ...[
            const SizedBox(height: 16),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: fondNoir,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TexteTraduit(
                    'Réponse de FiftyFifty',
                    style: TextStyle(
                      color: jaunePrincipal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    reponse,
                    style: const TextStyle(color: texteBlanc, height: 1.5),
                  ),
                ],
              ),
            ),
          ],

          if (widget.admin && statut == 'en_attente') ...[
            const SizedBox(height: 15),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: actionEnCours
                    ? null
                    : () => repondreDemande(demande),
                style: ElevatedButton.styleFrom(
                  backgroundColor: jaunePrincipal,
                  foregroundColor: fondNoir,
                ),
                child: const TexteTraduit('Répondre'),
              ),
            ),
          ],

          if (widget.admin && statut == 'repondu') ...[
            const SizedBox(height: 15),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: actionEnCours
                    ? null
                    : () => cloturerDemande(demande),
                style: OutlinedButton.styleFrom(
                  foregroundColor: jaunePrincipal,
                  side: const BorderSide(color: jaunePrincipal),
                ),
                child: const TexteTraduit('Clôturer'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =====================================
  // INTERFACE PRINCIPALE
  // =====================================

  @override
  Widget build(BuildContext context) {
    final liste = demandes.where((d) {
      return filtre == 'Tous' || d['statut'] == filtre;
    }).toList();

    return Scaffold(
      backgroundColor: fondNoir,

      appBar: AppBar(
        backgroundColor: fondNoir,
        foregroundColor: jaunePrincipal,

        title: TexteTraduit(
          widget.admin ? 'Signalements' : 'Assistance',
          style: const TextStyle(
            color: jaunePrincipal,
            fontWeight: FontWeight.bold,
          ),
        ),

        actions: [
          IconButton(
            onPressed: chargement || actionEnCours ? null : chargerDemandes,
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

          return RefreshIndicator(
            color: jaunePrincipal,
            onRefresh: chargerDemandes,

            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(18),

              children: [
                if (!widget.admin) ...[
                  formulaire(),
                  const SizedBox(height: 25),
                ],

                TexteTraduit(
                  widget.admin ? 'Demandes des utilisateurs' : 'Mes demandes',
                  style: const TextStyle(
                    color: texteBlanc,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 15),

                filtres(),

                const SizedBox(height: 15),

                if (chargement)
                  const Center(
                    child: CircularProgressIndicator(color: jaunePrincipal),
                  )
                else if (erreur.isNotEmpty)
                  Column(
                    children: [
                      TexteTraduit(
                        erreur,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                      TextButton(
                        onPressed: chargerDemandes,
                        child: const TexteTraduit(
                          'Réessayer',
                          style: TextStyle(color: jaunePrincipal),
                        ),
                      ),
                    ],
                  )
                else if (liste.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(25),
                    child: Center(
                      child: TexteTraduit(
                        'Aucune demande',
                        style: TextStyle(color: texteGris),
                      ),
                    ),
                  )
                else
                  ...liste.map(carteDemande),
              ],
            ),
          );
        },
      ),
    );
  }
}


import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() =>
      _NotificationsPageState();
}

class _NotificationsPageState
    extends State<NotificationsPage> {
  static const String adresseApi =
      'http://127.0.0.1:8081';

  static const Color fondNoir = Color(0xFF101010);
  static const Color carteNoire = Color(0xFF202020);
  static const Color jaune = Color(0xFFFACC15);

  List<Map<String, dynamic>> notifications = [];

  bool chargement = true;
  bool modification = false;
  String? erreur;

  int get nonLues => notifications
      .where((n) => n['lue'] != true)
      .length;

  @override
  void initState() {
    super.initState();
    chargerNotifications();
  }

  bool sessionValide(String uid) {
    return mounted &&
        FirebaseAuth.instance.currentUser?.uid == uid;
  }

  Future<Map<String, String>> obtenirHeaders(
      User utilisateur,
      ) async {
    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Session invalide');
    }

    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
  }

  // RECUPERATION DES NOTIFICATIONS

  Future<void> chargerNotifications() async {
    if (!mounted) return;

    setState(() {
      chargement = true;
      erreur = null;
    });

    final utilisateur =
        FirebaseAuth.instance.currentUser;

    if (utilisateur == null) {
      setState(() {
        notifications = [];
        chargement = false;
        erreur = 'Veuillez vous connecter.';
      });
      return;
    }

    final uid = utilisateur.uid;

    try {
      final headers =
      await obtenirHeaders(utilisateur);

      if (!sessionValide(uid)) return;

      final response = await http.get(
        Uri.parse('$adresseApi/notifications'),
        headers: headers,
      ).timeout(const Duration(seconds: 15));

      if (!sessionValide(uid)) return;

      if (response.statusCode != 200) {
        throw Exception(
          'Erreur HTTP ${response.statusCode}',
        );
      }

      final donnees = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      final liste = donnees['notifications'];

      if (liste is! List) {
        throw Exception('Reponse invalide');
      }

      final resultat = liste
          .whereType<Map<String, dynamic>>()
          .toList();

      setState(() {
        notifications = resultat;
        chargement = false;
      });
    } catch (e) {
      if (!sessionValide(uid)) return;

      setState(() {
        chargement = false;
        erreur =
        'Impossible de charger les notifications.';
      });
    }
  }

  // MODIFICATION DU STATUT

  Future<void> envoyerMarquage(
      User utilisateur,
      String id,
      ) async {
    final headers =
    await obtenirHeaders(utilisateur);

    if (!sessionValide(utilisateur.uid)) {
      throw Exception('Session modifiee');
    }

    final response = await http.patch(
      Uri.parse(
        '$adresseApi/notifications/'
            '${Uri.encodeComponent(id)}/lue',
      ),
      headers: headers,
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
        'Erreur HTTP ${response.statusCode}',
      );
    }
  }

  Future<void> marquerCommeLue(
      Map<String, dynamic> notification,
      ) async {
    if (modification ||
        chargement ||
        notification['lue'] == true) {
      return;
    }

    final utilisateur =
        FirebaseAuth.instance.currentUser;

    final id = notification['id'];

    if (utilisateur == null ||
        id is! String ||
        id.isEmpty) {
      return;
    }

    final uid = utilisateur.uid;

    setState(() => modification = true);

    try {
      await envoyerMarquage(utilisateur, id);

      if (!sessionValide(uid)) return;

      setState(() {
        notification['lue'] = true;
      });
    } catch (e) {
      if (!sessionValide(uid)) return;

      afficherMessage(
        'Impossible de modifier la notification.',
      );
    } finally {
      if (mounted) {
        setState(() => modification = false);
      }
    }
  }

  // TOUT MARQUER COMME LU

  Future<void> toutMarquerCommeLu() async {
    if (modification ||
        chargement ||
        nonLues == 0) {
      return;
    }

    final utilisateur =
        FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final uid = utilisateur.uid;

    setState(() => modification = true);

    bool echec = false;

    try {
      final liste = notifications
          .where((n) => n['lue'] != true)
          .toList();

      for (final notification in liste) {
        if (!sessionValide(uid)) return;

        final id = notification['id'];

        if (id is! String || id.isEmpty) {
          echec = true;
          continue;
        }

        try {
          await envoyerMarquage(utilisateur, id);

          if (!sessionValide(uid)) return;

          setState(() {
            notification['lue'] = true;
          });
        } catch (e) {
          echec = true;
        }
      }

      if (!sessionValide(uid)) return;

      afficherMessage(
        echec
            ? 'Certaines notifications restent non lues.'
            : 'Toutes les notifications sont lues.',
      );
    } finally {
      if (mounted) {
        setState(() => modification = false);
      }
    }
  }

  void afficherMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ICONES SELON LE TYPE

  IconData iconeNotification(String type) {
    switch (type) {
      case 'message':
        return Icons.chat_bubble_outline;

      case 'reservation':
      case 'reservation_confirmee':
        return Icons.event_available;

      case 'reservation_annulee':
        return Icons.event_busy;

      case 'trajet_termine':
        return Icons.directions_car;

      default:
        return Icons.notifications_outlined;
    }
  }

  // TITRES SELON LE TYPE

  String titreNotification(
      Map<String, dynamic> notification,
      ) {
    switch (notification['type']) {
      case 'message':
        return 'Nouveau message';

      case 'reservation':
        return 'Nouvelle reservation';

      case 'reservation_confirmee':
        return 'Reservation confirmee';

      case 'reservation_annulee':
        return 'Reservation annulee';

      case 'trajet_termine':
        return 'Trajet termine';

      default:
        return notification['titre']?.toString() ??
            'FiftyFifty';
    }
  }

  // FORMAT DE LA DATE

  String formaterDate(dynamic valeur) {
    final date = DateTime.tryParse(
      valeur?.toString() ?? '',
    )?.toLocal();

    if (date == null) return '';

    final difference =
    DateTime.now().difference(date);

    if (difference.isNegative ||
        difference.inMinutes < 1) {
      return 'A l instant';
    }

    if (difference.inHours < 1) {
      return 'Il y a ${difference.inMinutes} min';
    }

    if (difference.inDays < 1) {
      return 'Il y a ${difference.inHours} h';
    }

    if (difference.inDays < 7) {
      return 'Il y a ${difference.inDays} j';
    }

    final jour =
    date.day.toString().padLeft(2, '0');

    final mois =
    date.month.toString().padLeft(2, '0');

    return '$jour/$mois/${date.year}';
  }

  // CARTE NOTIFICATION

  Widget carteNotification(
      Map<String, dynamic> notification,
      ) {
    final lue = notification['lue'] == true;

    final type =
        notification['type']?.toString() ?? '';

    return Card(
      color: carteNoire,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: lue
              ? Colors.transparent
              : jaune.withAlpha(80),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: modification || lue
            ? null
            : () => marquerCommeLue(notification),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: jaune.withAlpha(30),
                  borderRadius:
                  BorderRadius.circular(12),
                ),
                child: Icon(
                  iconeNotification(type),
                  color: jaune,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      titreNotification(notification),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: lue
                            ? FontWeight.w500
                            : FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      notification['corps']
                          ?.toString() ??
                          '',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formaterDate(
                        notification['dateCreation'],
                      ),
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!lue)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(
                    left: 8,
                    top: 5,
                  ),
                  decoration: const BoxDecoration(
                    color: jaune,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // PAGE VIDE OU ERREUR

  Widget etatVide({
    required IconData icone,
    required String titre,
    required String description,
  }) {
    return ListView(
      physics:
      const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(30),
      children: [
        const SizedBox(height: 100),
        Icon(icone, size: 75, color: jaune),
        const SizedBox(height: 20),
        Text(
          titre,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          description,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: TextButton.icon(
            onPressed: modification
                ? null
                : chargerNotifications,
            icon: const Icon(Icons.refresh),
            label: const Text('Actualiser'),
            style: TextButton.styleFrom(
              foregroundColor: jaune,
            ),
          ),
        ),
      ],
    );
  }

  // INTERFACE PRINCIPALE

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fondNoir,
      appBar: AppBar(
        backgroundColor: fondNoir,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Notifications',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (nonLues > 0)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: jaune,
                borderRadius:
                BorderRadius.circular(20),
              ),
              child: Text(
                '$nonLues',
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          IconButton(
            onPressed: chargement || modification
                ? null
                : chargerNotifications,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
          ),
        ],
      ),
      body: chargement
          ? const Center(
        child: CircularProgressIndicator(
          color: jaune,
        ),
      )
          : RefreshIndicator(
        color: jaune,
        backgroundColor: carteNoire,
        onRefresh: () async {
          if (!modification) {
            await chargerNotifications();
          }
        },
        child: erreur != null
            ? etatVide(
          icone: Icons.error_outline,
          titre: 'Erreur de chargement',
          description: erreur!,
        )
            : notifications.isEmpty
            ? etatVide(
          icone:
          Icons.notifications_none,
          titre: 'Aucune notification',
          description:
          'Vos notifications '
              'apparaitront ici.',
        )
            : Column(
          children: [
            Padding(
              padding:
              const EdgeInsets
                  .symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$nonLues non lue(s)',
                      style:
                      const TextStyle(
                        color:
                        Colors.grey,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed:
                    modification ||
                        nonLues == 0
                        ? null
                        : toutMarquerCommeLu,
                    style: TextButton
                        .styleFrom(
                      foregroundColor:
                      jaune,
                    ),
                    child: const Text(
                      'Tout marquer comme lu',
                    ),
                  ),
                ],
              ),
            ),
            if (modification)
              const LinearProgressIndicator(
                color: jaune,
                backgroundColor:
                carteNoire,
              ),
            Expanded(
              child: ListView.builder(
                physics:
                const AlwaysScrollableScrollPhysics(),
                padding:
                const EdgeInsets.all(
                  16,
                ),
                itemCount:
                notifications.length,
                itemBuilder:
                    (context, index) {
                  return carteNotification(
                    notifications[index],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

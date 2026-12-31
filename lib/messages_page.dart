import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'main.dart';
import 'navigation.dart';

// =====================================
// ADRESSE DU BACKEND DART
// =====================================

const apiMessagerie = fiftyFiftyApiUrl;

// =====================================
// COMMUNICATION AVEC LE SERVEUR
// =====================================

Future<Map<String, dynamic>> requeteMessagerie(
  String methode,
  String chemin, {
  Map<String, dynamic>? donnees,
}) async {
  final utilisateur = FirebaseAuth.instance.currentUser;

  if (utilisateur == null) {
    throw Exception('Vous devez vous connecter');
  }

  final uid = utilisateur.uid;
  final token = await utilisateur.getIdToken();

  if (token == null || token.isEmpty) {
    throw Exception('Token introuvable');
  }

  if (FirebaseAuth.instance.currentUser?.uid != uid) {
    throw Exception('Session modifiée');
  }

  final url = Uri.parse('$apiMessagerie$chemin');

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
  } else if (methode == 'POST') {
    response = await http
        .post(url, headers: headers, body: jsonEncode(donnees))
        .timeout(const Duration(seconds: 90));
  } else {
    throw Exception('Méthode HTTP invalide');
  }

  if (FirebaseAuth.instance.currentUser?.uid != uid) {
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

  if (response.statusCode != 200 && response.statusCode != 201) {
    throw Exception(
      resultat['erreur'] ?? 'Erreur serveur : ${response.statusCode}',
    );
  }

  return resultat;
}

// =====================================
// MESSAGE ERREUR
// =====================================

String erreurMessagerie(Object e) {
  if (e is TimeoutException) {
    return 'Délai de connexion dépassé';
  }

  return e.toString().replaceFirst('Exception: ', '');
}

// =====================================
// FORMATER HEURE
// =====================================

String heureMessage(String valeur) {
  final date = DateTime.tryParse(valeur)?.toLocal();

  if (date == null) return '--:--';

  return '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';
}

// =====================================
// FORMATER DATE
// =====================================

String dateMessage(String valeur) {
  final date = DateTime.tryParse(valeur)?.toLocal();

  if (date == null) return '';

  final maintenant = DateTime.now();

  if (date.year == maintenant.year &&
      date.month == maintenant.month &&
      date.day == maintenant.day) {
    return "Aujourd'hui";
  }

  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';
}

// =====================================
// INITIAL DU NOM
// =====================================

String initialeMessage(String nom) {
  final valeur = nom.trim();

  if (valeur.isEmpty) return '?';

  return String.fromCharCode(valeur.runes.first).toUpperCase();
}

// =============================================
//
// PAGE MESSAGES : LISTE DES CONVERSATIONS
//
// =============================================

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  bool chargement = false;

  String? erreur;
  String? uidCharge;

  int generation = 0;

  List<Map<String, dynamic>> conversations = [];

  StreamSubscription<User?>? abonnementAuth;

  @override
  void initState() {
    super.initState();

    abonnementAuth = FirebaseAuth.instance.authStateChanges().listen((
      utilisateur,
    ) {
      if (!mounted) return;

      generation++;

      setState(() {
        conversations = [];
        uidCharge = null;
        chargement = false;
        erreur = null;
      });

      chargerConversations();
    });
  }

  @override
  void dispose() {
    abonnementAuth?.cancel();
    super.dispose();
  }

  // =====================================
  // RECUPERER MES CONVERSATIONS
  // =====================================

  Future<void> chargerConversations() async {
    if (chargement) return;

    final version = ++generation;

    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null) {
        throw Exception('Vous devez vous connecter');
      }

      final resultat = await requeteMessagerie('GET', '/conversations');

      if (!mounted || generation != version) return;

      if (resultat['uid'] != uid ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        throw Exception('Session invalide');
      }

      final liste = resultat['conversations'];

      if (liste is! List) {
        throw Exception('Conversations invalides');
      }

      final nouvellesConversations = <Map<String, dynamic>>[];

      for (final element in liste) {
        if (element is! Map<String, dynamic>) {
          continue;
        }

        if (element['id'] is! String ||
            element['nom'] is! String ||
            element['depart'] is! String ||
            element['destination'] is! String ||
            element['roleAutre'] is! String ||
            element['statut'] is! String ||
            element['peutEnvoyer'] is! bool) {
          continue;
        }

        nouvellesConversations.add(element);
      }

      setState(() {
        uidCharge = uid;
        conversations = nouvellesConversations;
      });
    } catch (e) {
      if (!mounted || generation != version) return;

      setState(() {
        erreur = erreurMessagerie(e);
      });
    } finally {
      if (mounted && generation == version) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // =====================================
  // OUVRIR UNE CONVERSATION
  // =====================================

  Future<void> ouvrirConversation(Map<String, dynamic> conversation) async {
    if (uidCharge == null ||
        FirebaseAuth.instance.currentUser?.uid != uidCharge) {
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConversationPage(conversation: conversation),
      ),
    );

    if (!mounted) return;

    await chargerConversations();
  }

  // =====================================
  // CARTE CONVERSATION
  // =====================================

  Widget carteConversation(Map<String, dynamic> conversation) {
    final nom = conversation['nom'] as String;

    final active = conversation['peutEnvoyer'] == true;

    final role = conversation['roleAutre'] == 'conducteur'
        ? 'Conducteur'
        : 'Passager';

    return InkWell(
      borderRadius: BorderRadius.circular(20),

      onTap: () => ouvrirConversation(conversation),

      child: Container(
        margin: const EdgeInsets.only(bottom: 13),
        padding: const EdgeInsets.all(16),

        decoration: BoxDecoration(
          color: carteNoire,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: texteGris.withAlpha(35)),
        ),

        child: Row(
          children: [
            CircleAvatar(
              radius: 27,
              backgroundColor: jaunePrincipal,

              child: Text(
                initialeMessage(nom),

                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    nom,

                    style: const TextStyle(
                      color: texteBlanc,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    '${conversation['depart']} → '
                    '${conversation['destination']}',

                    style: const TextStyle(color: jaunePrincipal, fontSize: 14),
                  ),

                  const SizedBox(height: 5),

                  TexteTraduit(
                    active
                        ? '$role · Conversation active'
                        : '$role · Conversation fermée',

                    style: const TextStyle(color: texteGris, fontSize: 12),
                  ),
                ],
              ),
            ),

            Icon(
              active ? Icons.chevron_right : Icons.lock_outline,

              color: texteGris,
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // INTERFACE MESSAGES
  // =====================================

  @override
  Widget build(BuildContext context) {
    final sessionValide =
        uidCharge != null &&
        FirebaseAuth.instance.currentUser?.uid == uidCharge;

    return Scaffold(
      backgroundColor: fondNoir,

      bottomNavigationBar: const BarreNavigation(selection: 3),

      body: SafeArea(
        child: RefreshIndicator(
          color: jaunePrincipal,
          onRefresh: chargerConversations,

          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),

            padding: const EdgeInsets.all(24),

            children: [
              const TexteTraduit(
                'Vos échanges',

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
                      'Messages',

                      style: TextStyle(
                        color: texteBlanc,
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  IconButton(
                    onPressed: chargement ? null : chargerConversations,

                    icon: const Icon(Icons.refresh, color: jaunePrincipal),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              const TexteTraduit(
                'Discutez avec vos conducteurs '
                'et vos passagers.',

                style: TextStyle(color: texteGris),
              ),

              const SizedBox(height: 25),

              // CHARGEMENT
              if (chargement)
                const Center(
                  child: CircularProgressIndicator(color: jaunePrincipal),
                )
              // ERREUR
              else if (erreur != null || !sessionValide)
                Column(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.redAccent,
                      size: 50,
                    ),

                    const SizedBox(height: 15),

                    TexteTraduit(
                      erreur ?? 'Session non disponible',
                      textAlign: TextAlign.center,

                      style: const TextStyle(color: Colors.redAccent),
                    ),

                    TextButton(
                      onPressed: chargerConversations,

                      child: const TexteTraduit(
                        'Réessayer',
                        style: TextStyle(color: jaunePrincipal),
                      ),
                    ),
                  ],
                )
              // AUCUNE CONVERSATION
              else if (conversations.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(25),

                  child: Column(
                    children: [
                      Icon(
                        Icons.chat_bubble_outline,
                        size: 70,
                        color: texteGris,
                      ),

                      SizedBox(height: 20),

                      TexteTraduit(
                        'Aucune conversation',

                        style: TextStyle(
                          color: texteBlanc,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      SizedBox(height: 10),

                      TexteTraduit(
                        'Vos conversations apparaîtront '
                        'après une réservation.',

                        textAlign: TextAlign.center,

                        style: TextStyle(color: texteGris),
                      ),
                    ],
                  ),
                )
              // LISTE DES CONVERSATIONS
              else
                ...conversations.map(carteConversation),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================
//
// PAGE CONVERSATION : CHAT
//
// =============================================

class ConversationPage extends StatefulWidget {
  final Map<String, dynamic> conversation;

  const ConversationPage({super.key, required this.conversation});

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  final messageController = TextEditingController();

  final scrollController = ScrollController();

  List<Map<String, dynamic>> messages = [];

  bool chargement = true;
  bool lectureEnCours = false;
  bool envoiEnCours = false;
  bool peutEnvoyer = false;
  bool sessionInvalide = false;

  String? erreur;
  String? uidInitial;

  Timer? actualisation;

  StreamSubscription<User?>? abonnementAuth;

  String get conversationId => widget.conversation['id'] as String;

  bool get sessionValide =>
      !sessionInvalide &&
      uidInitial != null &&
      FirebaseAuth.instance.currentUser?.uid == uidInitial;

  // =====================================
  // INITIALISATION
  // =====================================

  @override
  void initState() {
    super.initState();

    uidInitial = FirebaseAuth.instance.currentUser?.uid;

    abonnementAuth = FirebaseAuth.instance.authStateChanges().listen((
      utilisateur,
    ) {
      if (!mounted) return;

      if (utilisateur?.uid != uidInitial) {
        actualisation?.cancel();

        messageController.clear();

        setState(() {
          sessionInvalide = true;
          peutEnvoyer = false;
          messages = [];
          chargement = false;
          erreur = 'Session modifiée. Retournez aux messages.';
        });
      }
    });

    chargerMessages();

    // ACTUALISATION AUTOMATIQUE

    actualisation = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || !sessionValide) return;

      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      if (envoiEnCours || lectureEnCours) return;

      chargerMessages(silencieux: true);
    });
  }

  @override
  void dispose() {
    actualisation?.cancel();
    abonnementAuth?.cancel();

    messageController.dispose();
    scrollController.dispose();

    super.dispose();
  }

  // =====================================
  // RECUPERER LES MESSAGES
  // =====================================

  Future<void> chargerMessages({bool silencieux = false}) async {
    if (lectureEnCours || envoiEnCours) return;

    if (!sessionValide) {
      setState(() {
        chargement = false;
        peutEnvoyer = false;
        erreur = 'Session non autorisée';
      });

      return;
    }

    setState(() {
      lectureEnCours = true;

      if (!silencieux && messages.isEmpty) {
        chargement = true;
      }
    });

    try {
      final id = Uri.encodeComponent(conversationId);

      final resultat = await requeteMessagerie(
        'GET',
        '/conversations/$id/messages',
      );

      if (!mounted || !sessionValide) return;

      if (resultat['uid'] != uidInitial ||
          resultat['conversationId'] != conversationId ||
          resultat['peutEnvoyer'] is! bool ||
          resultat['messages'] is! List) {
        throw Exception('Réponse serveur invalide');
      }

      final nouveauxMessages = <Map<String, dynamic>>[];

      for (final element in resultat['messages'] as List) {
        if (element is! Map<String, dynamic>) {
          continue;
        }

        if (element['id'] is! String ||
            element['texte'] is! String ||
            element['expediteurId'] is! String ||
            element['dateEnvoi'] is! String ||
            DateTime.tryParse(element['dateEnvoi']) == null) {
          continue;
        }

        nouveauxMessages.add({
          ...element,
          'estMoi': element['expediteurId'] == uidInitial,
        });
      }

      setState(() {
        messages = nouveauxMessages;
        peutEnvoyer = resultat['peutEnvoyer'] as bool;
        erreur = null;
      });
    } catch (e) {
      if (!mounted || !sessionValide) return;

      setState(() {
        erreur = erreurMessagerie(e);
        peutEnvoyer = false;
      });
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
          lectureEnCours = false;
        });
      }
    }
  }

  // =====================================
  // AFFICHER MESSAGE SYSTEME
  // =====================================

  void afficherNotification(String texte) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: TexteTraduit(texte)));
  }

  // =====================================
  // ALLER AU DERNIER MESSAGE
  // =====================================

  void allerEnBas() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scrollController.hasClients) {
        return;
      }

      scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  // =====================================
  // ENVOYER UN MESSAGE
  // =====================================

  Future<void> envoyerMessage() async {
    if (envoiEnCours || lectureEnCours || !peutEnvoyer || !sessionValide) {
      return;
    }

    final texte = messageController.text.trim();

    if (texte.isEmpty) return;

    if (texte.length > 2000) {
      afficherNotification('Message trop long');
      return;
    }

    setState(() {
      envoiEnCours = true;
    });

    try {
      final id = Uri.encodeComponent(conversationId);

      // ENVOI AU SERVEUR DART

      final resultat = await requeteMessagerie(
        'POST',
        '/conversations/$id/messages',

        donnees: {'texte': texte},
      );

      if (!mounted || !sessionValide) return;

      final nouveauMessage = resultat['nouveauMessage'];

      if (resultat['uid'] != uidInitial ||
          resultat['conversationId'] != conversationId ||
          nouveauMessage is! Map<String, dynamic> ||
          nouveauMessage['id'] is! String ||
          nouveauMessage['texte'] != texte ||
          nouveauMessage['expediteurId'] != uidInitial ||
          nouveauMessage['dateEnvoi'] is! String ||
          DateTime.tryParse(nouveauMessage['dateEnvoi']) == null) {
        throw Exception('Envoi non confirmé');
      }

      setState(() {
        if (!messages.any((m) => m['id'] == nouveauMessage['id'])) {
          messages.add({...nouveauMessage, 'estMoi': true});
        }

        messageController.clear();
      });

      allerEnBas();
    } catch (e) {
      if (!mounted || !sessionValide) return;

      afficherNotification(
        '${erreurMessagerie(e)}. '
        'Vérifiez la conversation avant de renvoyer.',
      );
    } finally {
      if (mounted) {
        setState(() {
          envoiEnCours = false;
        });

        if (sessionValide) {
          await chargerMessages(silencieux: true);
        }
      }
    }
  }

  // =====================================
  // BULLE DE MESSAGE
  // =====================================

  Widget bulleMessage(Map<String, dynamic> message) {
    final estMoi = message['estMoi'] == true;

    return Align(
      alignment: estMoi ? Alignment.centerRight : Alignment.centerLeft,

      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),

        margin: const EdgeInsets.only(bottom: 12),

        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),

        decoration: BoxDecoration(
          color: estMoi ? jaunePrincipal : carteNoire,

          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),

            bottomLeft: Radius.circular(estMoi ? 18 : 4),

            bottomRight: Radius.circular(estMoi ? 4 : 18),
          ),
        ),

        child: Column(
          crossAxisAlignment: estMoi
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,

          children: [
            Text(
              message['texte'] as String,

              style: TextStyle(
                color: estMoi ? Colors.black : texteBlanc,

                fontSize: 16,
              ),
            ),

            const SizedBox(height: 6),

            TexteTraduit(
              heureMessage(message['dateEnvoi'] as String),

              style: TextStyle(
                color: estMoi ? Colors.black54 : texteGris,

                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // SEPARATEUR DATE
  // =====================================

  Widget separateurDate(String date) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),

      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),

          decoration: BoxDecoration(
            color: carteNoire,
            borderRadius: BorderRadius.circular(15),
          ),

          child: Text(
            date,

            style: const TextStyle(color: texteGris, fontSize: 12),
          ),
        ),
      ),
    );
  }

  // =====================================
  // ZONE DE SAISIE
  // =====================================

  Widget zoneSaisie() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: carteNoire,

        border: Border(top: BorderSide(color: texteGris.withAlpha(40))),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,

        children: [
          Expanded(
            child: TextField(
              controller: messageController,
              enabled: !envoiEnCours,
              maxLength: 2000,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,

              style: const TextStyle(color: texteBlanc),

              decoration: InputDecoration(
                hint: TexteTraduit('Votre message...'),
                counterText: '',

                hintStyle: const TextStyle(color: texteGris),

                filled: true,
                fillColor: fondNoir,

                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          const SizedBox(width: 10),

          SizedBox(
            width: 50,
            height: 50,

            child: ElevatedButton(
              onPressed: envoiEnCours || lectureEnCours ? null : envoyerMessage,

              style: ElevatedButton.styleFrom(
                backgroundColor: jaunePrincipal,
                foregroundColor: Colors.black,
                padding: EdgeInsets.zero,
                shape: const CircleBorder(),
              ),

              child: envoiEnCours
                  ? const SizedBox(
                      width: 22,
                      height: 22,

                      child: CircularProgressIndicator(
                        color: Colors.black,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // CONVERSATION FERMEE
  // =====================================

  Widget conversationFermee() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      color: carteNoire,

      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,

        children: [
          Icon(Icons.lock_outline, color: texteGris, size: 20),

          SizedBox(width: 10),

          Flexible(
            child: TexteTraduit(
              'Conversation fermée · Lecture seule',

              style: TextStyle(color: texteGris),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // INTERFACE CHAT
  // =====================================

  @override
  Widget build(BuildContext context) {
    final nom = widget.conversation['nom'] as String;

    return Scaffold(
      backgroundColor: fondNoir,

      appBar: AppBar(
        backgroundColor: carteNoire,
        foregroundColor: texteBlanc,

        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: jaunePrincipal,

              child: Text(
                initialeMessage(nom),

                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    nom,
                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(
                      color: texteBlanc,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  Text(
                    '${widget.conversation['depart']} → '
                    '${widget.conversation['destination']}',

                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(color: jaunePrincipal, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),

        actions: [
          IconButton(
            onPressed: lectureEnCours || envoiEnCours
                ? null
                : () => chargerMessages(),

            icon: const Icon(Icons.refresh, color: jaunePrincipal),
          ),
        ],
      ),

      body: SafeArea(
        child: Column(
          children: [
            // ERREUR DE CONNEXION

            if (erreur != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),

                color: Colors.redAccent.withAlpha(35),

                child: TexteTraduit(
                  erreur!,
                  textAlign: TextAlign.center,

                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),

            // ZONE DES MESSAGES
            Expanded(
              child: chargement
                  ? const Center(
                      child: CircularProgressIndicator(color: jaunePrincipal),
                    )
                  : !sessionValide
                  ? const Center(
                      child: TexteTraduit(
                        'Session non autorisée',

                        style: TextStyle(color: texteGris),
                      ),
                    )
                  : messages.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            color: texteGris,
                            size: 65,
                          ),

                          SizedBox(height: 15),

                          TexteTraduit(
                            'Aucun message',

                            style: TextStyle(
                              color: texteBlanc,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          SizedBox(height: 10),

                          TexteTraduit(
                            'Commencez la conversation.',
                            style: TextStyle(color: texteGris),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      reverse: true,

                      padding: const EdgeInsets.all(16),

                      itemCount: messages.length,

                      itemBuilder: (context, index) {
                        final position = messages.length - 1 - index;

                        final message = messages[position];

                        final date = dateMessage(
                          message['dateEnvoi'] as String,
                        );

                        final afficherDate =
                            position == 0 ||
                            dateMessage(
                                  messages[position - 1]['dateEnvoi'] as String,
                                ) !=
                                date;

                        return Column(
                          children: [
                            if (afficherDate) separateurDate(date),

                            bulleMessage(message),
                          ],
                        );
                      },
                    ),
            ),

            // ZONE DE SAISIE
            if (!chargement && sessionValide)
              if (erreur != null)
                TextButton(
                  onPressed: lectureEnCours ? null : () => chargerMessages(),

                  child: const TexteTraduit(
                    'Actualiser la conversation',

                    style: TextStyle(color: jaunePrincipal),
                  ),
                )
              else if (peutEnvoyer)
                zoneSaisie()
              else
                conversationFermee(),
          ],
        ),
      ),
    );
  }
}

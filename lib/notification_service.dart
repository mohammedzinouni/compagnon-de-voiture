
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class NotificationService {
  static const String _adresseApi =
      'http://127.0.0.1:8081';

  static final FirebaseMessaging _messaging =
      FirebaseMessaging.instance;

  static final FlutterLocalNotificationsPlugin
  _localNotifications =
  FlutterLocalNotificationsPlugin();

  static bool _deconnexionEnCours = false;
  static bool _initialise = false;

  static String? _uidAutorise;
  static String? _dernierToken;

  static Future<void> _operations = Future<void>.value();
  static Future<void>? _deconnexionFuture;

  // =====================================
  // CANAL DE NOTIFICATIONS ANDROID
  // =====================================

  static const AndroidNotificationChannel _channel =
  AndroidNotificationChannel(
    'fiftyfifty_notifications',
    'Notifications FiftyFifty',
    description: 'Messages et reservations FiftyFifty',
    importance: Importance.high,
  );

  // =====================================
  // GESTION DES OPERATIONS
  // =====================================

  static Future<void> _executer(
      Future<void> Function() operation,
      ) {
    final prochaine = _operations.then(
          (_) => operation(),
    );

    _operations = prochaine.catchError(
          (Object erreur, StackTrace stackTrace) {
        debugPrint(
          'Erreur operation FCM : ${erreur.runtimeType}',
        );
      },
    );

    return prochaine;
  }

  static bool _sessionValide(String uid) {
    return !_deconnexionEnCours &&
        _uidAutorise == uid &&
        FirebaseAuth.instance.currentUser?.uid == uid;
  }

  // =====================================
  // INITIALISATION DES NOTIFICATIONS
  // =====================================

  static Future<void> initialiser() async {
    if (_initialise) return;

    await _messaging.setAutoInitEnabled(false);

    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    const androidSettings =
    AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const settings = InitializationSettings(
      android: androidSettings,
    );

    await _localNotifications.initialize(
      settings: settings,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    FirebaseMessaging.onMessage.listen((message) {
      afficherNotification(message);
    });

    // Actualisation automatique du token
    _messaging.onTokenRefresh.listen((token) async {
      final uid = _uidAutorise;

      if (uid == null || !_sessionValide(uid)) {
        return;
      }

      await _executer(() async {
        if (!_sessionValide(uid)) return;

        await _enregistrerTokenInterne(
          uid,
          tokenActualise: token,
        );
      });
    });

    // Surveillance des changements de session
    FirebaseAuth.instance.authStateChanges().listen(
          (utilisateur) {
        if (utilisateur?.uid != _uidAutorise) {
          _uidAutorise = null;
        }
      },
    );

    _initialise = true;

    debugPrint(
      'Service FCM initialise',
    );
  }

  // =====================================
  // ENREGISTREMENT DU TOKEN
  // =====================================

  static Future<void> enregistrerToken() async {
    if (_deconnexionEnCours) return;

    final utilisateur =
        FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final uid = utilisateur.uid;

    await _executer(() async {
      if (_deconnexionEnCours ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        return;
      }

      _uidAutorise = uid;

      await _enregistrerTokenInterne(uid);
    });
  }

  static Future<void> _enregistrerTokenInterne(
      String uid, {
        String? tokenActualise,
      }) async {
    try {
      if (!_sessionValide(uid)) return;

      final utilisateur =
          FirebaseAuth.instance.currentUser;

      if (utilisateur == null) return;

      final autorisation =
      await _messaging.getNotificationSettings();

      if (autorisation.authorizationStatus !=
          AuthorizationStatus.authorized &&
          autorisation.authorizationStatus !=
              AuthorizationStatus.provisional) {
        return;
      }

      if (!_sessionValide(uid)) return;

      await _messaging.setAutoInitEnabled(true);

      final token =
          tokenActualise ?? await _messaging.getToken();

      if (token == null || token.isEmpty) return;

      if (!_sessionValide(uid)) return;

      _dernierToken = token;

      final idToken = await utilisateur.getIdToken();

      if (idToken == null || idToken.isEmpty) return;

      if (!_sessionValide(uid)) return;

      final response = await http.post(
        Uri.parse(
          '$_adresseApi/notifications/token',
        ),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'token': token,
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        debugPrint(
          'Token FCM enregistre avec succes',
        );
      } else {
        debugPrint(
          'Erreur enregistrement FCM : '
              '${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint(
        'Erreur enregistrement FCM : '
            '${e.runtimeType}',
      );
    }
  }

  // =====================================
  // SUPPRESSION DU TOKEN BACKEND
  // =====================================

  static Future<void> supprimerToken() async {
    await _executer(() async {
      await _supprimerTokenInterne();
    });
  }

  static Future<void> _supprimerTokenInterne() async {
    final utilisateur =
        FirebaseAuth.instance.currentUser;

    if (utilisateur == null) return;

    final token =
        _dernierToken ?? await _messaging.getToken();

    final idToken = await utilisateur.getIdToken();

    if (token == null ||
        token.isEmpty ||
        idToken == null ||
        idToken.isEmpty) {
      return;
    }

    if (FirebaseAuth.instance.currentUser?.uid !=
        utilisateur.uid) {
      return;
    }

    final response = await http.delete(
      Uri.parse(
        '$_adresseApi/notifications/token',
      ),
      headers: {
        'Authorization': 'Bearer $idToken',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'token': token,
      }),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200 &&
        response.statusCode != 204) {
      throw Exception(
        'Suppression token HTTP : '
            '${response.statusCode}',
      );
    }

    debugPrint(
      'Token FCM retire du Backend',
    );
  }

  // =====================================
  // DECONNEXION UTILISATEUR
  // =====================================

  static Future<void> deconnecter() {
    if (_deconnexionFuture != null) {
      return _deconnexionFuture!;
    }

    _deconnexionEnCours = true;
    _uidAutorise = null;

    final uid =
        FirebaseAuth.instance.currentUser?.uid;

    final operation = _executer(() async {
      try {
        if (FirebaseAuth.instance.currentUser?.uid != uid) {
          return;
        }

        try {
          await _messaging.setAutoInitEnabled(false);
        } catch (e) {
          debugPrint(
            'Erreur desactivation FCM : '
                '${e.runtimeType}',
          );
        }

        try {
          await _supprimerTokenInterne();
        } catch (e) {
          debugPrint(
            'Erreur suppression Backend : '
                '${e.runtimeType}',
          );
        }

        try {
          await _messaging.deleteToken();
        } catch (e) {
          debugPrint(
            'Erreur suppression FCM : '
                '${e.runtimeType}',
          );
        }

        try {
          await _localNotifications.cancelAll();
        } catch (e) {
          debugPrint(
            'Erreur notifications locales : '
                '${e.runtimeType}',
          );
        }

        _dernierToken = null;

        if (FirebaseAuth.instance.currentUser?.uid == uid) {
          await FirebaseAuth.instance.signOut();

          debugPrint(
            'Session Firebase fermee',
          );
        }
      } finally {
        _uidAutorise = null;
        _deconnexionEnCours = false;
      }
    });

    _deconnexionFuture = operation.whenComplete(() {
      _deconnexionFuture = null;
    });

    return _deconnexionFuture!;
  }

  // =====================================
  // AFFICHAGE DES NOTIFICATIONS
  // =====================================

  static Future<void> afficherNotification(
      RemoteMessage message,
      ) async {
    final uid = _uidAutorise;

    if (uid == null || !_sessionValide(uid)) {
      return;
    }

    // Verifier le destinataire de la notification
    if (message.data['destinataireId'] != uid) {
      return;
    }

    final notification = message.notification;

    if (notification == null) return;

    await _executer(() async {
      if (!_sessionValide(uid)) return;

      await _localNotifications.show(
        id: notification.hashCode,
        title: notification.title,
        body: notification.body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'fiftyfifty_notifications',
            'Notifications FiftyFifty',
            channelDescription:
            'Messages et reservations FiftyFifty',
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
          ),
        ),
      );
    });
  }
}

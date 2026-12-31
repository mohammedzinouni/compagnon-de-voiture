import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

typedef NomLieuCarte = ({String nom, bool enregistrable});

class ItineraireCarte {
  final List<LatLng> points;
  final double distanceKm;
  final double dureeSecondes;

  const ItineraireCarte({
    required this.points,
    required this.distanceKm,
    required this.dureeSecondes,
  });
}

/// Les informations de géocodage sont temporaires sauf si un abonnement
/// autorise explicitement leur stockage permanent.
class ServiceCartographie {
  static const cle = String.fromEnvironment('STADIA_MAPS_API_KEY');
  static const routageDemo =
      kDebugMode && bool.fromEnvironment('FIFTYFIFTY_ROUTAGE_DEMO');
  static const _identifiant = 'FiftyFifty-Carte-Trajets';
  static const _agent =
      '$_identifiant/1.0 (+https://github.com/mohammedzinouni/compagnon-de-voiture)';
  static final _horlogeDemo = Stopwatch()..start();
  static Duration? _dernierAppelDemo;
  static final _cacheRoutesDemo = <String, ItineraireCarte>{};

  static const disponible = cle != '';
  static const stockageVillesAutorise = bool.fromEnvironment(
    'STADIA_GEOCODING_STORAGE_ALLOWED',
  );

  static List<dynamic>? _villesMaroc;
  static bool peutChercherVille({required bool quartier}) =>
      disponible || !quartier;

  final http.Client _client;
  final Map<String, String> _villes = {};

  ServiceCartographie({http.Client? client})
    : _client = client ?? http.Client();

  Map<String, String> get _headers => {
    'Authorization': 'Stadia-Auth $cle',
    'Accept': 'application/json',
    'User-Agent': _agent,
  };

  Future<NomLieuCarte?> ville(LatLng point, {bool quartier = false}) async {
    if (disponible) {
      try {
        final nom = await _villeStadia(point, quartier: quartier);
        if (nom != null) {
          return (nom: nom, enregistrable: stockageVillesAutorise);
        }
      } catch (_) {
        // Pour une ville, le répertoire local reste disponible.
      }
    }
    if (quartier) return null;
    final nom = await _villeProche(point);
    return nom == null ? null : (nom: nom, enregistrable: true);
  }

  Future<String?> _villeProche(LatLng point) async {
    final villes = _villesMaroc ??= jsonDecode(
      await rootBundle.loadString('assets/villes_maroc.json'),
    ) as List<dynamic>;
    const distance = DistanceHaversine(roundResult: false);
    var limiteKm = 12.0;
    String? nom;
    for (final ville in villes.cast<List<dynamic>>()) {
      final position = LatLng(
        (ville[1] as num).toDouble(),
        (ville[2] as num).toDouble(),
      );
      final kilometres = distance.as(LengthUnit.Kilometer, point, position);
      if (kilometres < limiteKm) {
        limiteKm = kilometres;
        nom = ville[0] as String;
      }
    }
    return nom;
  }

  Future<String?> _villeStadia(LatLng point, {required bool quartier}) async {
    final cacheKey = '$quartier:${point.latitude},${point.longitude}';
    if (_villes.containsKey(cacheKey)) return _villes[cacheKey];

    final uri = Uri.https('api.stadiamaps.com', '/geocoding/v1/reverse', {
      'point.lat': point.latitude.toString(),
      'point.lon': point.longitude.toString(),
      'layers': quartier ? 'neighbourhood' : 'locality',
      'size': '3',
      'lang': 'fr',
    });
    final reponse = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 12));
    if (reponse.statusCode != 200) {
      throw StateError('Géocodage indisponible (${reponse.statusCode})');
    }
    final data = jsonDecode(reponse.body) as Map<String, dynamic>;
    final features = data['features'] as List<dynamic>? ?? [];
    for (final feature in features) {
      if (feature is! Map) continue;
      final p = feature['properties'];
      if (p is! Map) continue;
      final couche = quartier ? 'neighbourhood' : 'locality';
      final nom = p['layer'] == couche ? p['name'] : p[couche];
      if (nom is String && nom.trim().isNotEmpty && nom.length <= 150) {
        return _villes[cacheKey] = nom.trim();
      }
    }
    return null;
  }

  Future<ItineraireCarte> itineraire(
    LatLng depart,
    LatLng destination, {
    required bool moto,
    List<LatLng> etapes = const [],
  }) async {
    if (depart == destination) throw StateError('Points identiques');
    final requete = jsonEncode({
      'locations': [
        for (final point in [depart, ...etapes, destination])
          {'lat': point.latitude, 'lon': point.longitude, 'type': 'break'},
      ],
      'costing': moto ? 'motorcycle' : 'auto',
      'units': 'kilometers',
    });

    if (!disponible) {
      if (routageDemo) return _itineraireDemo(requete);
      throw StateError('Clé cartographique requise');
    }

    final reponse = await _client
        .post(
          Uri.https('api.stadiamaps.com', '/route/v1'),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: requete,
        )
        .timeout(const Duration(seconds: 20));
    return _lireItineraire(reponse);
  }

  Future<ItineraireCarte> _itineraireDemo(String requete) async {
    if (_cacheRoutesDemo[requete] case final route?) return route;

    final maintenant = _horlogeDemo.elapsed;
    if (_dernierAppelDemo case final dernier?) {
      if (maintenant - dernier < const Duration(seconds: 1)) {
        throw StateError('Attendez une seconde avant de réessayer');
      }
    }
    _dernierAppelDemo = maintenant;

    final reponse = await _client
        .get(
          Uri.https('valhalla1.openstreetmap.de', '/route', {'json': requete}),
          headers: {
            'Accept': 'application/json',
            'User-Agent': _agent,
            'X-Client-Id': _identifiant,
          },
        )
        .timeout(const Duration(seconds: 20));
    final route = _lireItineraire(reponse);
    if (_cacheRoutesDemo.length == 16) {
      _cacheRoutesDemo.remove(_cacheRoutesDemo.keys.first);
    }
    return _cacheRoutesDemo[requete] = route;
  }

  ItineraireCarte _lireItineraire(http.Response reponse) {
    if (reponse.statusCode != 200) {
      throw StateError('Itinéraire indisponible (${reponse.statusCode})');
    }
    final data = jsonDecode(reponse.body) as Map<String, dynamic>;
    final trip = data['trip'];
    if (trip is! Map) throw const FormatException('Itinéraire absent');
    final legs = trip['legs'];
    final summary = trip['summary'];
    if (legs is! List || summary is! Map) {
      throw const FormatException('Réponse itinéraire invalide');
    }
    final points = <LatLng>[];
    for (final leg in legs) {
      if (leg is! Map || leg['shape'] is! String) continue;
      points.addAll(decoderPolyline6(leg['shape'] as String));
    }
    if (points.length < 2 ||
        summary['length'] is! num ||
        summary['time'] is! num) {
      throw const FormatException('Géométrie itinéraire absente');
    }
    return ItineraireCarte(
      points: List.unmodifiable(points),
      distanceKm: (summary['length'] as num).toDouble(),
      dureeSecondes: (summary['time'] as num).toDouble(),
    );
  }

  static List<LatLng> decoderPolyline6(String forme) {
    var index = 0;
    var lat = 0;
    var lon = 0;
    final points = <LatLng>[];

    int lireDelta() {
      var resultat = 0;
      var shift = 0;
      while (true) {
        if (index >= forme.length || shift > 30) {
          throw const FormatException('Polyline invalide');
        }
        final valeur = forme.codeUnitAt(index++) - 63;
        if (valeur < 0 || valeur > 63) {
          throw const FormatException('Polyline invalide');
        }
        resultat |= (valeur & 31) << shift;
        shift += 5;
        if (valeur < 32) break;
      }
      return (resultat & 1) != 0 ? ~(resultat >> 1) : resultat >> 1;
    }

    while (index < forme.length) {
      lat += lireDelta();
      lon += lireDelta();
      final latitude = lat / 1e6;
      final longitude = lon / 1e6;
      if (latitude.abs() > 90 || longitude.abs() > 180) {
        throw const FormatException('Coordonnées invalides');
      }
      points.add(LatLng(latitude, longitude));
    }
    return points;
  }

  void dispose() => _client.close();
}

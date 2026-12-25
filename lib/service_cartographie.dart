import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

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
  static const disponible = cle != '';
  static const stockageVillesAutorise = bool.fromEnvironment(
    'STADIA_GEOCODING_STORAGE_ALLOWED',
  );

  final http.Client _client;
  final Map<String, String> _villes = {};

  ServiceCartographie({http.Client? client})
    : _client = client ?? http.Client();

  Map<String, String> get _headers => {
    'Authorization': 'Stadia-Auth $cle',
    'Accept': 'application/json',
    'User-Agent': 'FiftyFifty-Carte-Trajets/1.0',
  };

  Future<String?> ville(LatLng point) async {
    if (!disponible) return null;
    final cacheKey =
        '${point.latitude.toStringAsFixed(5)},${point.longitude.toStringAsFixed(5)}';
    if (_villes.containsKey(cacheKey)) return _villes[cacheKey];

    final uri = Uri.https('api.stadiamaps.com', '/geocoding/v1/reverse', {
      'point.lat': point.latitude.toString(),
      'point.lon': point.longitude.toString(),
      'layers': 'locality',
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
      final nom = p['layer'] == 'locality' ? p['name'] : p['locality'];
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
  }) async {
    if (!disponible) throw StateError('Clé cartographique requise');
    if (depart == destination) throw StateError('Points identiques');
    final uri = Uri.https('api.stadiamaps.com', '/route/v1');
    final reponse = await _client
        .post(
          uri,
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'locations': [
              {
                'lat': depart.latitude,
                'lon': depart.longitude,
                'type': 'break',
              },
              {
                'lat': destination.latitude,
                'lon': destination.longitude,
                'type': 'break',
              },
            ],
            'costing': moto ? 'motorcycle' : 'auto',
            'units': 'kilometers',
          }),
        )
        .timeout(const Duration(seconds: 20));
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

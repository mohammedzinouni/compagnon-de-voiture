import 'package:latlong2/latlong.dart';

class PointItineraire {
  static const maximumEtapes = 48;

  final String nom;
  final LatLng position;

  const PointItineraire(this.nom, this.position);

  Map<String, Object> toJson() => {
    'nom': nom,
    'lat': position.latitude,
    'lon': position.longitude,
  };

  static List<PointItineraire> lire(Object? valeur) {
    if (valeur is! List || valeur.length < 2 || valeur.length > 50) {
      return const [];
    }
    final points = <PointItineraire>[];
    for (final point in valeur) {
      if (point is! Map) return const [];
      final nom = point['nom'];
      final lat = point['lat'];
      final lon = point['lon'];
      if (nom is! String ||
          nom.trim().isEmpty ||
          lat is! num ||
          !lat.isFinite ||
          lat.abs() > 90 ||
          lon is! num ||
          !lon.isFinite ||
          lon.abs() > 180) {
        return const [];
      }
      points.add(PointItineraire(nom, LatLng(lat.toDouble(), lon.toDouble())));
    }
    return points;
  }
}

List<Map<String, Object>> preparerItineraire(
  String depart,
  LatLng? departCarte,
  List<PointItineraire> etapes,
  String destination,
  LatLng? destinationCarte,
) {
  if (departCarte == null || destinationCarte == null) return const [];
  return [
    PointItineraire(depart, departCarte).toJson(),
    ...etapes.map((etape) => etape.toJson()),
    PointItineraire(destination, destinationCarte).toJson(),
  ];
}

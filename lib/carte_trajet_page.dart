import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'service_cartographie.dart';

enum PointCarteTrajet { depart, destination }

typedef FournisseurPosition = Future<LatLng> Function();

class SelectionCarteTrajet {
  final LatLng? depart;
  final LatLng? destination;

  final String? villeDepart;
  final String? villeDestination;
  final bool departModifie;
  final bool destinationModifie;

  const SelectionCarteTrajet({
    this.depart,
    this.destination,
    this.villeDepart,
    this.villeDestination,
    this.departModifie = false,
    this.destinationModifie = false,
  });
}

class CarteTrajetPage extends StatefulWidget {
  final LatLng? departInitial;
  final LatLng? destinationInitiale;
  final PointCarteTrajet pointSelectionneInitial;
  final FournisseurPosition? fournirPosition;
  final String? villeDepartInitiale;
  final String? villeDestinationInitiale;
  final bool pourMoto;

  const CarteTrajetPage({
    super.key,
    this.departInitial,
    this.destinationInitiale,
    this.pointSelectionneInitial = PointCarteTrajet.depart,
    this.fournirPosition,
    this.villeDepartInitiale,
    this.villeDestinationInitiale,
    this.pourMoto = false,
  });

  @override
  State<CarteTrajetPage> createState() => _CarteTrajetPageState();
}

class _CarteTrajetPageState extends State<CarteTrajetPage> {
  static const _cleStadia = ServiceCartographie.cle;
  static const _utiliserStadia = _cleStadia != '';

  static const _fond = Color(0xFF0D0D0F);
  static const _jaune = Color(0xFFFFC107);
  static const _positionParDefaut = LatLng(34.68, -1.91);

  final _mapController = MapController();
  late LatLng? _depart;
  late LatLng? _destination;
  late PointCarteTrajet _pointSelectionne;
  bool _chargementPosition = false;
  final _service = ServiceCartographie();
  String? _villeDepart;
  String? _villeDestination;
  bool _departModifie = false;
  bool _destinationModifie = false;
  bool _chargementVilleDepart = false;
  bool _chargementVilleDestination = false;
  bool _chargementItineraire = false;
  String? _erreurItineraire;
  ItineraireCarte? _itineraire;
  Timer? _temporisation;
  int _versionDepart = 0;
  int _versionDestination = 0;
  int _versionRoute = 0;

  @override
  void initState() {
    super.initState();
    _depart = widget.departInitial;
    _destination = widget.destinationInitiale;
    _pointSelectionne = widget.pointSelectionneInitial;
    _villeDepart = widget.villeDepartInitiale;
    _villeDestination = widget.villeDestinationInitiale;
    if (ServiceCartographie.disponible &&
        _depart != null &&
        _destination != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _programmerItineraire();
      });
    }
  }

  LatLng get _centreInitial {
    if (_depart != null && _destination != null) {
      return LatLng(
        (_depart!.latitude + _destination!.latitude) / 2,
        (_depart!.longitude + _destination!.longitude) / 2,
      );
    }
    return _depart ?? _destination ?? _positionParDefaut;
  }

  Future<LatLng> _obtenirPositionActuelle() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const _ErreurPosition(
        'Activez la localisation sur votre appareil.',
      );
    }

    var autorisation = await Geolocator.checkPermission();
    if (autorisation == LocationPermission.denied) {
      autorisation = await Geolocator.requestPermission();
    }
    if (autorisation == LocationPermission.deniedForever) {
      throw const _ErreurPosition(
        'Autorisez la localisation dans les paramètres de l’appareil.',
      );
    }
    if (autorisation == LocationPermission.denied) {
      throw const _ErreurPosition(
        'Autorisez l’accès à votre position pour utiliser cette fonction.',
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return LatLng(position.latitude, position.longitude);
  }

  @override
  void dispose() {
    _temporisation?.cancel();
    _service.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _definirPoint(LatLng position) {
    final estDepart = _pointSelectionne == PointCarteTrajet.depart;
    final version = estDepart ? ++_versionDepart : ++_versionDestination;
    setState(() {
      if (estDepart) {
        _depart = position;
        _departModifie = true;
        _villeDepart = null;
        _chargementVilleDepart = ServiceCartographie.disponible;
      } else {
        _destination = position;
        _destinationModifie = true;
        _villeDestination = null;
        _chargementVilleDestination = ServiceCartographie.disponible;
      }
    });
    if (ServiceCartographie.disponible) {
      unawaited(_chargerVille(position, estDepart, version));
    }
    _programmerItineraire();
  }

  Future<void> _chargerVille(
    LatLng position,
    bool estDepart,
    int version,
  ) async {
    String? ville;
    try {
      ville = await _service.ville(position);
    } catch (_) {
      // La sélection reste utilisable si le géocodage est indisponible.
    }
    if (!mounted ||
        version != (estDepart ? _versionDepart : _versionDestination)) {
      return;
    }
    setState(() {
      if (estDepart) {
        _villeDepart = ville;
        _chargementVilleDepart = false;
      } else {
        _villeDestination = ville;
        _chargementVilleDestination = false;
      }
    });
  }

  void _programmerItineraire() {
    _temporisation?.cancel();
    final version = ++_versionRoute;
    final depart = _depart;
    final destination = _destination;
    final possible =
        ServiceCartographie.disponible &&
        depart != null &&
        destination != null &&
        depart != destination;
    setState(() {
      _itineraire = null;
      _erreurItineraire = null;
      _chargementItineraire = possible;
    });
    if (!possible) return;
    _temporisation = Timer(const Duration(milliseconds: 450), () {
      unawaited(_chargerItineraire(depart, destination, version));
    });
  }

  Future<void> _chargerItineraire(
    LatLng depart,
    LatLng destination,
    int version,
  ) async {
    try {
      final route = await _service.itineraire(
        depart,
        destination,
        moto: widget.pourMoto,
      );
      if (!mounted || version != _versionRoute) return;
      setState(() {
        _itineraire = route;
        _chargementItineraire = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || version != _versionRoute) return;
        _mapController.fitCamera(
          CameraFit.coordinates(
            coordinates: route.points,
            padding: const EdgeInsets.all(38),
          ),
        );
      });
    } catch (_) {
      if (!mounted || version != _versionRoute) return;
      setState(() {
        _chargementItineraire = false;
        _erreurItineraire = 'Itinéraire routier indisponible. Réessayez.';
      });
    }
  }

  Future<void> _utiliserMaPosition() async {
    if (_chargementPosition) return;
    setState(() => _chargementPosition = true);
    try {
      final position =
          await (widget.fournirPosition ?? _obtenirPositionActuelle)();
      if (mounted) {
        _definirPoint(position);
        _mapController.move(position, 14);
      }
    } on _ErreurPosition catch (erreur) {
      _afficherMessage(erreur.message);
    } on LocationServiceDisabledException {
      _afficherMessage('Activez la localisation sur votre appareil.');
    } on PermissionDeniedException {
      _afficherMessage(
        'Autorisez l’accès à votre position dans les paramètres de l’appareil.',
      );
    } on PermissionRequestInProgressException {
      _afficherMessage('Une demande de permission est déjà en cours.');
    } on PermissionDefinitionsNotFoundException {
      _afficherMessage(
        'La permission de localisation n’est pas configurée pour cette plateforme.',
      );
    } on TimeoutException {
      _afficherMessage('La position n’a pas pu être déterminée à temps.');
    } on PlatformException catch (erreur) {
      _afficherMessage(
        erreur.message ?? 'Impossible de récupérer votre position.',
      );
    } finally {
      if (mounted) setState(() => _chargementPosition = false);
    }
  }

  void _afficherMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _formater(LatLng? point) {
    if (point == null) return 'Non défini';
    return '${point.latitude.toStringAsFixed(5)}, '
        '${point.longitude.toStringAsFixed(5)}';
  }

  String _libellePoint(LatLng? point, String? ville, bool chargement) {
    if (point == null) return _formater(point);
    if (chargement) return 'Recherche de la ville…';
    return ville ?? _formater(point);
  }

  String _resumeItineraire(ItineraireCarte route) {
    final minutes = (route.dureeSecondes / 60).round();
    final heures = minutes ~/ 60;
    final duree = heures > 0
        ? '$heures h ${minutes % 60} min'
        : '$minutes min';
    return '${route.distanceKm.toStringAsFixed(1)} km · $duree (estimé)';
  }

  List<Marker> _marqueurs() {
    final marqueurs = <Marker>[];
    if (_depart case final depart?) {
      marqueurs.add(
        Marker(
          key: const ValueKey('marqueur-depart'),
          point: depart,
          width: 52,
          height: 54,
          child: IconButton(
            tooltip: 'Départ',
            onPressed: () =>
                setState(() => _pointSelectionne = PointCarteTrajet.depart),
            icon: const Icon(Icons.trip_origin, color: Colors.green, size: 38),
          ),
        ),
      );
    }
    if (_destination case final destination?) {
      marqueurs.add(
        Marker(
          key: const ValueKey('marqueur-destination'),
          point: destination,
          width: 52,
          height: 54,
          child: IconButton(
            tooltip: 'Destination',
            onPressed: () => setState(
              () => _pointSelectionne = PointCarteTrajet.destination,
            ),
            icon: const Icon(
              Icons.location_on,
              color: Colors.redAccent,
              size: 42,
            ),
          ),
        ),
      );
    }
    return marqueurs;
  }

  @override
  Widget build(BuildContext context) {
    final peutConfirmer =
        (_depart != null || _destination != null) &&
        !_chargementVilleDepart &&
        !_chargementVilleDestination &&
        !_chargementItineraire;

    return Scaffold(
      backgroundColor: _fond,
      appBar: AppBar(
        title: const Text('Carte du trajet'),
        backgroundColor: _fond,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SegmentedButton<PointCarteTrajet>(
                segments: const [
                  ButtonSegment(
                    value: PointCarteTrajet.depart,
                    icon: Icon(Icons.trip_origin, color: Colors.green),
                    label: Text('Départ'),
                  ),
                  ButtonSegment(
                    value: PointCarteTrajet.destination,
                    icon: Icon(Icons.location_on, color: Colors.redAccent),
                    label: Text('Destination'),
                  ),
                ],
                selected: {_pointSelectionne},
                onSelectionChanged: (selection) {
                  setState(() => _pointSelectionne = selection.first);
                },
              ),
            ),
            Expanded(
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _centreInitial,
                  initialZoom: _depart != null || _destination != null ? 13 : 6,
                  initialCameraFit:
                      _depart != null &&
                          _destination != null &&
                          _depart != _destination
                      ? CameraFit.coordinates(
                          coordinates: [_depart!, _destination!],
                          padding: const EdgeInsets.all(64),
                        )
                      : null,
                  onTap: (_, position) {
                    _definirPoint(position);
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: _utiliserStadia
                        ? 'https://tiles.stadiamaps.com/tiles/alidade_smooth/{z}/{x}/{y}.png'
                        : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    maxNativeZoom: _utiliserStadia ? 20 : 19,
                    tileProvider: NetworkTileProvider(
                      headers: {
                        'User-Agent': 'FiftyFifty-Carte-Trajets/1.0 (com.example.compagnon_voiture)',
                        if (_utiliserStadia)
                          'Authorization': 'Stadia-Auth $_cleStadia',
                      },
                      attemptDecodeOfHttpErrorResponses: false,
                    ),
                  ),
                  if (_itineraire case final route?)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: route.points,
                          color: const Color(0xFF1565C0),
                          strokeWidth: 6,
                          borderColor: Colors.white,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  MarkerLayer(markers: _marqueurs()),
                  SimpleAttributionWidget(
                    source: Text(
                      _utiliserStadia
                          ? '© Stadia Maps · © OpenMapTiles · © OpenStreetMap'
                          : '© OpenStreetMap contributors',
                      style: const TextStyle(color: Colors.black, fontSize: 10),
                    ),
                    backgroundColor: Colors.white,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Touchez la carte pour placer le point sélectionné.',
                    style: TextStyle(color: Colors.white.withAlpha(190)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Départ : ${_libellePoint(_depart, _villeDepart, _chargementVilleDepart)}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Destination : ${_libellePoint(_destination, _villeDestination, _chargementVilleDestination)}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  if (_chargementItineraire) ...[
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                    const Text(
                      'Calcul de l’itinéraire…',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ] else if (_itineraire case final route?) ...[
                    const SizedBox(height: 8),
                    Text(
                      _resumeItineraire(route),
                      style: const TextStyle(
                        color: _jaune,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ] else if (_erreurItineraire case final erreur?) ...[
                    const SizedBox(height: 8),
                    Text(
                      erreur,
                      style: const TextStyle(color: Colors.orangeAccent),
                    ),
                    TextButton(
                      onPressed: _programmerItineraire,
                      child: const Text('Réessayer'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _chargementPosition
                              ? null
                              : _utiliserMaPosition,
                          icon: _chargementPosition
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location),
                          label: const Text('Ma position'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _jaune,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: peutConfirmer
                              ? () => Navigator.pop(
                                  context,
                                  SelectionCarteTrajet(
                                    depart: _depart,
                                    destination: _destination,
                                    villeDepart: _villeDepart,
                                    villeDestination: _villeDestination,
                                    departModifie: _departModifie,
                                    destinationModifie: _destinationModifie,
                                  ),
                                )
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _jaune,
                            foregroundColor: Colors.black,
                          ),
                          child: const Text('Confirmer'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErreurPosition implements Exception {
  final String message;

  const _ErreurPosition(this.message);
}

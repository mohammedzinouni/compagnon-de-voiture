import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum PointCarteTrajet { depart, destination }

typedef FournisseurPosition = Future<LatLng> Function();

class SelectionCarteTrajet {
  final LatLng? depart;
  final LatLng? destination;

  const SelectionCarteTrajet({this.depart, this.destination});
}

class CarteTrajetPage extends StatefulWidget {
  final LatLng? departInitial;
  final LatLng? destinationInitiale;
  final PointCarteTrajet pointSelectionneInitial;
  final FournisseurPosition? fournirPosition;

  const CarteTrajetPage({
    super.key,
    this.departInitial,
    this.destinationInitiale,
    this.pointSelectionneInitial = PointCarteTrajet.depart,
    this.fournirPosition,
  });

  @override
  State<CarteTrajetPage> createState() => _CarteTrajetPageState();
}

class _CarteTrajetPageState extends State<CarteTrajetPage> {
  static const _fond = Color(0xFF0D0D0F);
  static const _jaune = Color(0xFFFFC107);
  static const _positionParDefaut = LatLng(34.68, -1.91);

  final _mapController = MapController();
  late LatLng? _depart;
  late LatLng? _destination;
  late PointCarteTrajet _pointSelectionne;
  bool _chargementPosition = false;

  @override
  void initState() {
    super.initState();
    _depart = widget.departInitial;
    _destination = widget.destinationInitiale;
    _pointSelectionne = widget.pointSelectionneInitial;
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

  void _definirPoint(LatLng position) {
    setState(() {
      if (_pointSelectionne == PointCarteTrajet.depart) {
        _depart = position;
      } else {
        _destination = position;
      }
    });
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
    final peutConfirmer = _depart != null || _destination != null;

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
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.compagnon_voiture',
                  ),
                  MarkerLayer(markers: _marqueurs()),
                  const SimpleAttributionWidget(
                    source: Text('OpenStreetMap contributors'),
                    backgroundColor: Colors.white70,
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
                    'Départ : ${_formater(_depart)}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Destination : ${_formater(_destination)}',
                    style: const TextStyle(color: Colors.white),
                  ),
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

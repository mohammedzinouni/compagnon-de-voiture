import 'dart:convert';

import 'package:compagnon_voiture/service_cartographie.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test(
    'Le routage de démonstration suit les étapes et réutilise le résultat',
    () async {
      const depart = LatLng(34.68, -1.91);
      const etape = LatLng(34.95, -2.10);
      const arrivee = LatLng(34.92599, -2.32852);
      var appels = 0;
      final service = ServiceCartographie(
        client: MockClient((requete) async {
          appels++;
          expect(requete.url.host, 'valhalla1.openstreetmap.de');
          expect(requete.headers['x-client-id'], 'FiftyFifty-Carte-Trajets');
          final corps = jsonDecode(requete.url.queryParameters['json']!) as Map;
          expect(corps['costing'], 'auto');
          expect(corps['locations'], [
            for (final point in [depart, etape, arrivee])
              {'lat': point.latitude, 'lon': point.longitude, 'type': 'break'},
          ]);
          return http.Response(
            jsonEncode({
              'trip': {
                'summary': {'length': 60.32, 'time': 3540},
                'legs': [
                  {'shape': r'_kucaA~mqsB_jnO~arJ'},
                  {'shape': r'_vdtaA~pd_Cr{m@ni}L'},
                ],
              },
            }),
            200,
          );
        }),
      );
      addTearDown(service.dispose);

      final premier = await service.itineraire(
        depart,
        arrivee,
        moto: false,
        etapes: [etape],
      );
      final second = await service.itineraire(
        depart,
        arrivee,
        moto: false,
        etapes: [etape],
      );
      expect(appels, 1);
      expect(second, same(premier));
      expect(premier.points, [depart, etape, etape, arrivee]);
      expect(premier.distanceKm, 60.32);
      expect(premier.dureeSecondes, 3540);
    },
    skip: !ServiceCartographie.routageDemo,
  );
}

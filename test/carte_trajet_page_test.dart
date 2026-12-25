import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:compagnon_voiture/carte_trajet_page.dart';

void main() {
  testWidgets('La confirmation retourne les points au formulaire appelant', (
    tester,
  ) async {
    final resultatCarte = Completer<SelectionCarteTrajet?>();
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                final selection = await Navigator.of(context)
                    .push<SelectionCarteTrajet>(
                      MaterialPageRoute(
                        builder: (_) => const CarteTrajetPage(),
                      ),
                    );
                resultatCarte.complete(selection);
              },
              child: const Text('Ouvrir la carte'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ouvrir la carte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Destination'));
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Confirmer'));
    await tester.pump();

    final selection = await resultatCarte.future;
    expect(selection?.depart, isNull);
    expect(selection?.destination, isNotNull);
  });

  testWidgets(
    'La carte affiche les marqueurs initiaux de départ et destination',
    (tester) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: CarteTrajetPage(
            departInitial: LatLng(34.68, -1.91),
            destinationInitiale: LatLng(35.17, -2.93),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byTooltip('Départ'), findsOneWidget);
      expect(find.byTooltip('Destination'), findsOneWidget);
    },
  );

  testWidgets('La carte permet une sélection manuelle du point actif', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: CarteTrajetPage(
          pointSelectionneInitial: PointCarteTrajet.destination,
        ),
      ),
    );

    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Destination : 34.'), findsOneWidget);
    expect(find.text('Départ : Non défini'), findsOneWidget);
  });

  testWidgets('Le GPS est sollicité uniquement après le bouton explicite', (
    tester,
  ) async {
    var appelsPosition = 0;
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: CarteTrajetPage(
          fournirPosition: () async {
            appelsPosition++;
            return const LatLng(34.01234, -1.98765);
          },
        ),
      ),
    );

    expect(appelsPosition, 0);
    await tester.tap(find.text('Ma position'));
    await tester.pump();

    expect(appelsPosition, 1);
    expect(find.text('Départ : 34.01234, -1.98765'), findsOneWidget);
  });
}

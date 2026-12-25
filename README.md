# compagnon_voiture

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Carte et itinéraires

La carte peut utiliser Stadia Maps pour afficher les fonds de carte, trouver la
ville sélectionnée et calculer un itinéraire routier. Fournir une clé de
développement au lancement, sans l'enregistrer dans le dépôt :

    flutter run --dart-define=STADIA_MAPS_API_KEY=VOTRE_CLE

Sur Android, conserver la configuration Firebase et les adresses API de
l'équipe. Le backend doit être accessible depuis l'appareil (par exemple via
adb reverse en développement).

Le géocodage permet de remplir les champs de recherche. Pour la publication
et la modification de trajets, les villes restent saisies manuellement, sauf
si une offre autorise explicitement leur conservation permanente et que
STADIA_GEOCODING_STORAGE_ALLOWED=true est fourni au lancement. L'itinéraire ne
modifie pas le schéma Firestore. Les clés de développement et de production
doivent rester séparées.
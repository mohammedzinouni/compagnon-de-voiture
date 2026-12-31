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

Le conducteur sélectionne le départ, l’arrivée et les points de passage sur la
carte. La liste ordonnée de points GPS est enregistrée dans Firestore sous
`itineraire`. Dans les résultats et dans « Mes trajets », « Voir sur la carte »
recalcule le tracé routier à partir de ces points. Les trajets déjà publiés
peuvent recevoir des points dans le formulaire de modification.

Stadia propose le nom de la ville en voiture et du quartier en moto. Pour
enregistrer automatiquement ces noms, il faut une offre qui autorise leur
stockage permanent et lancer l’application avec
`--dart-define=STADIA_GEOCODING_STORAGE_ALLOWED=true`. Si le géocodage ne renvoie
pas de nom ou que le stockage automatique est désactivé, le champ reste
modifiable. Les clés de développement et de production doivent rester séparées.

### Suggestion de ville au Maroc

En l’absence d’un résultat Stadia, la sélection d’une ville peut utiliser le
répertoire embarqué [GeoNames](https://www.geonames.org/export/) sous
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Le jeu `MA.zip` a été filtré pour conserver les chefs-lieux et les localités
d’au moins 1 000 habitants. Le nom proposé correspond à la localité répertoriée
la plus proche à moins de 12 km. Le formulaire permet de corriger ce nom.

### Tracé routier sur l’émulateur

Pour un test local non commercial sans clé Stadia, lancer l’application de
débogage avec `--dart-define=FIFTYFIFTY_ROUTAGE_DEMO=true`. Le bouton
« Calculer le tracé » envoie les coordonnées du trajet au service public de
démonstration [Valhalla / FOSSGIS](https://valhalla.github.io/valhalla/start/introduction/).
Le calcul est lancé à la demande, à raison d’une requête maximum par seconde,
et un résultat récent est réutilisé pendant la session. Cette option est
désactivée dans les versions distribuées en mode release.

## Tester en équipe

L’application et le serveur utilisent le projet Firebase `fiftyfifty-6424a`.
Le serveur utilise un compte de service issu de ce projet, configuré via
`GOOGLE_APPLICATION_CREDENTIALS`. Les droits admin de l’application se
configurent côté serveur avec `FIFTYFIFTY_ADMIN_UID`, en utilisant un UID
Firebase de ce même projet.

Pour une démo locale, démarrez le serveur et reliez l’appareil avec
`adb reverse tcp:8081 tcp:8081` (adaptez le second port si nécessaire).
Le stockage local des pièces fictives est documenté dans le README du serveur.

Pour partager un APK autonome, utilisez un serveur de l’équipe accessible
en HTTPS avec un stockage privé persistant. Remplacez l’adresse d’exemple,
sans ajouter de barre oblique finale :

```sh
flutter build apk --debug --dart-define=FIFTYFIFTY_API_URL=https://api.exemple.com
```

L’APK de test se trouve dans `build/app/outputs/flutter-apk/app-debug.apk`.
## 🎬 Vidéos de démonstration

### 1. Création de compte et passage en mode conducteur

Démonstration de la création d'un compte passager et du passage au mode conducteur.

### 2. Recherche et consultation des trajets

Démonstration de la recherche des trajets disponibles et de la consultation de leurs détails.

### 📥 Accéder aux vidéos

Les deux vidéos sont disponibles dans la section Releases du dépôt.

[Voir les vidéos de démonstration](https://github.com/mohammedzinouni/compagnon-de-voiture/releases/tag/v1.0-demo)







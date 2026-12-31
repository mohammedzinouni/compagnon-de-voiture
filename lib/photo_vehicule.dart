import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'main.dart';

const adressePhotoVehicule = '${fiftyFiftyApiUrl}/profil/vehicule/photo';

const tailleMaxPhotoVehicule = 2000000;

// =====================================
// WIDGET PHOTO DU VEHICULE
// =====================================

class PhotoVehicule extends StatefulWidget {
  final String uid;
  final ValueChanged<bool> onOccupationChanged;

  const PhotoVehicule({
    super.key,
    required this.uid,
    required this.onOccupationChanged,
  });

  @override
  State<PhotoVehicule> createState() => _PhotoVehiculeState();
}

class _PhotoVehiculeState extends State<PhotoVehicule> {
  Uint8List? photo;

  bool chargement = false;
  bool modificationEnCours = false;

  String? erreur;

  final ImagePicker picker = ImagePicker();

  bool get sessionValide =>
      FirebaseAuth.instance.currentUser?.uid == widget.uid;

  bool get occupe => chargement || modificationEnCours;

  @override
  void initState() {
    super.initState();
    chargerPhoto();
  }

  // =====================================
  // RECUPERER TOKEN FIREBASE
  // =====================================

  Future<String> recupererToken() async {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null || !sessionValide) {
      throw Exception('Session non autorisée');
    }

    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token introuvable');
    }

    if (!sessionValide) {
      throw Exception('Session modifiée');
    }

    return token;
  }

  // =====================================
  // DETECTER FORMAT IMAGE
  // =====================================

  String? detecterType(Uint8List image) {
    // JPEG

    if (image.length >= 3 &&
        image[0] == 255 &&
        image[1] == 216 &&
        image[2] == 255) {
      return 'image/jpeg';
    }

    // PNG

    if (image.length >= 8 &&
        image[0] == 137 &&
        image[1] == 80 &&
        image[2] == 78 &&
        image[3] == 71 &&
        image[4] == 13 &&
        image[5] == 10 &&
        image[6] == 26 &&
        image[7] == 10) {
      return 'image/png';
    }

    // WEBP

    if (image.length >= 12 &&
        String.fromCharCodes(image.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(image.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }

    return null;
  }

  // =====================================
  // MESSAGE D'ERREUR
  // =====================================

  String lireErreur(http.Response response) {
    try {
      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is Map && resultat['erreur'] is String) {
        return resultat['erreur'] as String;
      }
    } catch (_) {
      // Reponse non JSON
    }

    return 'Erreur serveur : ${response.statusCode}';
  }

  void afficherMessage(String texte, {bool succes = false}) {
    if (!mounted || !sessionValide) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: TexteTraduit(texte),
        backgroundColor: succes ? Colors.green : Colors.redAccent,
      ),
    );
  }

  // =====================================
  // GET /profil/vehicule/photo
  // =====================================

  Future<Uint8List?> recupererPhoto() async {
    final token = await recupererToken();

    final response = await http
        .get(
          Uri.parse(adressePhotoVehicule),

          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'image/*',
            'Cache-Control': 'no-cache',
          },
        )
        .timeout(const Duration(seconds: 60));

    if (!sessionValide) {
      throw Exception('Session modifiée');
    }

    // PAS ENCORE DE PHOTO

    if (response.statusCode == 404) {
      return null;
    }

    if (response.statusCode != 200) {
      throw Exception(lireErreur(response));
    }

    final image = response.bodyBytes;

    if (image.length > tailleMaxPhotoVehicule || detecterType(image) == null) {
      throw Exception('Image reçue invalide');
    }

    return image;
  }

  // =====================================
  // CHARGER PHOTO AUTOMATIQUEMENT
  // =====================================

  Future<void> chargerPhoto() async {
    if (!mounted || occupe || !sessionValide) {
      return;
    }

    setState(() {
      chargement = true;
      erreur = null;
    });

    try {
      final image = await recupererPhoto();

      if (!mounted || !sessionValide) return;

      setState(() {
        photo = image;
      });
    } catch (e) {
      if (!mounted || !sessionValide) return;

      setState(() {
        erreur = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // =====================================
  // POST /profil/vehicule/photo
  // =====================================

  Future<void> modifierPhoto() async {
    if (occupe || !sessionValide) return;

    setState(() {
      modificationEnCours = true;
      erreur = null;
    });

    widget.onOccupationChanged(true);

    try {
      // 1. OUVRIR GALERIE

      final fichier = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 75,
        requestFullMetadata: false,
      );

      if (fichier == null) return;

      if (!mounted || !sessionValide) return;

      // 2. VERIFIER TAILLE

      if (await fichier.length() > tailleMaxPhotoVehicule) {
        throw Exception('Photo trop volumineuse : 2 MB maximum');
      }

      final image = await fichier.readAsBytes();

      if (image.length > tailleMaxPhotoVehicule) {
        throw Exception('Photo trop volumineuse');
      }

      // 3. VERIFIER FORMAT

      final type = detecterType(image);

      if (type == null) {
        throw Exception('Formats autorisés : JPEG, PNG et WEBP');
      }

      if (!mounted || !sessionValide) return;

      // 4. RECUPERER TOKEN

      final token = await recupererToken();

      if (!mounted || !sessionValide) return;

      // 5. ENVOYER AU BACKEND DART

      final response = await http
          .post(
            Uri.parse(adressePhotoVehicule),

            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': type,
              'Accept': 'application/json',
            },

            body: image,
          )
          .timeout(const Duration(seconds: 90));

      if (!mounted || !sessionValide) return;

      if (response.statusCode != 201) {
        throw Exception(lireErreur(response));
      }

      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is! Map<String, dynamic> ||
          resultat['uid'] != widget.uid ||
          resultat['photoVehiculePath'] is! String) {
        throw Exception('Enregistrement non confirmé');
      }

      // 6. RECUPERER PHOTO DEPUIS SUPABASE

      final nouvellePhoto = await recupererPhoto();

      if (!mounted || !sessionValide) return;

      if (nouvellePhoto == null) {
        throw Exception('Photo enregistrée mais indisponible');
      }

      setState(() {
        photo = nouvellePhoto;
      });

      afficherMessage('Photo du véhicule enregistrée', succes: true);
    } catch (e) {
      if (!mounted || !sessionValide) return;

      final texte = e.toString().replaceFirst('Exception: ', '');

      setState(() {
        erreur = texte;
      });

      afficherMessage(texte);
    } finally {
      if (mounted) {
        setState(() {
          modificationEnCours = false;
        });

        widget.onOccupationChanged(false);
      }
    }
  }

  // =====================================
  // IMAGE PAR DEFAUT
  // =====================================

  Widget imageParDefaut() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,

      children: [
        Icon(Icons.add_a_photo_outlined, color: jaunePrincipal, size: 50),

        SizedBox(height: 15),

        TexteTraduit(
          'Ajouter une photo du véhicule',

          style: TextStyle(color: texteBlanc, fontWeight: FontWeight.bold),
        ),

        SizedBox(height: 8),

        TexteTraduit(
          'JPEG, PNG, WEBP — Maximum 2 MB',

          style: TextStyle(color: texteGris, fontSize: 12),
        ),
      ],
    );
  }

  // =====================================
  // INTERFACE GRAPHIQUE
  // =====================================

  @override
  Widget build(BuildContext context) {
    final image = sessionValide ? photo : null;

    return Container(
      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        color: carteNoire,
        borderRadius: BorderRadius.circular(20),
      ),

      child: Column(
        children: [
          const Align(
            alignment: Alignment.centerLeft,

            child: TexteTraduit(
              'Photo du véhicule',

              style: TextStyle(
                color: texteBlanc,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(height: 15),

          GestureDetector(
            onTap: occupe || !sessionValide ? null : modifierPhoto,

            child: Container(
              width: double.infinity,
              height: 210,

              decoration: BoxDecoration(
                color: fondNoir,

                borderRadius: BorderRadius.circular(15),

                border: Border.all(color: jaunePrincipal.withAlpha(100)),
              ),

              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),

                child: chargement
                    ? const Center(
                        child: CircularProgressIndicator(color: jaunePrincipal),
                      )
                    : image == null
                    ? imageParDefaut()
                    : Image.memory(
                        image,
                        fit: BoxFit.cover,
                        cacheWidth: 1000,

                        errorBuilder: (context, error, stackTrace) {
                          return imageParDefaut();
                        },
                      ),
              ),
            ),
          ),

          const SizedBox(height: 15),

          if (modificationEnCours)
            const LinearProgressIndicator(color: jaunePrincipal)
          else
            SizedBox(
              width: double.infinity,

              child: OutlinedButton.icon(
                onPressed: occupe || !sessionValide ? null : modifierPhoto,

                icon: const Icon(
                  Icons.photo_library_outlined,
                  color: jaunePrincipal,
                ),

                label: TexteTraduit(
                  photo == null
                      ? 'Choisir depuis la galerie'
                      : 'Modifier la photo',

                  style: const TextStyle(color: jaunePrincipal),
                ),

                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: jaunePrincipal),
                ),
              ),
            ),

          if (erreur != null) ...[
            const SizedBox(height: 12),

            TexteTraduit(
              erreur!,

              textAlign: TextAlign.center,

              style: const TextStyle(color: Colors.redAccent),
            ),

            TextButton(
              onPressed: occupe ? null : chargerPhoto,

              child: const TexteTraduit(
                'Actualiser la photo',

                style: TextStyle(color: jaunePrincipal),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

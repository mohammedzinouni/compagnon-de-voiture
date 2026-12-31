import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'main.dart';

const adressePhotoProfil = '${fiftyFiftyApiUrl}/profil/photo';

const tailleMaxImage = 2000000;

// =====================================
// WIDGET PHOTO DE PROFIL
// =====================================

class PhotoProfil extends StatelessWidget {
  final String initiale;

  const PhotoProfil({super.key, required this.initiale});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),

      initialData: FirebaseAuth.instance.currentUser,

      builder: (context, snapshot) {
        final utilisateur = snapshot.data;

        if (utilisateur == null) {
          return const CircleAvatar(
            radius: 45,
            backgroundColor: jaunePrincipal,
            child: Icon(Icons.person, color: Colors.black, size: 40),
          );
        }

        return PhotoCompte(
          key: ValueKey(utilisateur.uid),
          uid: utilisateur.uid,
          initiale: initiale,
        );
      },
    );
  }
}

// =====================================
// PHOTO DU COMPTE CONNECTE
// =====================================

class PhotoCompte extends StatefulWidget {
  final String uid;
  final String initiale;

  const PhotoCompte({super.key, required this.uid, required this.initiale});

  @override
  State<PhotoCompte> createState() => _PhotoCompteState();
}

class _PhotoCompteState extends State<PhotoCompte> {
  Uint8List? photo;

  bool chargement = false;
  bool modificationEnCours = false;

  String? erreur;

  final ImagePicker picker = ImagePicker();

  // =====================================
  // CHARGEMENT AUTOMATIQUE
  // =====================================

  @override
  void initState() {
    super.initState();

    chargerPhoto();
  }

  // =====================================
  // VERIFIER SESSION
  // =====================================

  bool get sessionValide =>
      FirebaseAuth.instance.currentUser?.uid == widget.uid;

  // =====================================
  // RECUPERER TOKEN FIREBASE
  // =====================================

  Future<String> recupererToken() async {
    final utilisateur = FirebaseAuth.instance.currentUser;

    if (utilisateur == null || utilisateur.uid != widget.uid) {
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
  // AFFICHER MESSAGE
  // =====================================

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
  // DETECTER FORMAT DE L'IMAGE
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
  // LIRE MESSAGE ERREUR SERVEUR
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

  // =====================================
  // GET /profil/photo
  // =====================================

  Future<Uint8List?> recupererPhoto() async {
    final token = await recupererToken();

    final response = await http
        .get(
          Uri.parse(adressePhotoProfil),

          headers: {'Authorization': 'Bearer $token', 'Accept': 'image/*'},
        )
        .timeout(const Duration(seconds: 60));

    if (!sessionValide) {
      throw Exception('Session modifiée');
    }

    // UTILISATEUR SANS PHOTO

    if (response.statusCode == 404) {
      return null;
    }

    if (response.statusCode != 200) {
      throw Exception(lireErreur(response));
    }

    final image = response.bodyBytes;

    if (image.length > tailleMaxImage || detecterType(image) == null) {
      throw Exception('Image reçue invalide');
    }

    return image;
  }

  Future<void> chargerPhoto() async {
    if (!mounted || chargement || modificationEnCours) {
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
  // CHOISIR UNE PHOTO
  // =====================================

  Future<void> modifierPhoto() async {
    if (modificationEnCours || chargement || !sessionValide) {
      return;
    }

    setState(() {
      modificationEnCours = true;
      erreur = null;
    });

    try {
      // 1. OUVRIR GALERIE

      final fichier = await picker.pickImage(
        source: ImageSource.gallery,

        maxWidth: 1024,
        maxHeight: 1024,

        imageQuality: 75,
        requestFullMetadata: false,
      );

      // UTILISATEUR A ANNULE

      if (fichier == null) return;

      if (!mounted || !sessionValide) return;

      // 2. VERIFIER TAILLE

      if (await fichier.length() > tailleMaxImage) {
        throw Exception('La photo doit faire moins de 2 MB');
      }

      final image = await fichier.readAsBytes();

      if (image.length > tailleMaxImage) {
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

      // 5. ENVOYER IMAGE AU SERVEUR DART

      final response = await http
          .post(
            Uri.parse(adressePhotoProfil),

            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': type,
              'Accept': 'application/json',
            },

            body: image,
          )
          .timeout(const Duration(seconds: 90));

      if (!mounted || !sessionValide) return;

      // 6. VERIFIER RESULTAT

      if (response.statusCode != 201) {
        throw Exception(lireErreur(response));
      }

      final resultat = jsonDecode(utf8.decode(response.bodyBytes));

      if (resultat is! Map<String, dynamic> ||
          resultat['uid'] != widget.uid ||
          resultat['photoProfilPath'] is! String) {
        throw Exception('Enregistrement non confirmé');
      }

      // 7. RECUPERER LA PHOTO ENREGISTREE

      final nouvellePhoto = await recupererPhoto();

      if (!mounted || !sessionValide) return;

      if (nouvellePhoto == null) {
        throw Exception('Photo enregistrée mais indisponible');
      }

      setState(() {
        photo = nouvellePhoto;
      });

      afficherMessage('Photo de profil enregistrée', succes: true);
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
      }
    }
  }

  // =====================================
  // AVATAR PAR DEFAUT
  // =====================================

  Widget avatarInitiale() {
    return Center(
      child: Text(
        widget.initiale,

        style: const TextStyle(
          color: Colors.black,
          fontSize: 38,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // =====================================
  // INTERFACE GRAPHIQUE
  // =====================================

  @override
  Widget build(BuildContext context) {
    final image = sessionValide ? photo : null;

    final occupe = chargement || modificationEnCours;

    return Column(
      mainAxisSize: MainAxisSize.min,

      children: [
        // PHOTO + ICONE CAMERA

        Stack(
          clipBehavior: Clip.none,

          children: [
            Container(
              width: 100,
              height: 100,

              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: jaunePrincipal,

                border: Border.all(color: jaunePrincipal, width: 2),
              ),

              child: ClipOval(
                child: image == null
                    ? avatarInitiale()
                    : Image.memory(
                        image,
                        fit: BoxFit.cover,
                        cacheWidth: 400,

                        errorBuilder: (context, error, stackTrace) {
                          return avatarInitiale();
                        },
                      ),
              ),
            ),

            // BOUTON CAMERA
            Positioned(
              right: -4,
              bottom: -4,

              child: Material(
                color: carteNoire,
                shape: const CircleBorder(),

                child: IconButton(
                  onPressed: occupe || !sessionValide ? null : modifierPhoto,

                  icon: const Icon(
                    Icons.camera_alt_outlined,
                    color: jaunePrincipal,
                    size: 22,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (occupe)
          const SizedBox(
            width: 24,
            height: 24,

            child: CircularProgressIndicator(
              color: jaunePrincipal,
              strokeWidth: 2,
            ),
          )
        else
          TextButton(
            onPressed: sessionValide ? modifierPhoto : null,

            child: const TexteTraduit(
              'Modifier ma photo',

              style: TextStyle(
                color: jaunePrincipal,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

        if (erreur != null) ...[
          TexteTraduit(
            erreur!,

            textAlign: TextAlign.center,

            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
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
    );
  }
}

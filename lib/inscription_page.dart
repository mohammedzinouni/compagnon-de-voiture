import 'configuration_api.dart' show fiftyFiftyApiUrl;

import 'textes_traduits.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'main.dart';
import 'conducteur_page.dart';
import 'accueil_page.dart';

class InscriptionPage extends StatefulWidget {
  const InscriptionPage({super.key});

  @override
  State<InscriptionPage> createState() => _InscriptionPageState();
}

class _InscriptionPageState extends State<InscriptionPage> {
  final nom = TextEditingController();
  final email = TextEditingController();
  final telephone = TextEditingController();
  final password = TextEditingController();

  bool conditions = false;
  bool cacher = true;
  bool chargement = false;
  User? compteEnAttente;

  @override
  void dispose() {
    nom.dispose();
    email.dispose();
    telephone.dispose();
    password.dispose();
    super.dispose();
  }

  // ENREGISTRER LE PROFIL VIA LE SERVEUR DART
  Future<void> enregistrerProfil(
    User utilisateur,
    String nomComplet,
    String numeroTelephone,
  ) async {
    final token = await utilisateur.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Token introuvable');
    }

    final response = await http
        .post(
          Uri.parse('${fiftyFiftyApiUrl}/utilisateurs'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'nom': nomComplet, 'telephone': numeroTelephone}),
        )
        .timeout(const Duration(seconds: 20));

    // Le serveur cree le document avec le UID verifie.
    if (response.statusCode == 201) {
      final resultat = jsonDecode(response.body);
      if (resultat is Map && resultat['uid'] == utilisateur.uid) {
        return;
      }
      throw Exception('Identite non confirmee');
    }

    // Une tentative precedente a pu creer le profil sans reponse.
    if (response.statusCode == 409) {
      final resultat = jsonDecode(response.body);
      if (resultat is Map && resultat['erreur'] == 'Ce profil existe deja') {
        return;
      }
    }

    throw Exception('Erreur serveur : ${response.statusCode}');
  }

  // CREATION DU COMPTE AVEC FIREBASE ET FIRESTORE
  Future<void> creerCompte() async {
    if (chargement) return;

    if (nom.text.trim().isEmpty ||
        email.text.trim().isEmpty ||
        telephone.text.trim().isEmpty ||
        password.text.isEmpty) {
      message('Remplissez tous les champs');
      return;
    }

    if (nom.text.trim().length > 100) {
      message('Nom trop long : maximum 100 caractères');
      return;
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.text.trim())) {
      message('Email invalide');
      return;
    }

    if (!RegExp(r'^[67]\d{8}$').hasMatch(telephone.text.trim())) {
      message('Téléphone invalide : 9 chiffres après +212');
      return;
    }

    if (password.text.length < 6) {
      message('Minimum 6 caractères pour le mot de passe');
      return;
    }

    if (!conditions) {
      message('Acceptez les conditions');
      return;
    }

    final nomComplet = nom.text.trim();
    final adresseEmail = email.text.trim();
    final numeroTelephone = '+212${telephone.text.trim()}';
    final motDePasse = password.text;

    setState(() {
      chargement = true;
    });

    try {
      // 1. Creer le compte Firebase une seule fois.
      User? utilisateur = compteEnAttente;

      if (utilisateur == null) {
        final resultat = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: adresseEmail,
              password: motDePasse,
            );

        utilisateur = resultat.user;
        if (utilisateur == null) {
          throw Exception('Utilisateur introuvable');
        }
        compteEnAttente = utilisateur;
      }

      // 2. Verifier que la session correspond au compte cree.
      if (FirebaseAuth.instance.currentUser?.uid != utilisateur.uid ||
          utilisateur.email?.toLowerCase() != adresseEmail.toLowerCase()) {
        throw Exception('Session ou email incorrect');
      }

      // 3. Enregistrer le nom dans Firebase Authentication.
      await utilisateur.updateDisplayName(nomComplet);

      // 4. Envoyer nom et telephone au serveur Dart.
      await enregistrerProfil(utilisateur, nomComplet, numeroTelephone);

      compteEnAttente = null;
      if (!mounted) return;

      // 5. Ouvrir Accueil seulement apres confirmation du serveur.
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AccueilPage()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'email-already-in-use') {
        message('Cette adresse email est déjà utilisée');
      } else if (e.code == 'weak-password') {
        message('Le mot de passe est trop faible');
      } else if (e.code == 'invalid-email') {
        message('Adresse email invalide');
      } else if (e.code == 'network-request-failed') {
        message('Vérifiez votre connexion Internet');
      } else if (e.code == 'operation-not-allowed') {
        message('La méthode Email/Password est désactivée');
      } else {
        message('Erreur Firebase : ${e.code}');
      }
    } catch (e) {
      if (!mounted) return;

      if (compteEnAttente != null) {
        message('Compte créé. Vérifiez le serveur puis réessayez.');
      } else {
        message('Une erreur est survenue');
      }
    } finally {
      if (mounted) {
        setState(() {
          chargement = false;
        });
      }
    }
  }

  // AFFICHER UN MESSAGE
  void message(String texte) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: TexteTraduit(texte)));
  }

  // CHAMPS D'INSCRIPTION
  Widget champInscription(
    String titre,
    IconData icone,
    TextEditingController controller, {
    bool motDePasse = false,
    String? prefixe,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        enabled: !chargement && compteEnAttente == null,
        obscureText: motDePasse && cacher,
        style: const TextStyle(color: texteBlanc),
        decoration: InputDecoration(
          hint: TexteTraduit(titre),
          prefixIcon: Icon(icone, color: jaunePrincipal),
          prefixText: prefixe,
          prefixStyle: const TextStyle(color: texteBlanc),
          suffixIcon: motDePasse
              ? IconButton(
                  onPressed: () {
                    setState(() {
                      cacher = !cacher;
                    });
                  },
                  icon: Icon(
                    cacher
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: texteGris,
                  ),
                )
              : null,
          filled: true,
          fillColor: carteNoire,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fondNoir,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(27),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                onPressed: chargement ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.chevron_left),
              ),

              const SizedBox(height: 18),

              const TexteTraduit(
                'Créer un compte',
                style: TextStyle(
                  color: texteBlanc,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const TexteTraduit(
                'Rejoignez FiftyFifty en quelques secondes.',
                style: TextStyle(color: texteGris),
              ),

              const SizedBox(height: 20),

              Container(
                height: 48,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: carteNoire,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: jaunePrincipal,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const TexteTraduit(
                          'Passager',
                          style: TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    Expanded(
                      child: TextButton(
                        onPressed: chargement || compteEnAttente != null
                            ? null
                            : () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const ConducteurPage(),
                                  ),
                                );
                              },
                        child: const TexteTraduit(
                          'Conducteur',
                          style: TextStyle(color: texteBlanc),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              champInscription('Nom complet', Icons.person_outline, nom),

              champInscription('Email', Icons.mail_outline, email),

              champInscription(
                '612345678',
                Icons.phone_outlined,
                telephone,
                prefixe: '+212 ',
              ),

              champInscription(
                'Mot de passe',
                Icons.lock_outline,
                password,
                motDePasse: true,
              ),

              Row(
                children: [
                  Checkbox(
                    value: conditions,
                    activeColor: jaunePrincipal,
                    onChanged: chargement || compteEnAttente != null
                        ? null
                        : (v) {
                            setState(() {
                              conditions = v ?? false;
                            });
                          },
                  ),

                  const Expanded(
                    child: TexteTraduit(
                      "J'accepte les conditions d'utilisation\n"
                      'et la politique de confidentialité.',
                      style: TextStyle(color: texteGris, fontSize: 12),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: chargement ? null : creerCompte,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: jaunePrincipal,
                    foregroundColor: Colors.black,
                  ),
                  child: chargement
                      ? const SizedBox(
                          height: 25,
                          width: 25,
                          child: CircularProgressIndicator(
                            color: jaunePrincipal,
                            strokeWidth: 3,
                          ),
                        )
                      : TexteTraduit(
                          compteEnAttente == null
                              ? 'Créer mon compte'
                              : 'Réessayer l’enregistrement',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),

              const SizedBox(height: 35),

              Center(
                child: TextButton(
                  onPressed: chargement ? null : () => Navigator.pop(context),
                  child: const TexteTraduit(
                    'Déjà un compte ? Se connecter',
                    style: TextStyle(color: jaunePrincipal),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'carte_trajet_page.dart';
import 'point_itineraire.dart';

void ouvrirCarteItineraire(
  BuildContext context,
  List<PointItineraire> points, {
  required bool moto,
}) {
  if (points.length < 2) return;
  Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => CarteTrajetPage(
        lectureSeule: true,
        departInitial: points.first.position,
        destinationInitiale: points.last.position,
        villeDepartInitiale: points.first.nom,
        villeDestinationInitiale: points.last.nom,
        etapes: points.sublist(1, points.length - 1),
        pourMoto: moto,
      ),
    ),
  );
}

class EtapesTrajet extends StatelessWidget {
  final List<PointItineraire> etapes;
  final ValueChanged<List<PointItineraire>> onChange;
  final bool moto;
  final bool actif;

  const EtapesTrajet({
    super.key,
    required this.etapes,
    required this.onChange,
    required this.moto,
    required this.actif,
  });

  Future<void> choisirEtape(BuildContext context, {int? index}) async {
    final actuelle = index == null ? null : etapes[index];
    final selection = await Navigator.of(context).push<SelectionCarteTrajet>(
      MaterialPageRoute(
        builder: (_) => CarteTrajetPage(
          selectionEtape: true,
          departInitial: actuelle?.position,
          villeDepartInitiale: actuelle?.nom,
          quartiers: moto,
        ),
      ),
    );
    final position = selection?.depart;
    if (!context.mounted || selection == null || position == null) return;
    if (actuelle != null && !selection.departModifie) return;
    final nomDetecte = selection.villeDepartEnregistrable;
    final nom = nomDetecte ?? await demanderNom(context);
    if (!context.mounted || nom == null) return;

    final nouvellesEtapes = [...etapes];
    final etape = PointItineraire(nom, position);
    if (index == null) {
      nouvellesEtapes.add(etape);
    } else {
      nouvellesEtapes[index] = etape;
    }
    onChange(nouvellesEtapes);
  }

  Future<String?> demanderNom(BuildContext context) {
    final formulaire = GlobalKey<FormState>();
    String nom = '';
    return showDialog<String>(
      context: context,
      builder: (dialogue) => AlertDialog(
        title: Text(moto ? 'Nom du quartier' : 'Nom de l’étape'),
        content: Form(
          key: formulaire,
          child: TextFormField(
            autofocus: true,
            maxLength: 150,
            onChanged: (valeur) => nom = valeur.trim(),
            validator: (_) => nom.isEmpty ? 'Indiquez le nom du lieu' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogue),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              if (formulaire.currentState!.validate()) {
                Navigator.pop(dialogue, nom);
              }
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  void remonter(int index) {
    final ordre = [...etapes];
    final etape = ordre.removeAt(index);
    ordre.insert(index - 1, etape);
    onChange(ordre);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, etape) in etapes.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(child: Text('${index + 1}')),
            title: Text(etape.nom, style: const TextStyle(color: Colors.white)),
            onTap: actif ? () => choisirEtape(context, index: index) : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Remonter l’étape',
                  onPressed: actif && index > 0 ? () => remonter(index) : null,
                  icon: const Icon(Icons.arrow_upward, color: Colors.white),
                ),
                IconButton(
                  tooltip: 'Supprimer l’étape',
                  onPressed: actif
                      ? () => onChange([...etapes]..removeAt(index))
                      : null,
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),
        TextButton.icon(
          onPressed: actif && etapes.length < PointItineraire.maximumEtapes
              ? () => choisirEtape(context)
              : null,
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Ajouter un point de passage'),
        ),
      ],
    );
  }
}

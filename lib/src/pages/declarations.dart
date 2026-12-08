import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../ui.dart';
import 'resultat.dart';

class ListeDeclarations extends StatelessWidget {
  const ListeDeclarations({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => Chargement<List<Json>>(
        session: session,
        charger: session.api.declarations,
        contenu: (_, l) => l.isEmpty
            ? [const Vide(Icons.description_outlined, 'Aucune déclaration', 'Vos déclarations apparaîtront ici.')]
            : [for (final d in l) TuileDeclaration(session: session, d: d)],
      );
}

class TuileDeclaration extends StatelessWidget {
  const TuileDeclaration({super.key, required this.session, required this.d});
  final Session session;
  final Json d;

  @override
  Widget build(BuildContext context) {
    final e = Etat.declaration(d);
    return Feuillet(
      periode: '${d['periode']}',
      souche: e.fond,
      encre: e.couleur,
      onTap: () => ouvrir(context, PageResultat(session: session, id: d['id'] as int, periode: '${d['periode']}')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(cdf(d['ca_declare']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const Text('Chiffre d\'affaires déclaré', style: TextStyle(color: C.doux, fontSize: 14)),
        const SizedBox(height: 8),
        Pastille(e),
      ]),
    );
  }
}

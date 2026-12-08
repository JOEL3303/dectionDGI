import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../ui.dart';
import 'resultat.dart';

class ListeAlarmes extends StatelessWidget {
  const ListeAlarmes({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => Chargement<List<Json>>(
        session: session,
        charger: session.api.alarmes,
        contenu: (_, l) => l.isEmpty
            ? [const Vide(Icons.verified_user_outlined, 'Aucune alarme', 'Vous n\'avez aucun contrôle en cours.')]
            : [
                for (final a in l)
                  Feuillet(
                    periode: '${a['periode']}',
                    souche: Etat.alarme(a['statut']).fond,
                    encre: Etat.alarme(a['statut']).couleur,
                    onTap: () => ouvrir(context, PageAlarme(session: session, id: a['id'] as int)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a['origine'] == 'PAIEMENT' ? 'Paiement contrôlé' : 'Déclaration contrôlée',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('Alarme n° ${a['id']}, ${dateLisible(a['created_at'])}', style: const TextStyle(color: C.doux, fontSize: 14)),
                      const SizedBox(height: 8),
                      Pastille(Etat.alarme(a['statut'])),
                    ]),
                  ),
              ],
      );
}

class PageAlarme extends StatelessWidget {
  const PageAlarme({super.key, required this.session, required this.id});
  final Session session;
  final int id;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Alarme n° $id')),
        body: Chargement<Json>(session: session, charger: () => session.api.alarme(id), contenu: _contenu),
      );

  List<Widget> _contenu(BuildContext context, Json a) {
    final close = a['statut'] == 'FRAUDE_CONFIRMEE' || a['statut'] == 'CLASSEE';
    final e = Etat.alarme(a['statut']);
    final echanges = (a['commentaires'] as List).cast<Json>();
    final decl = a['declaration_id'];
    final controle = (a['paiement'] as Map?)?['controle'] as Map?;
    return [
      Encart(
          '${a['origine'] == 'PAIEMENT' ? 'Paiement' : 'Déclaration'} de ${periodeLisible(a['periode']).toLowerCase()}, alarme ouverte le ${dateLisible(a['created_at'])}.',
          titre: e.libelle,
          couleur: e.couleur,
          fond: e.fond,
          icone: e.icone),
      if (a['sdc_bloque'] == true)
        const Encart('Vous ne pouvez plus émettre de factures normalisées.', titre: 'Facturation bloquée', icone: Icons.lock_outline),
      if (decl is int)
        Carte(
          onTap: () => ouvrir(context, PageResultat(session: session, id: decl, periode: '${a['periode']}')),
          child: const Row(children: [
            Icon(Icons.description_outlined),
            SizedBox(width: 14),
            Expanded(child: Text('Voir la déclaration et l\'écart constaté')),
            Icon(Icons.chevron_right)
          ]),
        ),
      if (controle != null)
        Carte(
          child: Column(children: [
            Ligne('TVA collectée sur vos factures', cdf(controle['tva_collectee_sdc'])),
            Ligne('TVA payée', cdf(controle['tva_payee']), fort: true),
          ]),
        ),
      const Titre('Échanges avec la DGI'),
      if (echanges.isEmpty)
        const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text('Aucun échange pour le moment.', style: TextStyle(color: C.doux))),
      for (final c in echanges) _Bulle(c),
      if (close)
        const Padding(padding: EdgeInsets.all(4), child: Text('Cette alarme est clôturée.', style: TextStyle(color: C.doux)))
      else
        _Justification(key: const ValueKey('justification'), session: session, id: id),
    ];
  }
}

class _Bulle extends StatelessWidget {
  const _Bulle(this.c);
  final Json c;

  @override
  Widget build(BuildContext context) {
    final moi = c['role'] == 'CONTRIBUABLE';
    return Padding(
      padding: EdgeInsets.only(left: moi ? 32 : 0, right: moi ? 0 : 32),
      child: Carte(
        fond: moi ? C.encrePale : C.papier,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${moi ? 'Vous' : 'DGI'} · ${dateLisible(c['created_at'])}', style: const TextStyle(color: C.doux, fontSize: 13)),
          const SizedBox(height: 4),
          Text('${c['texte']}'),
        ]),
      ),
    );
  }
}

class _Justification extends StatefulWidget {
  const _Justification({super.key, required this.session, required this.id});
  final Session session;
  final int id;

  @override
  State<_Justification> createState() => _JustificationState();
}

class _JustificationState extends State<_Justification> {
  final _texte = TextEditingController();
  bool _occupe = false;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final t = _texte.text.trim();
    if (t.length < 2) return informer(context, 'Écrivez votre justification');
    setState(() => _occupe = true);
    try {
      await widget.session.api.justifier(widget.id, t);
      if (!mounted) return;
      _texte.clear();
      informer(context, 'Justification envoyée');
      widget.session.rafraichir();
    } on ApiException catch (e) {
      if (mounted) informer(context, e.message);
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        TextField(
          controller: _texte,
          enabled: !_occupe,
          minLines: 3,
          maxLines: 8,
          maxLength: 2000,
          decoration: const InputDecoration(labelText: 'Votre justification', alignLabelWithHint: true),
        ),
        const SizedBox(height: 8),
        BoutonAction('Envoyer ma justification', onPressed: _envoyer, occupe: _occupe),
      ]);
}

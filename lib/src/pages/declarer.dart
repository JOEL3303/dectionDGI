import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../ui.dart';
import 'resultat.dart';

class PageDeclarer extends StatelessWidget {
  const PageDeclarer({super.key, required this.session, this.periode});
  final Session session;

  /// Mois proposé d'abord ; le plus récent à déclarer sinon.
  final String? periode;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Déclarer la TVA')),
        body: Chargement<List<String>>(
          session: session,
          charger: () async {
            final faites = {for (final d in await session.api.declarations()) d['periode']};
            return [
              for (final p in moisEcoules(DateTime.now()))
                if (!faites.contains(p)) p
            ];
          },
          contenu: (_, libres) => libres.isEmpty
              ? [const Vide(Icons.task_alt, 'Tout est à jour', 'Les 12 derniers mois sont déjà déclarés.')]
              : [_Formulaire(session: session, periodes: libres, initiale: periode)],
        ),
      );
}

class _Formulaire extends StatefulWidget {
  const _Formulaire({required this.session, required this.periodes, this.initiale});
  final Session session;
  final String? initiale;
  final List<String> periodes;

  @override
  State<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends State<_Formulaire> {
  final _form = GlobalKey<FormState>();
  final _ca = TextEditingController(), _ded = TextEditingController();
  late String _periode = widget.periodes.contains(widget.initiale) ? widget.initiale! : widget.periodes.first;
  bool _occupe = false;
  String? _erreur;

  @override
  void didUpdateWidget(_Formulaire ancien) {
    super.didUpdateWidget(ancien);
    if (!widget.periodes.contains(_periode)) _periode = widget.periodes.first;
  }

  @override
  void dispose() {
    _ca.dispose();
    _ded.dispose();
    super.dispose();
  }

  Future<void> _choisirPeriode() async {
    final p = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final p in widget.periodes)
            ListTile(
                title: Text(periodeLisible(p)),
                subtitle: Text('Échéance : ${echeance(p)}'),
                trailing: p == _periode ? const Icon(Icons.check, color: C.encreVive) : null,
                onTap: () => Navigator.of(c).pop(p)),
        ]),
      ),
    );
    if (p != null && mounted) setState(() => _periode = p);
  }

  Future<void> _soumettre() async {
    if (_occupe || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final periode = _periode, ca = lireMontant(_ca.text)!, ded = lireMontant(_ded.text)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        title: const Text('Confirmer la déclaration ?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Ligne('Période', periodeLisible(periode)),
            Ligne('CA hors taxe', cdf(ca)),
            Ligne('TVA déductible', cdf(ded)),
            const SizedBox(height: 12),
            const Text('Elle sera comparée à vos factures normalisées et ne pourra plus être modifiée.'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Corriger')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Déclarer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _occupe = true;
      _erreur = null;
    });
    final s = widget.session;
    int? id;
    try {
      id = await s.api.declarer(periode: periode, caHt: ca, tvaDeductible: ded);
    } on ApiException catch (e) {
      var msg = e.message;
      if (e.statut == 0 || e.statut >= 500) {
        // Réponse perdue : la déclaration a pu être enregistrée malgré tout. On vérifie avant d'inviter à recommencer.
        try {
          final l = await s.api.declarations(periode: periode);
          if (l.isNotEmpty) id = l.first['id'] as int;
        } on ApiException {
          msg = '${e.message}\nVérifiez « Mes déclarations » avant de recommencer.';
        }
      }
      if (id == null && mounted) setState(() => _erreur = msg);
    }
    if (!mounted) return;
    setState(() => _occupe = false);
    final recu = id;
    if (recu == null) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => PageResultat(session: s, id: recu, periode: periode)));
  }

  String? _requis(String? v) => lireMontant(v ?? '') == null ? 'Montant requis (0 si aucun)' : null;

  @override
  Widget build(BuildContext context) {
    final ca = lireMontant(_ca.text) ?? 0, ded = lireMontant(_ded.text) ?? 0;
    final collectee = ca * tauxTva, solde = collectee - ded;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_erreur != null) Encart(_erreur!),
        InkWell(
          onTap: _occupe ? null : _choisirPeriode,
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Période', prefixIcon: Icon(Icons.calendar_month), suffixIcon: Icon(Icons.arrow_drop_down)),
            child: Text(periodeLisible(_periode), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _ca,
          enabled: !_occupe,
          keyboardType: TextInputType.number,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          inputFormatters: [FormatMontant()],
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          validator: (v) => (lireMontant(v ?? '') ?? 0) <= 0 ? 'Le chiffre d\'affaires doit être supérieur à zéro' : null,
          decoration: const InputDecoration(
              labelText: 'Chiffre d\'affaires hors taxe',
              suffixText: 'CDF',
              contentPadding: EdgeInsets.fromLTRB(14, 20, 14, 18),
              helperText: 'Total des ventes du mois'),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _ded,
          enabled: !_occupe,
          keyboardType: TextInputType.number,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          inputFormatters: [FormatMontant()],
          onChanged: (_) => setState(() {}),
          validator: _requis,
          decoration: const InputDecoration(
              labelText: 'TVA déductible',
              suffixText: 'CDF',
              contentPadding: EdgeInsets.fromLTRB(14, 20, 14, 18),
              helperText: 'TVA payée sur vos achats et importations'),
        ),
        const SizedBox(height: 20),
        Ticket(
          child: Column(children: [
            Ligne('TVA collectée (16 %)', cdf(collectee)),
            Ligne('TVA déductible', ded == 0 ? cdf(0) : '− ${cdf(ded)}'),
            const Pointille(),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: Text(solde < 0 ? 'Crédit de TVA' : 'À payer', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              Expanded(
                flex: 3,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(cdf(solde.abs()), style: const TextStyle(fontSize: 28, height: 1.1, letterSpacing: -.4, fontWeight: FontWeight.w800))),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 20),
        BoutonAction('Déclarer', onPressed: _soumettre, occupe: _occupe),
      ]),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../ui.dart';
import 'alarmes.dart';

/// Suit l'analyse d'une déclaration par le système de détection puis en affiche le résultat.
class PageResultat extends StatefulWidget {
  const PageResultat({super.key, required this.session, required this.id, required this.periode});
  final Session session;
  final int id;
  final String periode;

  @override
  State<PageResultat> createState() => _PageResultatState();
}

class _PageResultatState extends State<PageResultat> {
  Json? _r;
  String? _erreur;
  bool _long = false, _actif = false;

  @override
  void initState() {
    super.initState();
    _suivre();
  }

  /// Interroge le résultat jusqu'à la fin de l'analyse (au plus une minute environ).
  Future<void> _suivre() async {
    if (_actif) return;
    _actif = true;
    setState(() {
      _erreur = null;
      _long = false;
    });
    var attendu = false;
    try {
      for (var i = 0; i < 60; i++) {
        final r = await widget.session.api.resultat(widget.id);
        if (!mounted) return;
        if (r['statut_traitement'] != 'EN_ATTENTE') {
          setState(() => _r = r);
          if (attendu) _actualiser();
          return;
        }
        attendu = true;
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!mounted) return;
      }
      setState(() => _long = true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      _actif = false;
    }
  }

  void _actualiser() {
    widget.session.rafraichir();
    unawaited(widget.session.compterNonLues());
  }

  @override
  void dispose() {
    // au retour, les listes doivent montrer la nouvelle déclaration
    final s = widget.session;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (s.utilisateur != null) s.rafraichir();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(periodeLisible(widget.periode))),
        body: ListView(padding: const EdgeInsets.all(16), children: _contenu()),
      );

  List<Widget> _contenu() {
    if (_erreur != null || _long) {
      return [
        Encart(_erreur ?? 'Votre déclaration est bien enregistrée. Son analyse prend plus de temps que prévu.',
            couleur: _long ? C.ambre : C.rouge, fond: _long ? C.jaune : C.rose, icone: _long ? Icons.hourglass_top : Icons.cloud_off),
        OutlinedButton.icon(onPressed: _suivre, icon: const Icon(Icons.refresh), label: const Text('Actualiser')),
      ];
    }
    final r = _r;
    if (r == null) {
      return const [
        SizedBox(height: 80),
        Center(child: CircularProgressIndicator()),
        SizedBox(height: 24),
        Text('Analyse en cours…', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text('Rapprochement avec vos factures normalisées', textAlign: TextAlign.center, style: TextStyle(color: C.doux)),
      ];
    }
    if (r['statut_traitement'] == 'ERREUR') {
      return [Encart('${r['erreur'] ?? 'Erreur de traitement'}\n\nContactez votre centre des impôts.', titre: 'Analyse impossible')];
    }
    final e = Etat.declaration(r), p = r['rapprochement'] as Json;
    final ecartCa = p['parity_violation'] == true;
    final due = p['tva_due_sdc'] as num, ecart = p['ecart_tva'] as num;
    final rouge = due > 0 && ecart / due > 0.02;
    final alarme = r['alerte_id'];
    return [
      Ticket(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 10),
          Center(child: Tampon(e)),
          const SizedBox(height: 26),
          Text(
              switch (r['action_systeme']) {
                'VALIDATION_AUTOMATIQUE' => 'Votre déclaration correspond à vos factures. Vous n\'avez rien à faire.',
                'VERIFICATION_SUR_PIECES' => 'Votre déclaration présente des incohérences. Un inspecteur va la vérifier sur pièces.',
                _ when ecartCa => 'Vous avez déclaré moins que vos factures. Un contrôle est ouvert.',
                _ => 'Votre déclaration présente un écart important. Un contrôle est ouvert.',
              },
              style: const TextStyle(fontSize: 17, height: 1.4)),
          const SizedBox(height: 22),
          const Text('Chiffre d\'affaires', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Comparaison(facture: p['ca_sdc'] as num, declare: p['ca_declare'] as num, alerte: ecartCa),
          const Pointille(),
          Ligne('TVA de vos ${p['nb_factures']} factures', cdf(p['tva_collectee_sdc'])),
          Ligne('TVA déductible', '− ${cdf(p['tva_deductible'])}'),
          Ligne('TVA due', cdf(due), fort: true),
          Ligne('TVA déclarée', cdf(p['tva_payee'])),
          const Pointille(),
          Ligne('Il manque', cdf(ecart), fort: true, couleur: rouge ? C.rouge : null),
        ]),
      ),
      const SizedBox(height: 16),
      if (alarme is int) ...[
        FilledButton(
          onPressed: () => ouvrir(context, PageAlarme(session: widget.session, id: alarme)),
          child: const Text('Me justifier'),
        ),
        const SizedBox(height: 16),
      ],
      if (r['sdc_bloque'] == true)
        const Encart('Vous ne pouvez plus émettre de factures normalisées.', titre: 'Facturation bloquée', icone: Icons.lock_outline),
    ];
  }
}

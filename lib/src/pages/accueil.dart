import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../ui.dart';
import 'alarmes.dart';
import 'declarer.dart';
import 'declarations.dart';
import 'mot_de_passe.dart';
import 'notifications.dart';
import 'resultat.dart';

class PageAccueil extends StatefulWidget {
  const PageAccueil({super.key, required this.session});
  final Session session;

  @override
  State<PageAccueil> createState() => _PageAccueilState();
}

class _PageAccueilState extends State<PageAccueil> with WidgetsBindingObserver {
  static const _titres = ['Accueil', 'Mes déclarations', 'Mes alarmes', 'Messages'];
  int _onglet = 0;
  Timer? _minuteur;

  Session get s => widget.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _minuteur = Timer.periodic(const Duration(seconds: 60), (_) {
      final e = WidgetsBinding.instance.lifecycleState;
      if (e == null || e == AppLifecycleState.resumed) s.compterNonLues();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      s.compterNonLues();
      s.rafraichir();
    }
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _declarer([String? periode]) => ouvrir(context, PageDeclarer(session: s, periode: periode));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(_onglet == 0 ? '${s.utilisateur?['nom'] ?? ''}' : _titres[_onglet]),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.account_circle_outlined),
              tooltip: 'Mon compte',
              onSelected: (v) => v == 'mdp' ? ouvrir(context, PageMotDePasse(session: s)) : s.deconnecter(),
              itemBuilder: (_) => [
                PopupMenuItem(enabled: false, child: Text('${s.utilisateur?['nom'] ?? ''}\n${s.nif}')),
                const PopupMenuItem(value: 'mdp', child: Text('Changer le mot de passe')),
                const PopupMenuItem(value: 'fin', child: Text('Se déconnecter')),
              ],
            ),
          ],
        ),
        floatingActionButton:
            _onglet == 1 ? FloatingActionButton.extended(onPressed: _declarer, icon: const Icon(Icons.send), label: const Text('Déclarer')) : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _onglet,
          onDestinationSelected: (i) => setState(() => _onglet = i),
          destinations: [
            const NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Accueil'),
            const NavigationDestination(icon: Icon(Icons.description_outlined), label: 'Déclarations'),
            const NavigationDestination(icon: Icon(Icons.gpp_maybe_outlined), label: 'Alarmes'),
            NavigationDestination(
                icon: Badge(isLabelVisible: s.nonLues > 0, label: Text('${s.nonLues}'), child: const Icon(Icons.notifications_outlined)), label: 'Messages'),
          ],
        ),
        body: switch (_onglet) {
          0 => _resume(),
          1 => ListeDeclarations(session: s),
          2 => ListeAlarmes(session: s),
          _ => ListeNotifications(session: s),
        },
      );

  Widget _resume() => Chargement<(Json, List<Json>)>(
        key: const ValueKey('resume'),
        session: s,
        charger: () async => (await s.api.entreprise(s.nif), await s.api.declarations()),
        entete: (context, d) {
          final faites = {for (final x in d.$2) x['periode']};
          final aFaire = moisEcoules(DateTime.now()).where((m) => !faites.contains(m)).firstOrNull;
          return _Entete(
            nif: s.nif,
            activite: '${d.$1['secteur']}, ${d.$1['region']}',
            mois: aFaire,
            controle: d.$1['sdc_bloque'] == true,
            onDeclarer: () => _declarer(aFaire),
          );
        },
        contenu: (context, d) {
          final (e, decls) = d;
          final parMois = {for (final x in decls) x['periode'] as String: x};
          return [
            if (e['sdc_bloque'] == true) ...[
              InkWell(
                onTap: () => setState(() => _onglet = 2),
                child: const Encart('Vous ne pouvez plus émettre de factures normalisées. Ouvrez vos alarmes pour vous justifier.',
                    titre: 'Facturation bloquée', icone: Icons.lock_outline),
              ),
            ],
            const Titre('Votre carnet'),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: .88,
              children: [
                for (final m in moisEcoules(DateTime.now()).reversed)
                  _CaseMois(
                    periode: m,
                    declaration: parMois[m],
                    onTap: () {
                      final x = parMois[m];
                      x == null ? _declarer(m) : ouvrir(context, PageResultat(session: s, id: x['id'] as int, periode: m));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Wrap(spacing: 18, runSpacing: 8, children: [
              _Legende(C.menthe, 'Validée'),
              _Legende(C.jaune, 'En vérification'),
              _Legende(C.rose, 'Écart important'),
              _Legende(null, 'À déclarer'),
            ]),
          ];
        },
      );
}

/// Bandeau du haut : ce qu'il y a à faire, et le bouton pour le faire.
class _Entete extends StatelessWidget {
  const _Entete({required this.nif, required this.activite, required this.mois, required this.controle, required this.onDeclarer});
  final String nif, activite;
  final String? mois;
  final bool controle;
  final VoidCallback onDeclarer;

  @override
  Widget build(BuildContext context) {
    final m = mois;
    return ColoredBox(
      color: C.encre,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$nif, $activite', style: const TextStyle(color: C.encrePale, fontSize: 15)),
          const SizedBox(height: 26),
          Text(m == null ? (controle ? 'Contrôle en cours' : 'Vous êtes à jour') : 'Déclarez ${nomMois(m)}',
              style: const TextStyle(color: Colors.white, fontSize: 34, height: 1.05, letterSpacing: -.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(m == null ? 'Les 12 derniers mois sont déclarés.' : 'Échéance : ${echeance(m)}', style: const TextStyle(color: Colors.white, fontSize: 16)),
          if (m != null) ...[
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: C.jaune, foregroundColor: C.texte),
                  onPressed: onDeclarer,
                  child: const Text('Remplir la déclaration')),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Un mois du carnet, dans la couleur de son feuillet ; en pointillé s'il reste à déclarer.
class _CaseMois extends StatelessWidget {
  const _CaseMois({required this.periode, required this.declaration, required this.onTap});
  final String periode;
  final Json? declaration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = declaration;
    final e = d == null ? null : Etat.declaration(d);
    final encre = e?.couleur ?? C.encre;
    return Semantics(
      button: true,
      label: '${periodeLisible(periode)}, ${e?.libelle ?? 'à déclarer'}',
      excludeSemantics: true,
      child: CustomPaint(
        foregroundPainter: e == null ? const _CadreTirets() : null,
        child: Material(
          color: e?.fond ?? Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(moisCourt(periode), style: TextStyle(color: encre, fontSize: 18, height: 1.15, fontWeight: FontWeight.w800))),
                FittedBox(
                    fit: BoxFit.scaleDown, child: Text(periode.substring(0, 4), style: TextStyle(color: encre, fontSize: 13, fontWeight: FontWeight.w500))),
                const Spacer(),
                Align(alignment: Alignment.bottomRight, child: Icon(e?.icone ?? Icons.add, color: encre, size: 22)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _CadreTirets extends CustomPainter {
  const _CadreTirets();

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = C.encre
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & s).deflate(.75), const Radius.circular(6)));
    for (final m in r.computeMetrics()) {
      for (var x = 0.0; x < m.length; x += 9) {
        c.drawPath(m.extractPath(x, x + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_CadreTirets o) => false;
}

class _Legende extends StatelessWidget {
  const _Legende(this.couleur, this.texte);
  final Color? couleur;
  final String texte;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 14,
            height: 14,
            decoration:
                BoxDecoration(color: couleur, borderRadius: BorderRadius.circular(3), border: couleur == null ? Border.all(color: C.encre, width: 1.5) : null)),
        const SizedBox(width: 7),
        Text(texte, style: const TextStyle(color: C.doux, fontSize: 14)),
      ]);
}

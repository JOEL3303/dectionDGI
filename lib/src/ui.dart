import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'format.dart';
import 'session.dart';

/// Le carnet de factures : encre carbone, et les feuillets de couleur des copies.
/// Blanc = l'original, menthe = en règle, jaune = en attente, rose = à corriger.
abstract final class C {
  static const encre = Color(0xFF262478), encreVive = Color(0xFF3F3CBB), encrePale = Color(0xFFC9C8F0);
  static const fond = Color(0xFFE9EAF4), papier = Colors.white, trait = Color(0xFFD3D5E6);
  static const texte = Color(0xFF191840), doux = Color(0xFF595A7A);
  static const menthe = Color(0xFFC9EBD9), vert = Color(0xFF00633F);
  static const jaune = Color(0xFFFFDD66), ambre = Color(0xFF6B4E00);
  static const rose = Color(0xFFFBC9D3), rouge = Color(0xFFAD1233);
}

ThemeData theme() => ThemeData(
      useMaterial3: true,
      fontFamily: 'Archivo',
      colorScheme: ColorScheme.fromSeed(seedColor: C.encre).copyWith(
          primary: C.encre,
          onPrimary: Colors.white,
          secondary: C.jaune,
          error: C.rouge,
          surface: C.papier,
          onSurface: C.texte,
          onSurfaceVariant: C.doux,
          outline: C.doux,
          outlineVariant: C.trait,
          surfaceContainer: C.papier,
          surfaceContainerHigh: C.papier,
          surfaceContainerLow: C.papier,
          surfaceTint: Colors.transparent),
      scaffoldBackgroundColor: C.fond,
      appBarTheme: const AppBarTheme(
          backgroundColor: C.encre,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(fontFamily: 'Archivo', fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: C.papier,
        errorMaxLines: 3,
        helperMaxLines: 3,
        helperStyle: TextStyle(color: C.doux, fontSize: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(6)), borderSide: BorderSide(color: C.doux)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(6)), borderSide: BorderSide(color: C.encreVive, width: 2.5)),
      ),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(64, 54),
              textStyle: const TextStyle(fontFamily: 'Archivo', fontSize: 16, fontWeight: FontWeight.w700),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)))),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: C.jaune,
          foregroundColor: C.texte,
          elevation: 3,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
          extendedTextStyle: TextStyle(fontFamily: 'Archivo', fontSize: 16, fontWeight: FontWeight.w700)),
      navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: C.papier,
          indicatorColor: C.jaune,
          height: 72,
          labelTextStyle: WidgetStatePropertyAll(TextStyle(fontFamily: 'Archivo', fontSize: 12.5, fontWeight: FontWeight.w600, color: C.texte))),
    );

/// Libellé, couleur et icône d'un état du système.
class Etat {
  const Etat(this.libelle, this.couleur, this.fond, this.icone);
  final String libelle;
  final Color couleur, fond;
  final IconData icone;

  static const _inconnu = Etat('—', C.doux, C.trait, Icons.help_outline);

  static Etat declaration(Json d) => switch (d['statut_traitement']) {
        'EN_ATTENTE' => const Etat('Analyse en cours', C.ambre, C.jaune, Icons.hourglass_top),
        'ERREUR' => const Etat('Analyse impossible', C.rouge, C.rose, Icons.error_outline),
        _ => action(d['action'] ?? d['action_systeme']),
      };

  static Etat action(Object? a) => switch (a) {
        'VALIDATION_AUTOMATIQUE' => const Etat('Validée', C.vert, C.menthe, Icons.check_circle_outline),
        'VERIFICATION_SUR_PIECES' => const Etat('En vérification', C.ambre, C.jaune, Icons.manage_search),
        'REDRESSEMENT_ET_BLOCAGE_SDC' => const Etat('Écart important', C.rouge, C.rose, Icons.gpp_maybe_outlined),
        _ => _inconnu,
      };

  static Etat alarme(Object? s) => switch (s) {
        'OUVERTE' => const Etat('Ouverte', C.rouge, C.rose, Icons.notifications_active_outlined),
        'EN_COURS' => const Etat('En cours d\'examen', C.ambre, C.jaune, Icons.manage_search),
        'JUSTIFICATION_DEMANDEE' => const Etat('Justification demandée', C.ambre, C.jaune, Icons.edit_note),
        'JUSTIFICATION_RECUE' => const Etat('Justification envoyée', C.ambre, C.jaune, Icons.mark_email_read_outlined),
        'FRAUDE_CONFIRMEE' => const Etat('Redressement notifié', C.rouge, C.rose, Icons.gavel),
        'CLASSEE' => const Etat('Classée sans suite', C.vert, C.menthe, Icons.check_circle_outline),
        _ => _inconnu,
      };
}

class Pastille extends StatelessWidget {
  const Pastille(this.etat, {super.key});
  final Etat etat;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(etat.icone, size: 18, color: etat.couleur),
        const SizedBox(width: 6),
        Flexible(child: Text(etat.libelle, style: TextStyle(color: etat.couleur, fontWeight: FontWeight.w700, fontSize: 14.5))),
      ]);
}

/// Feuille blanche simple.
class Carte extends StatelessWidget {
  const Carte({super.key, required this.child, this.onTap, this.fond = C.papier, this.marge = const EdgeInsets.all(16)});
  final Widget child;
  final VoidCallback? onTap;
  final Color fond;
  final EdgeInsets marge;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
            color: fond,
            borderRadius: BorderRadius.circular(6),
            clipBehavior: Clip.antiAlias,
            child: InkWell(onTap: onTap, child: Padding(padding: marge, child: child))),
      );
}

/// Feuillet du carnet : une souche colorée à gauche (le mois), des perforations, le détail à droite.
class Feuillet extends StatelessWidget {
  const Feuillet({super.key, required this.periode, required this.souche, required this.encre, required this.child, required this.onTap});
  final String periode;
  final Color souche, encre;
  final Widget child;
  final VoidCallback onTap;

  static const _largeur = 84.0;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: ClipPath(
          clipper: const _Encoches(_largeur),
          child: Material(
            color: C.papier,
            child: InkWell(
              onTap: onTap,
              child: CustomPaint(
                foregroundPainter: const _Perforations(_largeur),
                child: IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Ink(
                      width: _largeur,
                      color: souche,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(moisCourt(periode), style: TextStyle(color: encre, fontSize: 21, height: 1.1, fontWeight: FontWeight.w800)),
                        Text(periode.split('-').first, style: TextStyle(color: encre, fontSize: 14, fontWeight: FontWeight.w500)),
                      ]),
                    ),
                    Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(18, 14, 4, 14), child: child)),
                    const Padding(padding: EdgeInsets.only(right: 10), child: Icon(Icons.chevron_right, color: C.doux)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Encoches extends CustomClipper<Path> {
  const _Encoches(this.x);
  final double x;

  @override
  Path getClip(Size s) => Path.combine(
      PathOperation.difference,
      Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(6))),
      Path()
        ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: 6))
        ..addOval(Rect.fromCircle(center: Offset(x, s.height), radius: 6)));

  @override
  bool shouldReclip(_Encoches o) => o.x != x;
}

class _Perforations extends CustomPainter {
  const _Perforations(this.x);
  final double x;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = C.fond;
    for (var y = 13.0; y < s.height - 10; y += 7) {
      c.drawCircle(Offset(x, y), 1.7, p);
    }
  }

  @override
  bool shouldRepaint(_Perforations o) => false;
}

/// Ticket de caisse : feuille blanche au bord inférieur dentelé.
class Ticket extends StatelessWidget {
  const Ticket({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: const _Dents(),
        child: Container(width: double.infinity, color: C.papier, padding: const EdgeInsets.fromLTRB(20, 20, 20, 30), child: child),
      );
}

class _Dents extends CustomClipper<Path> {
  const _Dents();

  @override
  Path getClip(Size s) {
    final n = (s.width / 14).round(), l = s.width / n;
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height - 8);
    for (var i = n; i > 0; i--) {
      p
        ..lineTo((i - .5) * l, s.height)
        ..lineTo((i - 1) * l, s.height - 8);
    }
    return p..close();
  }

  @override
  bool shouldReclip(_Dents o) => false;
}

/// Coup de tampon sur le ticket. Seul mouvement spontané de l'application.
class Tampon extends StatelessWidget {
  const Tampon(this.etat, {super.key});
  final Etat etat;

  @override
  Widget build(BuildContext context) {
    final marque = Transform.rotate(
      angle: -.09,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(border: Border.all(color: etat.couleur, width: 3), borderRadius: BorderRadius.circular(8)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(border: Border.all(color: etat.couleur), borderRadius: BorderRadius.circular(4)),
          child: Text(etat.libelle, style: TextStyle(color: etat.couleur, fontSize: 25, height: 1.1, fontWeight: FontWeight.w800)),
        ),
      ),
    );
    if (MediaQuery.of(context).disableAnimations) return marque;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInCubic,
      builder: (_, v, enfant) => Opacity(opacity: v, child: Transform.scale(scale: 2.2 - 1.2 * v, child: enfant)),
      child: marque,
    );
  }
}

/// Compare deux montants par deux barres à la même échelle.
class Comparaison extends StatelessWidget {
  const Comparaison({super.key, required this.facture, required this.declare, required this.alerte});
  final num facture, declare;
  final bool alerte;

  @override
  Widget build(BuildContext context) {
    final max = facture > declare ? facture : declare;
    Widget barre(String nom, num v, Color c) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(nom, style: const TextStyle(fontSize: 15))),
              Text(cdf(v), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 6),
            FractionallySizedBox(widthFactor: max <= 0 ? 0 : (v / max).clamp(0.01, 1).toDouble(), child: Container(height: 16, color: c)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      barre('Sur vos factures', facture, C.encre),
      barre('Dans votre déclaration', declare, alerte ? C.rouge : C.vert),
    ]);
  }
}

/// Message coloré, dans la teinte du feuillet correspondant.
class Encart extends StatelessWidget {
  const Encart(this.texte, {super.key, this.titre, this.couleur = C.rouge, this.fond = C.rose, this.icone = Icons.error_outline});
  final String texte;
  final String? titre;
  final Color couleur, fond;
  final IconData icone;

  @override
  Widget build(BuildContext context) => Carte(
        fond: fond,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icone, color: couleur),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (titre != null)
                Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(titre!, style: TextStyle(color: couleur, fontWeight: FontWeight.w800, fontSize: 17))),
              Text(texte, style: const TextStyle(color: C.texte, fontSize: 15, height: 1.4)),
            ]),
          ),
        ]),
      );
}

/// Ligne de ticket : « libellé ......... valeur ».
class Ligne extends StatelessWidget {
  const Ligne(this.libelle, this.valeur, {super.key, this.fort = false, this.couleur});
  final String libelle, valeur;
  final bool fort;
  final Color? couleur;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 5, child: Text(libelle, style: TextStyle(fontSize: 15, color: fort ? C.texte : C.doux, fontWeight: fort ? FontWeight.w700 : null))),
          const SizedBox(width: 10),
          Expanded(
            flex: 5,
            child: Text(valeur,
                textAlign: TextAlign.end,
                style: TextStyle(
                    fontSize: fort ? 17 : 15,
                    color: couleur ?? C.texte,
                    fontWeight: fort ? FontWeight.w800 : FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ),
        ]),
      );
}

/// Pointillé de séparation d'un ticket.
class Pointille extends StatelessWidget {
  const Pointille({super.key});

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: SizedBox(width: double.infinity, height: 2, child: CustomPaint(painter: _Tirets())));
}

class _Tirets extends CustomPainter {
  const _Tirets();

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = C.doux
      ..strokeWidth = 1.4;
    for (var x = 0.0; x < s.width; x += 9) {
      c.drawLine(Offset(x, 1), Offset(x + 5, 1), p);
    }
  }

  @override
  bool shouldRepaint(_Tirets o) => false;
}

class Titre extends StatelessWidget {
  const Titre(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 12), child: Text(texte, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)));
}

class Vide extends StatelessWidget {
  const Vide(this.icone, this.titre, this.texte, {super.key});
  final IconData icone;
  final String titre, texte;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Ticket(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icone, size: 36, color: C.encre),
            const SizedBox(height: 14),
            Text(titre, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            const SizedBox(height: 4),
            Text(texte, style: const TextStyle(color: C.doux, fontSize: 15)),
          ]),
        ),
      );
}

/// Charge des données, gère l'attente, l'erreur et « tirer pour actualiser ».
class Chargement<T> extends StatefulWidget {
  const Chargement({super.key, required this.session, required this.charger, required this.contenu, this.entete});
  final Session session;
  final Future<T> Function() charger;
  final List<Widget> Function(BuildContext, T) contenu;

  /// Bandeau pleine largeur, hors marges.
  final Widget Function(BuildContext, T)? entete;

  @override
  State<Chargement<T>> createState() => _ChargementState<T>();
}

class _ChargementState<T> extends State<Chargement<T>> {
  T? _donnees;
  String? _erreur;
  int _tour = 0;

  @override
  void initState() {
    super.initState();
    widget.session.version.addListener(_charger);
    _charger();
  }

  @override
  void dispose() {
    widget.session.version.removeListener(_charger);
    super.dispose();
  }

  Future<void> _charger() async {
    final tour = ++_tour;
    T? d;
    String? err;
    try {
      d = await widget.charger();
    } on ApiException catch (e) {
      err = e.message;
    } catch (_) {
      err = 'Réponse inattendue du serveur.';
    }
    if (!mounted || tour != _tour) return; // un chargement plus récent a pris le relais
    setState(() {
      if (err == null) _donnees = d;
      _erreur = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _donnees;
    if (d == null && _erreur == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _charger,
      // Colonne non paresseuse et emplacement d'erreur fixe : une saisie en cours survit au défilement et aux rechargements.
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (d != null && widget.entete != null) widget.entete!(context, d),
              Padding(
                key: const ValueKey('contenu'),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Column(children: [
                    if (_erreur != null) ...[
                      Encart(_erreur!, icone: Icons.cloud_off),
                      TextButton.icon(onPressed: _charger, icon: const Icon(Icons.refresh), label: const Text('Réessayer')),
                    ],
                  ]),
                  if (d != null) ...widget.contenu(context, d),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Bouton principal avec indicateur d'attente.
class BoutonAction extends StatelessWidget {
  const BoutonAction(this.libelle, {super.key, required this.onPressed, this.occupe = false});
  final String libelle;
  final VoidCallback? onPressed;
  final bool occupe;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: occupe ? null : onPressed,
          child: occupe ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(libelle),
        ),
      );
}

/// Champ mot de passe avec affichage/masquage.
class ChampMotDePasse extends StatefulWidget {
  const ChampMotDePasse({super.key, required this.controleur, required this.libelle, this.valider, this.onSubmitted, this.aide, this.nouveau = false});
  final TextEditingController controleur;
  final String libelle;
  final String? aide;
  final bool nouveau;
  final String? Function(String?)? valider;
  final ValueChanged<String>? onSubmitted;

  @override
  State<ChampMotDePasse> createState() => _ChampMotDePasseState();
}

class _ChampMotDePasseState extends State<ChampMotDePasse> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controleur,
        obscureText: !_visible,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: [widget.nouveau ? AutofillHints.newPassword : AutofillHints.password],
        onFieldSubmitted: widget.onSubmitted,
        validator: widget.valider ?? (v) => (v ?? '').isEmpty ? 'Mot de passe requis' : null,
        decoration: InputDecoration(
          labelText: widget.libelle,
          helperText: widget.aide,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _visible ? 'Masquer' : 'Afficher',
            icon: Icon(_visible ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _visible = !_visible),
          ),
        ),
      );
}

/// Regroupe les milliers pendant la saisie d'un montant, en conservant la position du curseur.
class FormatMontant extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue ancien, TextEditingValue nouveau) {
    final horsChiffre = RegExp(r'[^0-9]');
    final chiffres = nouveau.text.replaceAll(horsChiffre, '');
    if (chiffres.length > 15) return ancien;
    final fin = nouveau.selection.end < 0 ? nouveau.text.length : nouveau.selection.end;
    final avant = nouveau.text.substring(0, fin).replaceAll(horsChiffre, '').length;
    final texte = grouper(chiffres);
    var pos = 0;
    for (var vus = 0; vus < avant; pos++) {
      if (texte[pos] != ' ') vus++;
    }
    return TextEditingValue(text: texte, selection: TextSelection.collapsed(offset: pos));
  }
}

void informer(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

void ouvrir(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

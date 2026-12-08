import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'src/pages/accueil.dart';
import 'src/pages/connexion.dart';
import 'src/pages/mot_de_passe.dart';
import 'src/session.dart';
import 'src/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(Application(session: await Session.charger()));
}

class Application extends StatefulWidget {
  const Application({super.key, required this.session});
  final Session session;

  @override
  State<Application> createState() => _ApplicationState();
}

class _ApplicationState extends State<Application> {
  final _nav = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_surSession);
  }

  @override
  void dispose() {
    widget.session.removeListener(_surSession);
    super.dispose();
  }

  void _surSession() {
    // déconnexion ou expiration : refermer les écrans empilés
    if (widget.session.utilisateur == null) _nav.currentState?.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'DGI Déclaration',
        navigatorKey: _nav,
        // sur le web, garder la largeur d'un téléphone
        builder: kIsWeb
            ? (_, page) => ColoredBox(
                  color: C.trait,
                  child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: ClipRect(child: page))),
                )
            : null,
        debugShowCheckedModeBanner: false,
        theme: theme(),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ListenableBuilder(
          listenable: widget.session,
          builder: (_, __) {
            final s = widget.session;
            if (s.utilisateur == null) return PageConnexion(session: s);
            if (s.doitChangerMdp) return PageMotDePasse(session: s, obligatoire: true);
            return PageAccueil(session: s);
          },
        ),
      );
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../ui.dart';

class PageConnexion extends StatefulWidget {
  const PageConnexion({super.key, required this.session});
  final Session session;

  @override
  State<PageConnexion> createState() => _PageConnexionState();
}

class _PageConnexionState extends State<PageConnexion> {
  final _form = GlobalKey<FormState>();
  late final _id = TextEditingController(text: widget.session.dernierIdentifiant);
  final _mdp = TextEditingController();
  bool _occupe = false;
  String? _erreur;

  @override
  void dispose() {
    _id.dispose();
    _mdp.dispose();
    super.dispose();
  }

  Future<void> _connecter() async {
    if (_occupe || !_form.currentState!.validate()) return;
    setState(() {
      _occupe = true;
      _erreur = null;
    });
    try {
      await widget.session.connecter(_id.text.trim(), _mdp.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final erreur = _erreur ?? widget.session.message;
    return Scaffold(
      backgroundColor: C.encre,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(24, 20, 24, 22),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Center(
                          // image remplaçable : assets/images/dgi.png (ExactAssetImage évite de dépendre du manifeste)
                          child: Image(image: ExactAssetImage('assets/images/dgi.png'), height: 190, fit: BoxFit.contain, semanticLabel: 'Bâtiment de la DGI'),
                        ),
                        SizedBox(height: 22),
                        Text('Déclarez votre TVA',
                            style: TextStyle(color: Colors.white, fontSize: 36, height: 1.05, letterSpacing: -.6, fontWeight: FontWeight.w800)),
                        SizedBox(height: 8),
                        Text('Un mois, un feuillet. Votre déclaration est comparée à vos factures normalisées dès l\'envoi.',
                            style: TextStyle(color: C.encrePale, fontSize: 16, height: 1.4)),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Ticket(
                        child: Column(children: [
                          if (erreur != null) Encart(erreur),
                          TextFormField(
                            controller: _id,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.username],
                            validator: (v) => (v ?? '').trim().isEmpty ? 'Identifiant requis' : null,
                            decoration: const InputDecoration(labelText: 'Identifiant', prefixIcon: Icon(Icons.person_outline)),
                          ),
                          const SizedBox(height: 16),
                          ChampMotDePasse(controleur: _mdp, libelle: 'Mot de passe', onSubmitted: (_) => _connecter()),
                          const SizedBox(height: 20),
                          BoutonAction('Se connecter', onPressed: _connecter, occupe: _occupe),
                        ]),
                      ),
                    ),
                    if (!kIsWeb)
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: C.encrePale),
                        onPressed: _occupe ? null : () => showDialog<void>(context: context, builder: (_) => _DialogueServeur(widget.session)),
                        icon: const Icon(Icons.dns_outlined),
                        label: Text('Serveur : ${widget.session.api.base.authority}', overflow: TextOverflow.ellipsis),
                      ),
                    const SizedBox(height: 32),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogueServeur extends StatefulWidget {
  const _DialogueServeur(this.session);
  final Session session;

  @override
  State<_DialogueServeur> createState() => _DialogueServeurState();
}

class _DialogueServeurState extends State<_DialogueServeur> {
  late final _url = TextEditingController(text: widget.session.api.base.toString());
  bool _occupe = false;
  String? _erreur;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    setState(() {
      _occupe = true;
      _erreur = null;
    });
    DgiApi? essai;
    try {
      final u = lireServeur(_url.text);
      essai = DgiApi(u);
      final r = await essai.sante();
      if (r['status'] != 'ok') throw const FormatException('Ce serveur n\'est pas la plateforme DGI');
      await widget.session.changerServeur(u);
      if (mounted) Navigator.of(context).pop();
    } on FormatException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      essai?.fermer();
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        title: const Text('Adresse du serveur', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(errorText: _erreur, helperText: 'Émulateur : 10.0.2.2:8000. Téléphone : adresse IP du PC, ex. 192.168.1.20:8000'),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
          TextButton(onPressed: _occupe ? null : _valider, child: Text(_occupe ? 'Test en cours…' : 'Tester et enregistrer')),
        ],
      );
}

import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../ui.dart';

class PageMotDePasse extends StatefulWidget {
  const PageMotDePasse({super.key, required this.session, this.obligatoire = false});
  final Session session;
  final bool obligatoire;

  @override
  State<PageMotDePasse> createState() => _PageMotDePasseState();
}

class _PageMotDePasseState extends State<PageMotDePasse> {
  final _form = GlobalKey<FormState>();
  final _ancien = TextEditingController(), _nouveau = TextEditingController(), _encore = TextEditingController();
  bool _occupe = false;
  String? _erreur;

  @override
  void dispose() {
    _ancien.dispose();
    _nouveau.dispose();
    _encore.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (_occupe || !_form.currentState!.validate()) return;
    setState(() {
      _occupe = true;
      _erreur = null;
    });
    try {
      await widget.session.changerMotDePasse(_ancien.text, _nouveau.text);
      if (!mounted) return;
      informer(context, 'Mot de passe modifié');
      if (!widget.obligatoire) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  /// Même politique que le serveur (security.verifier_politique).
  String? _politique(String? v) {
    final s = v ?? '';
    if (s.length < 10 || !s.contains(RegExp('[A-Za-z]')) || !s.contains(RegExp('[0-9]'))) return '10 caractères minimum, avec une lettre et un chiffre';
    if (s == _ancien.text) return 'Le nouveau mot de passe doit être différent';
    return null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Mot de passe'),
          actions: [
            if (widget.obligatoire) TextButton(onPressed: widget.session.deconnecter, child: const Text('Quitter', style: TextStyle(color: Colors.white)))
          ],
        ),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (widget.obligatoire)
              const Encart('Choisissez un mot de passe personnel avant de continuer.',
                  titre: 'Première connexion', couleur: C.ambre, fond: C.jaune, icone: Icons.info_outline),
            if (_erreur != null) Encart(_erreur!),
            const SizedBox(height: 8),
            ChampMotDePasse(controleur: _ancien, libelle: 'Mot de passe actuel'),
            const SizedBox(height: 16),
            ChampMotDePasse(
                controleur: _nouveau,
                libelle: 'Nouveau mot de passe',
                valider: _politique,
                nouveau: true,
                aide: '10 caractères minimum, avec une lettre et un chiffre'),
            const SizedBox(height: 16),
            ChampMotDePasse(
                controleur: _encore,
                libelle: 'Confirmer le nouveau mot de passe',
                nouveau: true,
                valider: (v) => v != _nouveau.text ? 'Les mots de passe ne correspondent pas' : null),
            const SizedBox(height: 24),
            BoutonAction('Enregistrer', onPressed: _valider, occupe: _occupe),
          ]),
        ),
      );
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'format.dart';

/// Session de l'utilisateur. Le jeton reste en mémoire uniquement : fermer l'application déconnecte.
class Session extends ChangeNotifier {
  Session._(this._prefs, Uri serveur) {
    api = _creer(serveur);
  }

  static const _defaut = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:8000');

  static Future<Session> charger() async {
    final p = await SharedPreferences.getInstance();
    if (kIsWeb) return Session._(p, Uri.base.resolve('/')); // même origine que la page : le proxy relaie /api
    Uri u;
    try {
      u = lireServeur(p.getString('serveur') ?? _defaut);
    } on FormatException {
      u = Uri.parse('http://10.0.2.2:8000');
    }
    return Session._(p, u);
  }

  final SharedPreferences _prefs;
  late DgiApi api;
  Json? utilisateur;

  /// Message affiché à l'écran de connexion (ex. session expirée).
  String? message;
  int nonLues = 0;

  /// Incrémenté pour que les écrans ouverts rechargent leurs données.
  final ValueNotifier<int> version = ValueNotifier(0);

  String get dernierIdentifiant => _prefs.getString('identifiant') ?? '';
  String get nif => '${utilisateur?['nif'] ?? ''}';
  bool get doitChangerMdp => utilisateur?['must_change'] == 1;

  DgiApi _creer(Uri u) => DgiApi(u, surExpiration: () => _fermer('Votre session a expiré, reconnectez-vous.'));

  void rafraichir() => version.value++;

  Future<void> changerServeur(Uri u) async {
    api.fermer();
    api = _creer(u);
    await _prefs.setString('serveur', u.toString());
    notifyListeners();
  }

  Future<void> connecter(String identifiant, String motDePasse) async {
    final u = await api.connexion(identifiant, motDePasse);
    if (u['role'] != 'CONTRIBUABLE') {
      await api.deconnexion();
      throw const ApiException(403, 'Cette application est réservée aux contribuables. Les agents de la DGI utilisent le site web.');
    }
    await _prefs.setString('identifiant', identifiant);
    utilisateur = u;
    message = null;
    notifyListeners();
    unawaited(compterNonLues());
  }

  Future<void> changerMotDePasse(String ancien, String nouveau) async {
    await api.changerMotDePasse(ancien, nouveau);
    utilisateur = {...?utilisateur, 'must_change': 0};
    notifyListeners();
  }

  Future<void> deconnecter() async {
    final fin = api.deconnexion();
    _fermer(null);
    await fin;
  }

  Future<void> compterNonLues() async {
    if (utilisateur == null || doitChangerMdp) return;
    try {
      majNonLues(await api.notifications());
    } on ApiException {
      // simple pastille : on réessaiera
    }
  }

  void majNonLues(List<Json> l) {
    final n = l.where((x) => x['lu'] != 1).length;
    if (n == nonLues) return;
    nonLues = n;
    notifyListeners();
  }

  void _fermer(String? m) {
    utilisateur = null;
    message = m;
    nonLues = 0;
    notifyListeners();
  }
}

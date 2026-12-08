/// Client de l'API DGI (Dart pur). Utilise les routes existantes de app/main.py, rôle CONTRIBUABLE.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

class ApiException implements Exception {
  const ApiException(this.statut, this.message);

  /// Code HTTP, ou 0 si le serveur n'a pas pu être joint ou n'a pas répondu.
  final int statut;
  final String message;

  @override
  String toString() => message;
}

class DgiApi {
  DgiApi(this.base, {this.surExpiration, this.delai = const Duration(seconds: 20)});

  final Uri base;
  final Duration delai;
  final void Function()? surExpiration;
  final http.Client _http = http.Client();
  String? token;

  void fermer() => _http.close();

  Future<dynamic> _appel(String methode, String chemin, {Object? corps, Map<String, String>? query, bool auth = true}) async {
    final int code;
    final String texte;
    try {
      final req = http.Request(methode, base.replace(path: chemin, queryParameters: query));
      req.headers['Accept'] = 'application/json';
      if (auth && token != null) req.headers['Authorization'] = 'Bearer $token';
      if (corps != null) {
        req.headers['Content-Type'] = 'application/json; charset=utf-8';
        req.bodyBytes = utf8.encode(jsonEncode(corps));
      }
      final rep = await _http.send(req).then(http.Response.fromStream).timeout(delai);
      code = rep.statusCode;
      texte = utf8.decode(rep.bodyBytes);
    } on TimeoutException {
      throw const ApiException(0, 'Le serveur met trop de temps à répondre.');
    } on FormatException {
      throw const ApiException(0, 'Réponse du serveur illisible.');
    } on Exception {
      throw const ApiException(0, 'Serveur injoignable. Vérifiez votre connexion et l\'adresse du serveur.');
    }
    dynamic json;
    try {
      json = texte.isEmpty ? null : jsonDecode(texte);
    } on FormatException {
      if (code < 400) throw const ApiException(0, 'Réponse inattendue : ce serveur n\'est pas la plateforme DGI.');
    }
    if (code >= 200 && code < 300) {
      if (json is! Map && json is! List) throw const ApiException(0, 'Réponse inattendue : ce serveur n\'est pas la plateforme DGI.');
      return json;
    }
    throw ApiException(code, _message(code, json));
  }

  /// Appel authentifié : une session expirée (401) ramène à l'écran de connexion.
  Future<dynamic> _prive(String methode, String chemin, {Object? corps, Map<String, String>? query}) async {
    final utilise = token;
    try {
      return await _appel(methode, chemin, corps: corps, query: query);
    } on ApiException catch (e) {
      if (e.statut == 401 && utilise != null && utilise == token) {
        token = null;
        surExpiration?.call();
      }
      rethrow;
    }
  }

  static String _message(int code, dynamic json) {
    final d = json is Map ? json['detail'] : null;
    if (d is String && d != 'Not Found') return d;
    if (d is List) {
      final champs = d.map((e) => e is Map ? '${(e['loc'] as List?)?.last ?? ''} : ${e['msg']}' : '$e').join('\n');
      return 'Données refusées par le serveur.\n$champs';
    }
    return switch (code) {
      401 => 'Session expirée, reconnectez-vous.',
      403 => 'Accès refusé.',
      404 => 'Élément introuvable.',
      >= 500 => 'Erreur du serveur ($code). Réessayez plus tard.',
      _ => 'Erreur $code.',
    };
  }

  Future<Json> sante() async => await _appel('GET', '/api/health', auth: false) as Json;

  /// Ouvre la session et renvoie l'utilisateur.
  Future<Json> connexion(String identifiant, String motDePasse) async {
    final r = await _appel('POST', '/api/auth/login', corps: {'username': identifiant, 'password': motDePasse}, auth: false) as Json;
    token = r['token'] as String;
    return r['user'] as Json;
  }

  Future<void> deconnexion() async {
    try {
      if (token != null) await _appel('POST', '/api/auth/logout');
    } on ApiException {
      // la session serveur expirera d'elle-même
    } finally {
      token = null;
    }
  }

  // 401 signifie ici « mot de passe actuel incorrect » : ne pas fermer la session.
  Future<void> changerMotDePasse(String ancien, String nouveau) => _appel('POST', '/api/auth/change-password', corps: {'ancien': ancien, 'nouveau': nouveau});

  Future<Json> entreprise(String nif) async => await _prive('GET', '/api/entreprises/${Uri.encodeComponent(nif)}') as Json;

  /// Déclarations du contribuable, de la plus récente à la plus ancienne.
  Future<List<Json>> declarations({String? periode}) async {
    final tout = <Json>[];
    for (var page = 1;; page++) {
      final r = await _prive('GET', '/api/declarations', query: {'taille': '200', 'page': '$page', if (periode != null) 'periode': periode}) as Json;
      final items = (r['items'] as List).cast<Json>();
      tout.addAll(items);
      if (items.isEmpty || tout.length >= (r['total'] as int)) break;
    }
    return tout..sort((a, b) => (b['periode'] as String).compareTo(a['periode'] as String));
  }

  /// Dépose la déclaration ; la plateforme la rapproche ensuite des factures normalisées. Renvoie son identifiant.
  Future<int> declarer({required String periode, required num caHt, required num tvaDeductible}) async {
    final r =
        await _prive('POST', '/api/declarations', corps: {'periode_fiscale': periode, 'ca_declare_ht_cdf': caHt, 'tva_deductible_declaree_cdf': tvaDeductible})
            as Json;
    return r['declaration_id'] as int;
  }

  Future<Json> resultat(int id) async => await _prive('GET', '/api/declarations/$id/resultat') as Json;

  Future<List<Json>> alarmes() async => ((await _prive('GET', '/api/alertes', query: {'taille': '200'}) as Json)['items'] as List).cast<Json>();

  Future<Json> alarme(int id) async => await _prive('GET', '/api/alertes/$id') as Json;

  Future<void> justifier(int alarmeId, String texte) => _prive('POST', '/api/alertes/$alarmeId/commentaires', corps: {'texte': texte});

  Future<List<Json>> notifications() async => (await _prive('GET', '/api/notifications') as List).cast<Json>();

  Future<void> marquerLue(int id) => _prive('POST', '/api/notifications/$id/lu');
}

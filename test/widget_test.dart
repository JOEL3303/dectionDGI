import 'dart:convert';
import 'dart:io';

import 'package:dgi_declaration/src/api.dart';
import 'package:dgi_declaration/src/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('montants', () {
    expect(cdf(1234567.4), '1 234 567 CDF');
    expect(cdf(-50), '−50 CDF');
    expect(cdf(null), '—');
    expect(lireMontant('12 345 678'), 12345678);
    expect(lireMontant(' '), null);
    expect(pourcent(0.4567), '45,7 %');
  });

  test('périodes', () {
    expect(periodeLisible('2026-08'), 'Août 2026');
    expect(moisEcoules(DateTime(2026, 1, 31), n: 3).join(' '), '2025-12 2025-11 2025-10');
    expect(echeance('2026-12'), '15/01/2027');
  });

  test('adresse du serveur : HTTPS exigé hors réseau local', () {
    expect('${lireServeur('192.168.1.20:8000')}', 'http://192.168.1.20:8000');
    expect('${lireServeur('impots.example.cd/x')}', 'https://impots.example.cd');
    for (final s in ['', 'http://impots.example.cd', 'ftp://10.0.0.1', 'http://10.0.0.1.pirate.com', 'http://a@10.0.0.1']) {
      expect(() => lireServeur(s), throwsFormatException);
    }
  });

  test('API : erreurs et session expirée', () async {
    final srv = await HttpServer.bind('127.0.0.1', 0);
    srv.listen((r) async {
      final (code, corps) = switch (r.uri.path) {
        '/api/auth/login' => (200, {'token': 't', 'user': {'role': 'CONTRIBUABLE'}}),
        '/api/declarations' => (409, {'detail': 'Une déclaration existe déjà'}),
        '/api/auth/change-password' => (401, {'detail': 'Mot de passe actuel incorrect'}),
        _ => (401, {'detail': 'Non authentifié'}),
      };
      r.response.statusCode = code;
      r.response.headers.contentType = ContentType.json;
      r.response.add(utf8.encode(jsonEncode(corps)));
      await r.response.close();
    });
    var expirations = 0;
    final api = DgiApi(Uri.parse('http://127.0.0.1:${srv.port}'), surExpiration: () => expirations++);
    await api.connexion('a', 'b');

    Future<int> statut(Future<Object?> f) async {
      try {
        await f;
        return 200;
      } on ApiException catch (e) {
        return e.statut;
      }
    }

    expect(await statut(api.declarer(periode: '2026-11', caHt: 1, tvaDeductible: 0)), 409);
    expect(await statut(api.changerMotDePasse('x', 'y')), 401);
    expect(expirations, 0);
    expect(await statut(api.notifications()), 401);
    expect(expirations, 1);
    await srv.close(force: true);
    expect(await statut(api.sante()), 0);
    api.fermer();
  });
}

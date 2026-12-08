/// Formats et règles de saisie (Dart pur, sans Flutter : testable en ligne de commande).
library;

const double tauxTva = 0.16;

const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

/// « 1234567 » -> « 1 234 567 » (espaces insécables).
String grouper(String chiffres) {
  final b = StringBuffer();
  for (var i = 0; i < chiffres.length; i++) {
    if (i > 0 && (chiffres.length - i) % 3 == 0) b.write(' ');
    b.write(chiffres[i]);
  }
  return b.toString();
}

String cdf(Object? v) {
  if (v is! num) return '—';
  final n = v.round();
  return '${n < 0 ? '−' : ''}${grouper(n.abs().toString())} CDF';
}

String pourcent(Object? v) => v is num ? '${(v * 100).toStringAsFixed(1).replaceAll('.', ',')} %' : '—';

/// Ne garde que les chiffres d'une saisie ; null si elle est vide.
int? lireMontant(String s) {
  final c = s.replaceAll(RegExp(r'[^0-9]'), '');
  return c.isEmpty ? null : int.tryParse(c);
}

/// « 2026-11 » -> « nov. ».
String moisCourt(Object? p) {
  const c = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  final m = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').firstMatch('$p');
  return m == null ? '—' : c[int.parse(m.group(1)!) - 1];
}

/// « 2026-11 » -> « novembre » (pour une phrase).
String nomMois(String p) => _mois[int.parse(p.substring(5)) - 1];

/// « 2026-11 » -> « Novembre 2026 ».
String periodeLisible(Object? p) {
  final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch('$p');
  if (m == null) return '${p ?? '—'}';
  final i = int.parse(m.group(2)!);
  if (i < 1 || i > 12) return '$p';
  final nom = _mois[i - 1];
  return '${nom[0].toUpperCase()}${nom.substring(1)} ${m.group(1)}';
}

/// « 2026-12-08T13:38:00 » -> « 08/12/2026 13:38 ».
String dateLisible(Object? iso) {
  final d = iso is String ? DateTime.tryParse(iso) : null;
  if (d == null) return '—';
  String z(int n) => n.toString().padLeft(2, '0');
  return '${z(d.day)}/${z(d.month)}/${d.year} ${z(d.hour)}:${z(d.minute)}';
}

/// Les [n] derniers mois entièrement écoulés, du plus récent au plus ancien (AAAA-MM).
List<String> moisEcoules(DateTime maintenant, {int n = 12}) => [
      for (var i = 1; i <= n; i++)
        () {
          final d = DateTime(maintenant.year, maintenant.month - i);
          return '${d.year}-${d.month.toString().padLeft(2, '0')}';
        }()
    ];

/// Échéance de paiement retenue par la plateforme : le 15 du mois suivant.
String echeance(String periode) {
  final a = int.parse(periode.substring(0, 4)), m = int.parse(periode.substring(5));
  final d = DateTime(a, m + 1, 15);
  return '15/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// Normalise l'adresse du serveur. Lève [FormatException] si elle est invalide.
/// HTTPS est exigé, sauf vers une adresse du réseau local (démonstration, tests).
Uri lireServeur(String saisie) {
  var s = saisie.trim();
  if (s.isEmpty) throw const FormatException('Adresse du serveur requise');
  if (!s.contains('://')) s = '${_local(Uri.tryParse('http://$s')?.host ?? '') ? 'http' : 'https'}://$s';
  final u = Uri.tryParse(s);
  if (u == null || u.host.isEmpty || (u.scheme != 'http' && u.scheme != 'https') || u.userInfo.isNotEmpty) {
    throw const FormatException('Adresse du serveur invalide');
  }
  if (u.scheme == 'http' && !_local(u.host)) {
    throw const FormatException('HTTPS est obligatoire hors du réseau local');
  }
  return Uri(scheme: u.scheme, host: u.host, port: u.hasPort ? u.port : null);
}

bool _local(String h) {
  if (h == 'localhost') return true;
  final p = h.split('.').map(int.tryParse).toList();
  if (p.length != 4 || p.any((x) => x == null || x < 0 || x > 255)) return false;
  final a = p[0]!, b = p[1]!;
  return a == 127 || a == 10 || (a == 192 && b == 168) || (a == 172 && b >= 16 && b <= 31);
}

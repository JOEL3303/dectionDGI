import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../ui.dart';

class ListeNotifications extends StatelessWidget {
  const ListeNotifications({super.key, required this.session});
  final Session session;

  Future<List<Json>> _charger() async {
    final l = await session.api.notifications();
    session.majNonLues(l);
    return l;
  }

  Future<void> _lire(BuildContext context, Json n) async {
    if (n['lu'] == 1) return;
    try {
      await session.api.marquerLue(n['id'] as int);
      session.rafraichir();
    } on ApiException catch (e) {
      if (context.mounted) informer(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Chargement<List<Json>>(
        session: session,
        charger: _charger,
        contenu: (context, l) => l.isEmpty
            ? [const Vide(Icons.notifications_none, 'Aucun message', 'Les messages de la DGI apparaîtront ici.')]
            : [
                for (final n in l)
                  Carte(
                    fond: n['lu'] == 1 ? C.papier : C.jaune,
                    onTap: () => _lire(context, n),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${n['sujet']}', style: TextStyle(fontWeight: n['lu'] == 1 ? FontWeight.w500 : FontWeight.w700, fontSize: 17)),
                      const SizedBox(height: 4),
                      Text('${n['message']}'),
                      const SizedBox(height: 4),
                      Text(dateLisible(n['ts']), style: TextStyle(color: n['lu'] == 1 ? C.doux : C.texte, fontSize: 13.5)),
                    ]),
                  ),
              ],
      );
}

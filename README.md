# DGI Déclaration : application mobile du contribuable

Application Flutter (Android, iOS) reliée à l'API existante (`../app/main.py`). Seul ajout au backend : la page `/mobile`.
Le contribuable déclare sa TVA ; le système rapproche, calcule le score, ouvre l'alarme et bloque le SDC si besoin.

## Lancer
1. Démarrer le système : `lancer.bat` à la racine du projet.
2. Installer [Flutter](https://docs.flutter.dev/get-started/install/windows) (3.22 ou plus) et Android Studio, puis ouvrir un émulateur ou brancher un téléphone.
3. Dans ce dossier : `lancer_mobile.bat` (la première fois, il génère les fichiers Android et iOS).
4. Se connecter avec un compte CONTRIBUABLE (`data/identifiants_demo.txt`).

## Version web (sans installer Flutter)
Déjà compilée dans `../app/static/mobile` et servie par le backend : double-cliquer sur `lancer_web.bat`, puis http://localhost:8000/mobile.
Après une modification de `lib/`, recompiler avec `flutter build web --base-href /static/mobile/` et recopier `build/web` dans ce dossier
(ou utiliser `docker-compose.web.yml`, non testé).

## APK en ligne (GitHub Actions)
Placer le contenu de ce dossier `mobile` à la racine d'un dépôt GitHub : `.github/workflows/apk.yml` compile l'APK à chaque envoi.

## Adresse du serveur (bouton en bas de l'écran de connexion)
| Appareil | Adresse |
|---|---|
| Émulateur Android | `10.0.2.2:8000` (par défaut) |
| Téléphone, même Wi-Fi que le PC | `<IP du PC>:8000` (commande `ipconfig`) ; autoriser le port 8000 dans le pare-feu Windows |
| Production | `https://...` (HTTPS obligatoire hors réseau local) |

Valeur par défaut d'une version distribuée : `flutter build apk --dart-define=API_URL=https://votre-serveur`.
Avant publication : configurer la signature Android (sinon la clé de débogage est utilisée).

## Voir la détection
Avec `contribuable1`, déclarer un mois avec un CA très inférieur aux mois précédents : résultat « Écart important », facturation
bloquée, alarme côté inspecteur sur http://localhost:8000. Le contribuable se justifie depuis l'onglet Alarmes.

## Code
`lib/src/api.dart` client HTTP · `session.dart` connexion · `format.dart` montants, périodes · `ui.dart` composants · `pages/` écrans.

Tests : `flutter test`. Chaîne complète sur un serveur de test (dépose deux vraies déclarations) : `outils/verifier_bout_en_bout.dart`.

## Limites
- Le jeton de session reste en mémoire : fermer l'application déconnecte.
- Les messages sont lus quand l'application est ouverte (pas de notification push).

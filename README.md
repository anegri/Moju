# Moju
Jumo like

## Développement

Modifier les sources Flutter dans `lib/` et les tests dans `test/`.
Avec Flutter 3.41.5, exécuter depuis la racine du dépôt

```sh
bash prepare.sh
cd native
flutter analyze
flutter test
flutter run
```

Le dossier native est généré. Conserver les changements dans les sources à la racine.

## Builds cloud

[GitHub Actions](https://github.com/anegri/Moju/actions/workflows/mobile.yml)
lance les tests et les builds à chaque push sur main, sur les pull requests
et à la demande. Ouvrir une exécution puis télécharger les artefacts.

- Moju-android contient un APK de débogage à décompresser et installer sur Android.
- Moju-ios contient une application pour le simulateur Xcode sur Mac.
  Pour un iPhone via TestFlight, il faudra configurer Apple Developer et la signature.

## Essai à plusieurs

1. Activer le partage de connexion sur un téléphone, puis connecter les autres à son Wi-Fi. Un routeur Wi-Fi commun convient aussi.
2. Sur le téléphone hôte, choisir **Créer une table**. Autoriser le réseau local et garder Moju ouvert au premier plan.
3. Sur chaque autre téléphone, saisir l’adresse IPv4 de l’hôte sur ce réseau et le code affiché. Choisir **Rejoindre**. Si plusieurs adresses apparaissent, essayer celle du réseau partagé. Sur un hotspot, elle correspond généralement à la passerelle Wi-Fi.
4. À partir de deux joueurs et jusqu’à huit, l’hôte peut choisir **Distribuer 5 cartes**. Chaque joueur touche **Voir ma main**, puis **Masquer ma main**.
5. Pour recommencer, fermer la table et en créer une autre. Le départ d’un invité annule la distribution en cours.

Le prototype utilise 52 cartes classiques. Il ne gère pas encore les tours ou le score.
Chaque invité reçoit uniquement ses cartes. L’hôte effectue la distribution et conserve le paquet en mémoire.
Utiliser un réseau de confiance. Les échanges WebSocket sur TCP 8732 ne sont pas chiffrés.
Si la connexion échoue, vérifier les permissions et l’isolation des clients Wi-Fi.

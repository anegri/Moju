# Moju

## Héberger sur un téléphone, jouer dans le navigateur

1. Installer l’APK de test **Moju-android** sur le téléphone hôte. Les autres joueurs ont seulement besoin de leur navigateur.
2. Dans Moju, choisir **Créer une table** et autoriser l’accès au réseau local. La 4G/5G seule ne suffit pas. Si aucun réseau local n’est disponible, Moju attend et propose les réglages sur Android. Activer le partage de connexion et y connecter les invités, ou rejoindre le même Wi-Fi. Revenir dans Moju pour afficher le QR code. Si plusieurs adresses apparaissent, choisir celle du Wi-Fi utilisé par les invités.
3. Chaque invité scanne le QR code avec son appareil photo. On peut aussi ouvrir l’adresse affichée (par exemple `http://192.168.1.12:8732`) puis saisir les six chiffres.
4. À partir de trois joueurs et jusqu’à huit, hôte compris, toucher **Distribuer · 3 à 8 joueurs**. Chaque invité retrouve sa main privée dans son onglet.

Garder Moju au premier plan sur l’hôte. En cours de partie, une coupure côté navigateur suspend le jeu pendant au maximum 60 secondes. Revenir au même onglet pour récupérer sa place. Une déconnexion prolongée ou un départ volontaire ramène la table au salon.

Le téléphone fournit lui-même la page, les images et le jeu, sans ordinateur ni Internet. Les échanges HTTP et WebSocket ne sont pas chiffrés. Utiliser un réseau de confiance où les appareils peuvent communiquer. Si le QR code ne fonctionne pas, essayer l’adresse en HTTP, vérifier le réseau choisi et l’isolation des clients Wi-Fi. Ne pas exposer le port 8732 sur Internet.

## Variante avec un ordinateur hôte

1. Télécharger le serveur **Moju-Web** pour son ordinateur depuis [GitHub Actions](https://github.com/anegri/Moju/actions/workflows/web.yml), puis extraire toute l’archive. Garder le dossier `web` à côté du programme.
2. Sur Windows, lancer `Moju.exe`. Sur Linux x64 ou Mac Apple Silicon, ouvrir un terminal dans le dossier, lancer `chmod +x Moju`, puis `./Moju`. Ces exécutables de test ne sont pas signés.
3. Sur un premier téléphone, ouvrir dans son navigateur l’adresse **Wi-Fi** affichée par le serveur, avec `http://` et le port `:8092`. Créer une table.
4. Les autres joueurs scannent le QR code ou ouvrent la même adresse et saisissent les six chiffres. Tous les joueurs de cette table passent par le navigateur. Distribuer dès que les 3 à 8 joueurs sont là.

Garder le programme et les onglets ouverts. Les cartes restent privées par navigateur. La fermeture d’un onglet, une actualisation ou une perte du Wi-Fi peut interrompre la partie. Les échanges ne sont pas chiffrés. Utiliser un réseau local de confiance sans isolation des appareils et ne pas ouvrir le port sur Internet. Le serveur stocke l’ordre et la position de la pioche dans `pioche.txt`. Aucune connexion Internet n’est nécessaire après le téléchargement.

Pour compiler depuis les sources, exécuter `bash prepare.sh` puis, dans `native`, `flutter build web --no-web-resources-cdn` et `dart run bin/server.dart`. Les variables `BIND` et `PORT` permettent de changer l’adresse d’écoute et le port.


## Développement

Modifier les sources Flutter dans `lib/`, le client web des invités dans `guest/` et les tests dans `test/`.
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

## Essai à plusieurs dans les applications natives

1. Activer le partage de connexion sur un téléphone, puis connecter les autres à son Wi-Fi. Un routeur Wi-Fi commun convient aussi.
2. Sur le téléphone hôte, choisir **Créer une table**. Autoriser le réseau local et garder Moju ouvert au premier plan.
3. Sur chaque autre téléphone, saisir l’adresse IPv4 de l’hôte sur ce réseau et le code affiché. Choisir **Rejoindre**. Si plusieurs adresses apparaissent, essayer celle du réseau partagé. Sur un hotspot, elle correspond généralement à la passerelle Wi-Fi.
4. À partir de trois joueurs et jusqu’à huit, l’hôte peut choisir **Distribuer · 3 à 8 joueurs**. Chaque joueur touche **Voir ma main**, puis **Masquer ma main**.
5. Pour recommencer, fermer la table et en créer une autre. Le départ d’un invité annule la partie en cours.

La partie dure quatre manches. Utiliser la même version sur tous les téléphones.

## Catalogue et tirage

Le [catalogue](lib/catalog.dart) contient 1 000 cartes et 2 000 indices distincts, dont huit cartes d’exemple. Il y a 750 bleues, 125 jaunes et 125 rouges. Chaque main de départ comporte une ou deux cartes de pouvoir, également utilisables comme mots ordinaires.

Les deux mots d’une carte offrent deux pistes au choix. Par exemple, avec « Koala / Moderne », on peut jouer « Koala » face à « Australie » et tenter « Eucalyptus », ou « Moderne » face à « Téléphone » et tenter « Smartphone ». Les réponses sont libres.

Chaque main initiale puise dans cinq familles. Une carte propose généralement une qualité et un animal ou un aliment, une autre une action et un lieu. Les trois autres mêlent nature et objets, loisirs et personnages, catégories et vie quotidienne.

La pioche avance à chaque distribution et chaque pénalité. Sa position et son ordre sont mémorisés localement sur le téléphone qui crée la table, y compris pour le solo. Le premier cycle parcourt les 1 000 cartes sans répétition. Au renouvellement, les 500 dernières cartes sont gardées pour la deuxième moitié du cycle suivant. Changer d’hôte, effacer les données ou désinstaller l’application change l’historique utilisé. Aucun compte n’est nécessaire.
Chaque invité reçoit uniquement ses cartes. L’hôte effectue la distribution et conserve le paquet en mémoire.
Utiliser un réseau de confiance. Les échanges WebSocket sur TCP 8732 ne sont pas chiffrés.
Si la connexion échoue, vérifier les permissions et l’isolation des clients Wi-Fi.

## Jouer à Moju

Révélez vos cartes, touchez un mot et annoncez-le. Le premier autre téléphone à faire parvenir une réponse à la table complète la paire. Sans réponse, choisissez « Personne ne complète ». Le joueur qui a engagé remplace sa carte.

Avant le décompte, les spectateurs peuvent miser une rouge sur un désaccord. Lancez le décompte, comptez à voix haute et dites ensemble un mot qui relie les deux indices. Les spectateurs peuvent jouer une jaune en donnant leur réponse en même temps. Les cartes de couleur restent jouables comme mots ordinaires.

L’hôte ferme les réponses, coche les jaunes qui ont trouvé le mot commun puis valide le résultat du duo. Les deux joueurs doivent laisser quelqu’un d’autre engager le tour suivant. En fin de manche, le partenaire qui a réussi la dernière connexion gagne aussi. Le plus petit cumul de pénalités après quatre manches gagne.

Conventions du prototype pour les cas ambigus

- Un pouvoir par spectateur et par tentative. Avec plusieurs jaunes, les deux joueurs piochent une seule fois chacun. Chaque pari est évalué séparément.
- Un joueur qui termine par un pouvoir gagne individuellement, avec égalité possible.
- Quand la pioche est vide, la défausse est mélangée à nouveau.

## Test sur un seul téléphone

Choisir **Tester en solo** depuis l’accueil. Aucune connexion réseau ne s’ouvre.
Tu es J1. Touche un mot pour engager, puis attends la réponse de J2 ou J3.
Quand tu ne peux pas engager, un joueur simulé commence automatiquement.
**Faire jouer J2** ou **Faire jouer J3** permet aussi de les laisser former le duo pour essayer les pouvoirs.
Les joueurs simulés choisissent des cartes, sans analyser les mots ni écouter le micro.
Décide du résultat oral en choisissant **Même mot** ou **Mots différents**.
Le décompte, les restrictions de jeu, les pénalités et les quatre manches utilisent le même moteur qu'à plusieurs.

## Identité et version

Les crédits et la version de l’application proviennent de `lib/version.dart`.
Le script de préparation reporte la version et le numéro de build dans le projet Flutter généré.
Après modification de `assets/pico.svg`, exécuter `bash make-icons.sh` avec Inkscape et ImageMagick, puis conserver les fichiers générés dans Git.
La police Lilita One est accompagnée de sa licence dans `assets/OFL.txt`.

Les builds Android de test peuvent être signés avec une clé de débogage différente à chaque compilation. En cas de conflit de signature, désinstaller l’ancien APK de test avant d’installer le nouveau. Cette opération supprime les données locales de l’application.

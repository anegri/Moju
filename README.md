# Moju
Jumo like

## Développement

Modifier les sources Flutter dans `lib/` et les tests dans `test/`.
Avec Flutter stable, exécuter depuis la racine du dépôt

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

import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:moju/catalog.dart' show families;
import 'package:moju/deck.dart';
import 'package:moju/game.dart';
import 'package:moju/history.dart';
import 'package:moju/solo.dart';
import 'package:moju/table.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('1000 cartes et 2000 indices courts sans doublon', () {
    expect(pack, hasLength(1000));
    final seen = <String>{};
    for (final group in families) {
      expect(group, hasLength(200));
      for (final sign in ['+', '-']) {
        expect(group.where((c) => power(c) == sign), hasLength(25));
      }
      for (final c in group) {
        expect(words(c), hasLength(2));
        for (final word in words(c)) {
          expect(word.trim(), isNotEmpty);
          expect(word.length, lessThanOrEqualTo(14), reason: word);
          final key = word
              .toLowerCase()
              .replaceAll(RegExp('[éèêë]'), 'e')
              .replaceAll(RegExp('[âà]'), 'a')
              .replaceAll(RegExp('[îï]'), 'i')
              .replaceAll('ô', 'o')
              .replaceAll(RegExp('[ùû]'), 'u')
              .replaceAll('ç', 'c')
              .replaceAll('œ', 'oe')
              .replaceAll(RegExp('[^a-z]'), '');
          expect(seen.add(key), isTrue, reason: word);
        }
      }
    }
    expect(seen, hasLength(2000));
  });

  test('Plusieurs cycles et reprises, y compris au milieu d’une main', () {
    String? state;
    final last = <String, int>{};
    var index = 0;
    final labels = {
      for (int i = 0; i < families.length; i++)
        for (final c in families[i]) c: i,
    };
    for (int round = 0; round < 300; round++) {
      final deck = Deck(
        saved: state,
        onSave: (s) => state = s,
        random: Random(round),
      );
      final available = pack.toSet();
      for (int i = 0; i < 3 + round % 6; i++) {
        final hand = List.generate(5, (_) => deck.take(available));
        expect(hand.map((c) => labels[c]).toSet(), hasLength(5));
        expect(
          hand.where((c) => power(c) != '').length,
          inInclusiveRange(1, 2),
        );
        for (final card in hand) {
          expect(index - (last[card] ?? -10000), greaterThan(500));
          last[card] = index++;
        }
      }
      for (int i = 0; i < round % 11; i++) {
        final card = deck.take(available);
        expect(index - (last[card] ?? -10000), greaterThan(500));
        last[card] = index++;
      }
      deck.checkpoint();
      expect(state, isNotNull);
    }
  });

  test(
    'La pioche suit le téléphone hôte et survit à la fermeture du solo',
    () async {
      SharedPreferences.setMockInitialValues({});
      final deck = await loadDeck();
      final solo = Solo((_) {}, deck: deck)..deal();
      final cards = solo.game.hands.expand((h) => h).toSet();
      solo.close();
      await Future<void>.delayed(Duration.zero);
      final table = TableServer((_) {}, deck: await loadDeck());
      table.game.start(5);
      cards.addAll(table.game.hands.expand((h) => h));
      expect(cards, hasLength(40));
      table.close();
    },
  );

  test('Vingt-cinq distributions à huit joueurs avant le premier retour', () {
    final deck = Deck(saved: 'ancienne version');
    final seen = <String>{};
    for (int i = 0; i < 25; i++) {
      final g = Game(deck: deck)..start(8);
      seen.addAll(g.hands.expand((h) => h));
      expect(seen, hasLength((i + 1) * 40));
    }
  });
  test('Une mise à jour commence par les 360 cartes inédites', () {
    final pools = [
      for (final f in families)
        [
          for (final special in [false, true])
            [
              for (int i = 0; i < 128; i++)
                if (power(f[i]).isNotEmpty == special) i,
            ],
        ],
    ];
    final ids = [
      for (int i = 0; i < 640; i++)
        (i % 5) * 128 + pools[i % 5][i % 4 == 0 ? 1 : 0].removeLast(),
    ];
    final deck = Deck(saved: [97, ...ids].join(','));
    final available = pack.toSet();
    final added = List.generate(360, (_) => deck.take(available));
    expect(
      added.toSet().containsAll(families.expand((f) => f.skip(128))),
      isTrue,
    );
    expect(available.length, 640);
  });
}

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
  test('640 cartes et 1280 indices courts sans doublon', () {
    expect(pack, hasLength(640));
    final seen = <String>{};
    for (final group in families) {
      expect(group, hasLength(128));
      for (final sign in ['+', '-']) {
        expect(group.where((c) => power(c) == sign), hasLength(16));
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
    expect(seen, hasLength(1280));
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
          expect(index - (last[card] ?? -10000), greaterThan(320));
          last[card] = index++;
        }
      }
      for (int i = 0; i < round % 11; i++) {
        final card = deck.take(available);
        expect(index - (last[card] ?? -10000), greaterThan(320));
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

  test('Seize distributions à huit joueurs avant le premier retour', () {
    final deck = Deck(saved: 'ancienne version');
    final seen = <String>{};
    for (int i = 0; i < 16; i++) {
      final g = Game(deck: deck)..start(8);
      seen.addAll(g.hands.expand((h) => h));
      expect(seen, hasLength((i + 1) * 40));
    }
  });
}

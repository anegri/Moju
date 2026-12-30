import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:moju/game.dart';
import 'package:moju/table.dart';

void main() {
  test('Le client refuse une main inconnue et les états incomplets', () {
    final g = Game()..start(8);
    final s = {'count': 8, 'seat': 2, ...g.view(1)};
    expect(decodeTable(jsonEncode(s)), s);
    for (final invalid in [
      {
        'hand': [''],
      },
      {
        'shown': [4],
      },
      {'scores': []},
      {
        'bets': {'?': '+'},
      },
      {'solo': true},
      {'seat': 9},
    ]) {
      expect(
        () => decodeTable(jsonEncode({...s, ...invalid})),
        throwsFormatException,
      );
    }
  });
  test('Un doublon tardif ne peut pas compléter la première carte', () {
    final g = Game()..start(3);
    final first = g.view(0);
    final msg = {'phase': 'open', 'turn': 1, 'side': 1, 'action': 'play'};
    expect(g.act(0, {...msg, 'card': g.hands.first.first}), isTrue);
    expect(g.act(1, {...msg, 'card': g.hands[1].first}), isFalse);
    expect(first['hand'], hasLength(5));
    expect(g.hands[1], hasLength(5));
    expect(g.pair, [0]);
  });
  test('La pioche est renouvelée sans perdre ou dupliquer de carte', () {
    final g = Game()..start(8);
    for (int i = 0; i < pack.length + 20; i++) {
      final p = i % 8;
      expect(
        g.act(p, {
          'turn': g.turn,
          'phase': 'open',
          'action': 'play',
          'card': g.hands[p].first,
          'side': 0,
        }),
        isTrue,
      );
      expect(
        g.act(p, {'turn': g.turn, 'phase': 'reply', 'action': 'pass'}),
        isTrue,
      );
      final cards = [...g.hands.expand((h) => h), ...g.pile, ...g.discard];
      expect(cards.length, pack.length);
      expect(cards.toSet().containsAll(pack), isTrue);
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:moju/game.dart';

void main() {
  late Game g;
  setUp(() => g = Game()..start(4));
  bool move(int i, String a, {int? id}) => g.act(i, {
    'turn': g.turn,
    'phase': g.phase,
    'action': a,
    'id': id,
    'side': 0,
    'card': g.hands[i].firstOrNull,
  });
  void pair() {
    expect(move(0, 'play'), isTrue);
    expect(move(0, 'play'), isFalse);
    expect(move(1, 'play'), isTrue);
  }

  test('Connexion et blocage des deux joueurs', () {
    pair();
    move(2, 'count');
    move(0, 'stop');
    expect(move(1, 'yes'), isFalse);
    move(0, 'yes');
    expect(g.hands[0], hasLength(4));
    expect(move(1, 'play'), isFalse);
    expect(move(2, 'play'), isTrue);
    expect(move(2, 'pass'), isTrue);
    expect(g.hands[2], hasLength(5));
  });
  test('Pouvoirs simultanés', () {
    pair();
    g.hands[2][0] = '-Sydney/En L';
    g.hands[3][0] = '+Tennis/Langue';
    expect(move(3, 'bet'), isFalse);
    move(2, 'bet');
    move(0, 'count');
    move(3, 'bet');
    move(0, 'stop');
    move(0, 'check', id: 3);
    move(0, 'yes');
    expect(g.hands.map((h) => h.length), [5, 5, 6, 4]);
  });
  test('Quatre manches et victoire partagée', () {
    for (var r = 1; r <= 4; r++) {
      g.hands[0].length = 1;
      pair();
      move(0, 'count');
      move(0, 'stop');
      move(0, 'yes');
      expect(g.phase, 'end');
      expect(g.scores, [0, 0, r * 5, r * 5]);
      g.start(4);
    }
    expect(g.round, 1);
    expect(g.scores, [0, 0, 0, 0]);
  });
}

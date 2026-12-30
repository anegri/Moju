import 'deck.dart';
import 'dart:async';
import 'game.dart';

/// The user is J1 and also judges the spoken answers. Simulated players
/// only select cards. They never see the user's hand or score the answer.
class Solo {
  Solo(this.update, {Deck? deck}) : game = Game(deck: deck);
  final void Function(Data) update;
  final Game game;
  Timer? _timer;
  int _next = 1;

  void deal() {
    game.start(3);
    _publish();
  }

  int? get bot {
    if (game.phase != 'open' && game.phase != 'reply') return null;
    final excluded = game.phase == 'open' ? game.blocked : game.pair;
    for (final id in [_next, 3 - _next]) {
      if (!excluded.contains(id)) return id;
    }
    return null;
  }

  void _publish() {
    _timer?.cancel();
    final automatic =
        game.phase == 'open' && game.blocked.contains(0) ||
        game.phase == 'reply' && game.pair.contains(0);
    update({
      ...game.view(0),
      'seat': 1,
      'count': 3,
      'solo': true,
      'bot': bot == null ? null : bot! + 1,
      'automatic': automatic,
    });
    if (automatic) _timer = Timer(const Duration(milliseconds: 1400), _play);
  }

  void _play() {
    final id = bot;
    if (id == null) return;
    if (game.act(id, {
      'action': 'play',
      'turn': game.turn,
      'phase': game.phase,
      'card': game.hands[id].first,
      'side': game.turn % 2,
    })) {
      _next = 3 - id;
      _publish();
    }
  }

  void command(Data m) {
    if (m['turn'] != game.turn || m['phase'] != game.phase) return;
    if (m['action'] == 'bot') {
      _play();
    } else if (game.act(0, m)) {
      _publish();
    }
  }

  void close() => _timer?.cancel();
}

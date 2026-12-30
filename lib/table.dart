import 'deck.dart';
import 'game.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

class TableServer {
  TableServer(this.onState, {Deck? deck}) : game = Game(deck: deck);
  final void Function(Map<String, dynamic>) onState;
  final code = (100000 + Random.secure().nextInt(900000)).toString();
  final peers = <WebSocket>[];
  HttpServer? server;
  Game game;
  bool closed = false;

  Future<void> start() async {
    final listener = await HttpServer.bind(InternetAddress.anyIPv4, 8732);
    server = listener;
    if (closed) {
      await listener.close(force: true);
      return;
    }
    listener.listen(accept);
    publish();
  }

  Future<void> accept(HttpRequest request) async {
    if (!WebSocketTransformer.isUpgradeRequest(request) ||
        request.headers['origin'] != null) {
      request.response.statusCode = 403;
      await request.response.close();
      return;
    }
    WebSocket socket;
    try {
      socket = await WebSocketTransformer.upgrade(request);
    } catch (_) {
      return;
    }
    if (closed ||
        request.uri.path != '/$code' ||
        game.round > 0 ||
        peers.length >= 7) {
      await socket.close(1008, 'Code incorrect ou table fermée');
      return;
    }
    peers.add(socket);
    socket.pingInterval = const Duration(seconds: 10);
    socket.listen(
      (data) {
        if (closed || data is! String || data.length > 512) return;
        final index = peers.indexOf(socket);
        if (index < 0) return;
        try {
          final m = jsonDecode(data);
          if (m is Data && game.act(index + 1, m)) publish();
        } on FormatException {
          return;
        }
      },
      onError: (Object _) {},
      onDone: () {
        if (!closed && peers.remove(socket)) {
          game = Game(deck: game.deck);
          publish();
        }
      },
    );
    publish();
  }

  void deal() {
    game.start(peers.length + 1);
    publish();
  }

  void command(Data m) {
    if (game.act(0, m)) publish();
  }

  void publish() {
    Map<String, dynamic> state(int index) => {
      'seat': index + 1,
      'count': peers.length + 1,
      ...game.view(index),
    };
    onState(state(0));
    for (var i = 0; i < peers.length; i++) {
      peers[i].add(jsonEncode(state(i + 1)));
    }
  }

  void close() {
    closed = true;
    server?.close(force: true);
    for (final socket in peers) {
      socket.close();
    }
  }
}

/// Only pass a well-formed public state and a single private hand to the UI.
Data decodeTable(Object? raw) {
  const invalid = FormatException('État de table incompatible');
  if (raw is! String || raw.length > 8192) throw invalid;
  final s = jsonDecode(raw);
  if (s is! Data) throw invalid;
  bool number(dynamic v, int min, int max) => v is int && v >= min && v <= max;
  final n = s['count'];
  if (!number(n, 1, 8) ||
      !number(s['seat'], 1, n) ||
      !number(s['round'], 0, 4) ||
      !number(s['turn'], 0, 0x7fffffff) ||
      !const [
        'lobby',
        'open',
        'reply',
        'red',
        'yellow',
        'judge',
        'end',
      ].contains(s['phase']) ||
      s['note'] is! String ||
      s['bets'] is! Data ||
      s.containsKey('solo') ||
      s.containsKey('hands')) {
    throw invalid;
  }
  bool list(String key, int max, bool Function(dynamic) valid) {
    final values = s[key];
    return values is List && values.length <= max && values.every(valid);
  }

  if (!list('hand', pack.length, pack.contains) ||
      !list('shown', 2, (v) => v is String && v.length < 64) ||
      !list('scores', n, (v) => number(v, 0, 4 * pack.length)) ||
      s['scores'].length != (s['phase'] == 'lobby' ? 0 : n)) {
    throw invalid;
  }
  for (final key in ['pair', 'blocked', 'correct']) {
    if (!list(key, n, (v) => number(v, 0, n - 1))) throw invalid;
  }
  for (final e in (s['bets'] as Data).entries) {
    if (!number(int.tryParse(e.key), 0, n - 1) ||
        !['+', '-'].contains(e.value)) {
      throw invalid;
    }
  }
  return s;
}

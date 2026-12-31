import 'deck.dart';
import 'game.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

bool privateAddress(InternetAddress address) {
  final b = address.rawAddress;
  return b.length == 4 &&
      (address.isLoopback ||
          b[0] == 10 ||
          b[0] == 192 && b[1] == 168 ||
          b[0] == 172 && b[1] >= 16 && b[1] <= 31 ||
          b[0] == 169 && b[1] == 254);
}

class _Seat {
  _Seat(this.key);
  final String? key;
  WebSocket? socket;
  Timer? expiry;
}

class TableServer {
  TableServer(
    this.onState, {
    Deck? deck,
    this.grace = const Duration(seconds: 60),
  }) : game = Game(deck: deck);
  final void Function(Data) onState;
  final Duration grace;
  final code = (100000 + Random.secure().nextInt(900000)).toString();
  final _peers = <_Seat>[];
  HttpServer? server;
  Game game;
  bool closed = false;
  Map<String, List<int>> _files = const {};
  static const assets = {
    '/': ('assets/guest/index.html', 'text/html; charset=utf-8'),
    '/style.css': ('assets/guest/style.css', 'text/css; charset=utf-8'),
    '/app.js': ('assets/guest/app.js', 'text/javascript; charset=utf-8'),
    '/pico.png': ('assets/pico.png', 'image/png'),
    '/Lilita.ttf': ('assets/Lilita.ttf', 'font/ttf'),
  };
  String get address => 'http://${server!.address.address}:${server!.port}';
  String get invitation => '$address/#$code';
  bool get paused => _peers.any((p) => p.socket == null);

  Future<void> start({
    InternetAddress? bind,
    int port = 8732,
    Map<String, List<int>> files = const {},
  }) async {
    final ip = bind ?? InternetAddress.loopbackIPv4;
    if (!privateAddress(ip)) throw const SocketException('Adresse non locale');
    _files = files;
    final listener = await HttpServer.bind(ip, port);
    server = listener;
    if (closed) {
      await listener.close(force: true);
      return;
    }
    listener.listen(accept);
    publish();
  }

  Future<void> accept(HttpRequest request) async {
    try {
      final info = request.connectionInfo;
      final origins = request.headers['origin'];
      if (closed ||
          info == null ||
          !privateAddress(info.remoteAddress) ||
          request.headers.host != server!.address.address ||
          request.method != 'GET' ||
          (origins != null &&
              (origins.length != 1 || origins.first != address))) {
        request.response.statusCode = 403;
        await request.response.close();
        return;
      }
      if (!WebSocketTransformer.isUpgradeRequest(request)) {
        final path = request.uri.path;
        final data = _files[path];
        final response = request.response;
        if (data == null || !assets.containsKey(path)) {
          response.statusCode = 404;
        } else {
          response.headers
            ..set('Content-Type', assets[path]!.$2)
            ..set('Cache-Control', 'no-store')
            ..set('X-Content-Type-Options', 'nosniff')
            ..set('Referrer-Policy', 'no-referrer')
            ..set(
              'Content-Security-Policy',
              "default-src 'self'; connect-src 'self' ws://${server!.address.address}:${server!.port}; frame-ancestors 'none'; base-uri 'none'",
            );
          response.add(data);
        }
        await response.close();
        return;
      }
      final socket = await WebSocketTransformer.upgrade(request);
      final resume = request.uri.queryParameters['resume'];
      final existing = resume == null
          ? null
          : _peers.where((p) => p.key == resume).firstOrNull;
      if (closed ||
          request.uri.path != '/$code' ||
          (resume != null && existing == null) ||
          (existing == null && (game.round > 0 || _peers.length >= 7))) {
        await socket.close(
          1008,
          'Code incorrect, table pleine ou partie en cours',
        );
        return;
      }
      final browser = origins != null;
      final key = browser
          ? base64Url.encode(List.generate(24, (_) => _entropy.nextInt(256)))
          : null;
      final seat = existing ?? _Seat(key);
      if (existing == null) _peers.add(seat);
      seat.expiry?.cancel();
      final previous = seat.socket;
      seat.socket = socket;
      previous?.close(4001, 'Session reprise');
      socket.pingInterval = const Duration(seconds: 12);
      socket.listen(
        (data) {
          if (closed ||
              seat.socket != socket ||
              data is! String ||
              data.length > 512) {
            return;
          }
          final index = _peers.indexOf(seat);
          if (index < 0) return;
          try {
            final m = jsonDecode(data);
            if (m is! Data) return;
            if (m['action'] == 'leave') {
              _remove(seat);
              socket.close(1000);
            } else if (!paused && game.act(index + 1, m)) {
              publish();
            }
          } on FormatException {
            return;
          }
        },
        onError: (Object _) {},
        onDone: () {
          if (closed || seat.socket != socket) return;
          seat.socket = null;
          if (seat.key == null || game.round == 0) {
            _remove(seat);
          } else {
            seat.expiry = Timer(grace, () => _remove(seat));
            publish();
          }
        },
      );
      publish();
    } on Exception {
      // A browser may cancel a request, for example when it refreshes.
      try {
        await request.response.close();
      } on Exception {
        return;
      }
    }
  }

  static final _entropy = Random.secure();
  void _remove(_Seat seat) {
    if (closed || !_peers.remove(seat)) return;
    seat.expiry?.cancel();
    seat.socket = null;
    game = Game(deck: game.deck);
    publish();
  }

  void deal() {
    if (closed || paused) return;
    game.start(_peers.length + 1);
    publish();
  }

  void command(Data m) {
    if (!closed && !paused && game.act(0, m)) publish();
  }

  void publish() {
    Data state(int index) => {
      'seat': index + 1,
      'count': _peers.length + 1,
      if (paused)
        'waiting': [
          for (var i = 0; i < _peers.length; i++)
            if (_peers[i].socket == null) i + 2,
        ],
      ...game.view(index),
    };
    onState(state(0));
    for (var i = 0; i < _peers.length; i++) {
      final seat = _peers[i];
      seat.socket?.add(
        jsonEncode({...state(i + 1), if (seat.key != null) 'resume': seat.key}),
      );
    }
  }

  void close() {
    closed = true;
    server?.close(force: true);
    for (final seat in _peers) {
      seat.expiry?.cancel();
      seat.socket?.close(1000, 'Table fermée');
    }
    _peers.clear();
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

  if (s.containsKey('waiting') &&
      !list('waiting', n - 1, (v) => number(v, 2, n))) {
    throw invalid;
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

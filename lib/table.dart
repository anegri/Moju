import 'game.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

class TableServer {
  TableServer(this.onState);
  final void Function(Map<String, dynamic>) onState;
  final code = (100000 + Random.secure().nextInt(900000)).toString();
  final peers = <WebSocket>[];
  HttpServer? server;
  Game game = Game();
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
        request.headers.value('origin') != null) {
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
          game = Game();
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

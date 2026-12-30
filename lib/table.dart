import 'dart:convert';
import 'dart:io';
import 'dart:math';

class TableServer {
  TableServer(this.onState);
  final void Function(Map<String, dynamic>) onState;
  final code = (100000 + Random.secure().nextInt(900000)).toString();
  final peers = <WebSocket>[];
  HttpServer? server;
  List<String> deck = [];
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
    if (closed || request.uri.path != '/$code' ||
        deck.isNotEmpty || peers.length >= 7) {
      await socket.close(1008, 'Code incorrect ou table fermée');
      return;
    }
    peers.add(socket);
    socket.pingInterval = const Duration(seconds: 10);
    socket.listen((_) {}, onError: (Object _) {}, onDone: () {
      if (!closed && peers.remove(socket)) {
        deck = [];
        publish();
      }
    });
    publish();
  }

  void deal() {
    if (peers.isEmpty || deck.isNotEmpty) return;
    deck = [
      for (final suit in ['♥', '♦', '♣', '♠'])
        for (final rank in 'A 2 3 4 5 6 7 8 9 10 V D R'.split(' '))
          '$rank$suit',
    ]..shuffle(Random.secure());
    publish();
  }

  void publish() {
    Map<String, dynamic> state(int index) => {
      'seat': index + 1,
      'count': peers.length + 1,
      'hand': deck.isEmpty ? <String>[] : deck.sublist(index*5, index*5+5),
    };
    onState(state(0));
    for (var i = 0; i < peers.length; i++) {
      peers[i].add(jsonEncode(state(i+1)));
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

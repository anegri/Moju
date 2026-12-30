import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:moju/deck.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import '../bin/server.dart' as web;

void main() {
  test('À huit, fermer la table libère tous les navigateurs', () async {
    web.deck = Deck();
    final server = await io.serve(
      webSocketHandler(web.connect),
      InternetAddress.loopbackIPv4,
      0,
    );
    addTearDown(() => server.close(force: true));
    final players = <WebSocket>[];
    final closed = <Future<void>>[];
    String invite = 'new';
    for (int i = 1; i <= 8; i++) {
      final ws = await WebSocket.connect('ws://127.0.0.1:${server.port}/table');
      players.add(ws);
      final ready = Completer<String>();
      final done = Completer<void>();
      closed.add(done.future);
      ws.listen((msg) {
        if (!ready.isCompleted) ready.complete(jsonDecode(msg)['room']);
      }, onDone: done.complete);
      ws.add(invite);
      invite = await ready.future.timeout(const Duration(seconds: 3));
    }
    expect(web.rooms[invite]?.players, hasLength(8));
    await players.first.close();
    await Future.wait(closed).timeout(const Duration(seconds: 4));
    expect(web.rooms, isEmpty);
  });
}

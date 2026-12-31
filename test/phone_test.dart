import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:moju/game.dart';
import 'package:moju/table.dart';

void main() {
  test(
    'Le téléphone sert uniquement les fichiers du jeu sur son réseau',
    () async {
      final server = TableServer((_) {});
      addTearDown(server.close);
      await server.start(
        port: 0,
        files: {
          for (final entry in TableServer.assets.entries)
            entry.key: await File(entry.value.$1).readAsBytes(),
        },
      );
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      for (final path in [...TableServer.assets.keys, '/catalog.dart']) {
        final req = await client.getUrl(Uri.parse('${server.address}$path'));
        final res = await req.close();
        expect(res.statusCode, path == '/catalog.dart' ? 404 : 200);
        if (res.statusCode == 200) {
          expect(
            res.headers.value('content-type'),
            TableServer.assets[path]!.$2,
          );
          expect(await res.expand((s) => s).length, greaterThan(0));
        } else {
          await res.drain<void>();
        }
      }
      await expectLater(
        WebSocket.connect(
          server.invitation.replaceFirst('http', 'ws').replaceFirst('#', ''),
          headers: {'Origin': 'https://example.org'},
        ),
        throwsA(isA<WebSocketException>()),
      );
    },
  );

  test('Sept invités, mains privées et reprise après déconnexion', () async {
    late Data local;
    final pause = Completer<void>();
    final server = TableServer((s) {
      local = s;
      if (s.containsKey('waiting') && !pause.isCompleted) pause.complete();
    });
    addTearDown(server.close);
    await server.start(port: 0);
    final url = '${server.address.replaceFirst('http', 'ws')}/${server.code}';
    Future<WebSocket> join([String suffix = '']) async {
      final socket = await WebSocket.connect(
        '$url$suffix',
        headers: {'Origin': server.address},
      );
      addTearDown(() async {
        await socket.close();
      });
      return socket;
    }

    final sockets = [for (var i = 0; i < 7; i++) await join()];
    final players = sockets
        .map((socket) => StreamIterator(socket.map(decodeTable)))
        .toList();
    Future<Data> dealt(StreamIterator<Data> stream) async {
      while (await stream.moveNext()) {
        if (stream.current['phase'] == 'open') return stream.current;
      }
      throw StateError('Déconnexion avant distribution');
    }

    server.deal();
    final states = await Future.wait(players.map(dealt));
    expect(local.containsKey('resume'), isFalse);
    expect(states.map((s) => s['resume']).toSet(), hasLength(7));
    final hands = [
      for (final s in [local, ...states]) s['hand'] as List,
    ];
    expect(hands, everyElement(hasLength(5)));
    expect(hands.expand((h) => h).toSet(), hasLength(40));
    await sockets.first.close();
    await pause.future.timeout(const Duration(seconds: 4));
    expect(local['waiting'], [2]);
    final resumed = await join('?resume=${states.first['resume']}');
    final state = await dealt(StreamIterator(resumed.map(decodeTable)));
    expect(state['seat'], 2);
    expect(state['hand'], states.first['hand']);
    expect(state['count'], 8);
    expect(server.paused, isFalse);
  });
}

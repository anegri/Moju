import 'package:moju/deck.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:moju/game.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_static/shelf_static.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

late final Deck deck;
final rooms = <String, Room>{};
final random = Random.secure();

class Room {
  Room(this.code);
  final String code;
  final players = <WebSocketChannel>[];
  Game game = Game(deck: deck);

  void publish() {
    for (var i = 0; i < players.length; i++) {
      players[i].sink.add(
        jsonEncode({
          'seat': i + 1,
          'count': players.length,
          'room': code,
          ...game.view(i),
        }),
      );
    }
  }

  void command(WebSocketChannel ws, Data m) {
    final seat = players.indexOf(ws);
    if (seat < 0) return;
    if (seat == 0 && m['action'] == 'deal' && m['turn'] == game.turn) {
      game.start(players.length);
      publish();
    } else if (game.act(seat, m)) {
      publish();
    }
  }

  void leave(WebSocketChannel ws) {
    if (players.isEmpty || !players.contains(ws)) return;
    if (players.first == ws) {
      rooms.remove(code);
      // Closing a sink can synchronously trigger its onDone callback.
      final guests = players.sublist(1);
      players.clear();
      for (final p in guests) {
        p.sink.close();
      }
    } else {
      players.remove(ws);
      game = Game(deck: game.deck);
      publish();
    }
  }
}

void connect(WebSocketChannel ws, String? protocol) {
  Room? room;
  var closed = false;
  final timeout = Timer(const Duration(seconds: 12), () {
    ws.sink.close();
  });
  void close() {
    if (closed) return;
    closed = true;
    timeout.cancel();
    room?.leave(ws);
    ws.sink.close();
  }

  ws.stream.listen(
    (m) {
      if (closed) return;
      if (m is! String || m.length > 512) {
        close();
        return;
      }
      if (room == null) {
        timeout.cancel();
        if (m == 'new' && rooms.length < 64) {
          String code;
          do {
            code = (100000 + random.nextInt(900000)).toString();
          } while (rooms.containsKey(code));
          room = rooms[code] = Room(code);
        } else {
          room = rooms[m];
        }
        final current = room;
        if (current == null ||
            current.players.length >= 8 ||
            current.game.round != 0) {
          close();
          return;
        }
        current.players.add(ws);
        current.publish();
        return;
      }
      try {
        final data = jsonDecode(m);
        if (data is Data) room!.command(ws, data);
      } on FormatException {
        close();
      }
    },
    onDone: close,
    onError: (Object _) => close(),
  );
}

Future<void> main() async {
  final app = File(Platform.resolvedExecutable).parent;
  final bundled = Directory.fromUri(app.uri.resolve('web/'));
  final root = bundled.existsSync() ? bundled.path : 'build/web';
  final data = File.fromUri(
    (bundled.existsSync() ? app : Directory.current).uri.resolve('pioche.txt'),
  );
  String? saved;
  try {
    if (data.existsSync()) saved = data.readAsStringSync();
  } on FileSystemException {
    stderr.writeln('Historique indisponible.');
  }
  deck = Deck(
    saved: saved,
    onSave: (value) {
      try {
        data.writeAsStringSync(value);
      } on FileSystemException {
        stderr.writeln('Pioche conservée pour cette session uniquement.');
      }
    },
  );
  final files = createStaticHandler(root, defaultDocument: 'index.html');
  final sockets = webSocketHandler(
    connect,
    pingInterval: const Duration(seconds: 25),
  );
  final server = await io.serve(
    (Request req) {
      final info =
          req.context['shelf.io.connection_info'] as HttpConnectionInfo?;
      if (info == null || !local(info.remoteAddress)) {
        return Response.forbidden('Wi-Fi local uniquement');
      }
      if (req.url.path != 'table') return files(req);
      final origin = Uri.tryParse(req.headers['origin'] ?? '');
      if (origin == null ||
          !['https', 'http'].contains(origin.scheme) ||
          origin.authority != req.headers['host']) {
        return Response.forbidden('Origine refusée');
      }
      return sockets(req);
    },
    Platform.environment['BIND'] ?? '0.0.0.0',
    int.parse(Platform.environment['PORT'] ?? '8092'),
  );

  stdout.writeln(
    'MOJU  |  Ouvrez la même adresse sur tous les téléphones du Wi-Fi.',
  );
  final networks = await NetworkInterface.list(type: InternetAddressType.IPv4);
  for (final network in networks) {
    for (final ip in network.addresses.where(local)) {
      if (server.address.address == '0.0.0.0' ||
          server.address.address == ip.address) {
        stdout.writeln(
          '  ${network.name}   http://${ip.address}:${server.port}/',
        );
      }
    }
  }
  stdout.writeln('Gardez cette fenêtre ouverte. Arrêt avec Ctrl+C.');
}

bool local(InternetAddress ip) {
  final b = ip.rawAddress;
  return ip.isLoopback ||
      b.length == 4 &&
          (b[0] == 10 ||
              b[0] == 192 && b[1] == 168 ||
              b[0] == 172 && b[1] >= 16 && b[1] <= 31 ||
              b[0] == 169 && b[1] == 254);
}

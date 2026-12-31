import 'package:flutter/services.dart' show rootBundle;
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'history.dart';
import 'deck.dart';
import 'dart:async';
import 'welcome.dart';
import 'solo.dart';
import 'brand.dart';
import 'game.dart';
import 'board.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'table.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(Moju(deck: await loadDeck()));
}

class Moju extends StatefulWidget {
  const Moju({super.key, this.deck});
  final Deck? deck;
  @override
  State<Moju> createState() => _MojuState();
}

class _MojuState extends State<Moju> {
  late final deck = widget.deck ?? Deck();
  TableServer? host;
  WebSocketChannel? channel;
  String room = '';
  bool get owner => host != null || room.isNotEmpty;

  void finishIntro() {
    if (!intro) return;
    setState(() => intro = false);
    final invite = kIsWeb ? Uri.base.queryParameters['table'] : null;
    if (invite != null && RegExp(r'^\d{6}$').hasMatch(invite)) {
      joining = true;
      code = invite;
      connect(false);
    }
  }

  void deal() {
    if (solo != null) {
      solo!.deal();
    } else if (channel != null) {
      command({'action': 'deal', 'turn': snapshot?['turn']});
    } else {
      host?.deal();
    }
  }

  Future<void> webConnect(bool create) async {
    if (!create && !RegExp(r'^\d{6}$').hasMatch(code.trim())) {
      leave('Vérifie le code à six chiffres.');
      return;
    }
    final uri = Uri.parse(
      '${Uri.base.scheme == "https" ? "wss" : "ws"}://${Uri.base.authority}/table',
    );
    final ws = WebSocketChannel.connect(uri);
    channel = ws;
    void lost() {
      if (mounted && ws == channel) {
        leave('Table indisponible. Vérifie le code et la connexion.');
      }
    }

    handshake = Timer(const Duration(seconds: 10), lost);
    ws.stream.listen(
      (data) {
        if (!mounted || ws != channel) return;
        try {
          final s = decodeTable(data);
          if (create) room = s['room'] as String;
          handshake?.cancel();
          update(s);
        } catch (_) {
          lost();
        }
      },
      onDone: lost,
      onError: (Object _) => lost(),
    );
    await ws.ready;
    if (ws == channel) ws.sink.add(create ? 'new' : code.trim());
  }

  Solo? solo;
  bool intro = true, joining = false;
  Timer? handshake;
  HttpClient? transport;

  void practice() {
    visible = true;
    solo = Solo(update, deck: deck);
    solo!.deal();
  }

  void command(Data m) {
    if (solo != null) {
      solo!.command(m);
    } else if (host != null) {
      host!.command(m);
    } else {
      if (channel != null) {
        channel!.sink.add(jsonEncode(m));
      } else {
        client?.add(jsonEncode(m));
      }
    }
  }

  WebSocket? client;
  String address = '', code = '', message = '';
  bool busy = false, visible = false;
  Map<String, dynamic>? snapshot;

  void update(Map<String, dynamic> state) {
    if (!mounted) return;
    setState(() {
      snapshot = state;
      if (state['phase'] == 'lobby') visible = false;
      busy = false;
      message = '';
    });
  }

  void disconnect() {
    handshake?.cancel();
    room = '';
    final ws = channel;
    channel = null;
    ws?.sink.close();
    solo?.close();
    solo = null;
    if (host != null) unawaited(_screen(false));
    host?.close();
    host = null;
    client?.close();
    client = null;
    transport?.close(force: true);
    transport = null;
  }

  void leave([String reason = '']) {
    disconnect();
    visible = false;
    setState(() {
      snapshot = null;
      message = reason;
      busy = false;
      joining = reason.isNotEmpty && joining;
      if (!joining) address = code = '';
    });
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }

  final navigator = GlobalKey<NavigatorState>();

  Future<void> _screen(bool active) async {
    try {
      await WakelockPlus.toggle(enable: active);
    } on Exception {
      // The room can still run when keeping the screen awake is unavailable.
    }
  }

  Future<void> _openTable() async {
    final networks = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    if (!mounted) return;
    final options = <InternetAddress, String>{
      for (final network in networks)
        if (!RegExp(
          r'^(rmnet|pdp_ip|utun|tun[0-9]|ccmni|v4-rmnet|wwan|ipsec)',
        ).hasMatch(network.name))
          for (final ip in network.addresses)
            if (privateAddress(ip) && !ip.isLoopback) ip: network.name,
    };
    if (options.isEmpty) {
      leave('Active le Wi-Fi ou le partage de connexion puis réessaie.');
      return;
    }
    final ip = options.length == 1
        ? options.keys.first
        : await showDialog<InternetAddress>(
            context: navigator.currentContext!,
            builder: (context) => SimpleDialog(
              title: const Text('Choisis le Wi-Fi ou le point d’accès'),
              children: [
                for (final option in options.entries)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, option.key),
                    child: Text('${option.value}  ·  ${option.key.address}'),
                  ),
              ],
            ),
          );
    if (!mounted) return;
    if (ip == null) {
      leave();
      return;
    }
    final files = <String, List<int>>{};
    for (final asset in TableServer.assets.entries) {
      final bytes = await rootBundle.load(asset.value.$1);
      files[asset.key] = bytes.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
    }
    if (!mounted) return;
    final table = TableServer(update, deck: deck);
    host = table;
    await table.start(bind: ip, files: files);
    if (mounted && host == table) unawaited(_screen(true));
  }

  Future<void> connect(bool create) async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (kIsWeb) {
        await webConnect(create);
        return;
      }
      if (create) {
        await _openTable();
      } else {
        final ip = InternetAddress.tryParse(address.trim());
        if (ip == null ||
            ip.type != InternetAddressType.IPv4 ||
            !RegExp(r'^\d{6}$').hasMatch(code.trim())) {
          leave('Adresse IPv4 ou code invalide.');
          return;
        }
        transport = HttpClient()
          ..connectionTimeout = const Duration(seconds: 8);
        final socket = await WebSocket.connect(
          'ws://${ip.address}:8732/${code.trim()}',
          customClient: transport,
        ).timeout(const Duration(seconds: 10));
        if (!mounted) {
          await socket.close();
          return;
        }
        client = socket;
        socket.pingInterval = const Duration(seconds: 10);
        void lost() {
          if (mounted && client == socket) {
            leave('Table fermée ou code incorrect.');
          }
        }

        handshake = Timer(const Duration(seconds: 8), lost);
        socket.listen(
          (data) {
            if (client != socket) return;
            try {
              final state = decodeTable(data);
              handshake?.cancel();
              update(state);
            } catch (_) {
              lost();
            }
          },
          onError: (Object _) => lost(),
          onDone: lost,
        );
      }
    } catch (_) {
      if (mounted) leave('Connexion impossible. Vérifiez le réseau local.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = snapshot;

    return MaterialApp(
      navigatorKey: navigator,
      title: 'Moju',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xffffca28),
          brightness: Brightness.dark,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: sun,
            foregroundColor: ink,
            disabledBackgroundColor: Colors.white24,
            minimumSize: const Size(0, 50),
            textStyle: chunky(20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: paper,
            side: const BorderSide(color: paper, width: 2),
            minimumSize: const Size(0, 48),
            textStyle: chunky(19),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xff263663),
          border: OutlineInputBorder(
            borderSide: BorderSide.none,
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      home: Scaffold(
        backgroundColor: const Color(0xff152143),
        body: CustomPaint(
          painter: const Rays(),
          child: SizedBox.expand(
            child: SafeArea(
              child: intro
                  ? Intro(finishIntro)
                  : Center(
                      child: SingleChildScrollView(
                        key: ValueKey(state == null ? joining : state['round']),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 16,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 380),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Brand(state == null && !joining),
                              const SizedBox(height: 18),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xff202f5b),
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(color: ink, width: 3),
                                  boxShadow: const [
                                    BoxShadow(color: ink, offset: Offset(0, 6)),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (busy)
                                      const LinearProgressIndicator()
                                    else if (state == null) ...[
                                      if (!joining) ...[
                                        Text(
                                          '3 à 8 joueurs   •   10 à 15 min',
                                          style: chunky(19),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          kIsWeb
                                              ? 'Ouvrez ce site et partagez le code de la table.'
                                              : 'Sur le même Wi-Fi, tes amis peuvent jouer dans leur navigateur.',
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 18),
                                        FilledButton(
                                          onPressed: () => connect(true),
                                          child: const Text('Créer une table'),
                                        ),
                                        const SizedBox(height: 10),
                                        OutlinedButton(
                                          onPressed: () => setState(() {
                                            joining = true;
                                            message = '';
                                          }),
                                          child: const Text('Rejoindre'),
                                        ),
                                        const Divider(height: 28),
                                        FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: const Color(
                                              0xff43ebd4,
                                            ),
                                          ),
                                          onPressed: practice,
                                          icon: const Icon(
                                            Icons.smart_toy_outlined,
                                          ),
                                          label: const FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text('Tester en solo'),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        const Text(
                                          '2 joueurs simulés • Sans Wi-Fi',
                                          textAlign: TextAlign.center,
                                        ),
                                      ] else ...[
                                        Text(
                                          'Rejoindre une table',
                                          style: chunky(24),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 18),
                                        if (!kIsWeb)
                                          TextFormField(
                                            initialValue: address,
                                            onChanged: (v) => address = v,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Adresse IP de la table',
                                            ),
                                          ),
                                        const SizedBox(height: 12),
                                        TextFormField(
                                          initialValue: code,
                                          onChanged: (v) => code = v,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'Code à 6 chiffres',
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        OutlinedButton(
                                          onPressed: () => connect(false),
                                          child: const Text('Rejoindre'),
                                        ),
                                        TextButton(
                                          onPressed: () => leave(),
                                          child: const Text('Retour'),
                                        ),
                                      ],
                                      if (message.isNotEmpty) Text(message),
                                    ] else ...[
                                      Text(
                                        solo != null
                                            ? 'Solo   •   Tu es J1'
                                            : "Joueur ${state['seat']}   ·   ${state['count']}/8 à table",
                                        style: chunky(21),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 24),
                                      if (state['phase'] == 'lobby' &&
                                          owner) ...[
                                        Text(
                                          'Code  ${kIsWeb ? room : host!.code}',
                                          style: const TextStyle(
                                            fontSize: 30,
                                            color: Color(0xffffca28),
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        ...[
                                          const SizedBox(height: 12),
                                          Center(
                                            child: QrImageView(
                                              data: kIsWeb
                                                  ? '${Uri.base.origin}/?table=$room'
                                                  : host!.invitation,
                                              backgroundColor: Colors.white,
                                              size: 178,
                                              semanticsLabel:
                                                  'Scanner pour rejoindre la table',
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          const Text(
                                            'Sur le même Wi-Fi, scanne ce QR code ou ouvre cette adresse dans ton navigateur.',
                                            textAlign: TextAlign.center,
                                          ),
                                          SelectableText(
                                            kIsWeb
                                                ? Uri.base.origin
                                                : host!.address,
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                        if (!kIsWeb)
                                          const Padding(
                                            padding: EdgeInsets.only(top: 10),
                                            child: Text(
                                              'Garde Moju ouvert sur ce téléphone.',
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        const SizedBox(height: 20),
                                        FilledButton(
                                          onPressed: state['count'] >= 3
                                              ? deal
                                              : null,
                                          child: const Text(
                                            'Distribuer · 3 à 8 joueurs',
                                          ),
                                        ),
                                      ] else if (state['phase'] == 'lobby')
                                        const Text(
                                          'En attente de la distribution…',
                                        )
                                      else if (state['waiting'] != null)
                                        Text(
                                          "En pause · Reconnexion de J${(state['waiting'] as List).join(', J')} (60 s maximum).",
                                          textAlign: TextAlign.center,
                                        )
                                      else
                                        Board(
                                          state,
                                          visible,
                                          () => setState(
                                            () => visible = !visible,
                                          ),
                                          command,
                                          deal,
                                        ),
                                      TextButton(
                                        onPressed: () => leave(),
                                        child: Text(
                                          !owner
                                              ? 'Quitter'
                                              : 'Fermer la table',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (state == null && !busy) ...[
                                const SizedBox(height: 24),
                                const Signature(),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

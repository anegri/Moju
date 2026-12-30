import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'table.dart';

void main() => runApp(const Moju());

class Moju extends StatefulWidget {
  const Moju({super.key});
  @override
  State<Moju> createState() => _MojuState();
}

class _MojuState extends State<Moju> {
  TableServer? host;
  WebSocket? client;
  String address = '', code = '', message = '', ips = '';
  bool busy = false, visible = false;
  Map<String, dynamic>? snapshot;

  void update(Map<String, dynamic> state) {
    if (!mounted) return;
    setState(() {
      snapshot = state;
      visible = false;
      busy = false;
      message = '';
    });
  }

  void disconnect() {
    host?.close();
    host = null;
    client?.close();
    client = null;
  }

  void leave([String reason = '']) {
    disconnect();
    setState(() {
      snapshot = null;
      message = reason;
      busy = false;
      address = code = '';
    });
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }

  Future<void> connect(bool create) async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (create) {
        final networks = await NetworkInterface.list(type: InternetAddressType.IPv4);
        if (!mounted) return;
        ips = networks.expand((n) => n.addresses).map((a) => a.address).join('\n');
        if (ips.isEmpty) throw const SocketException('Wi-Fi');
        host = TableServer(update);
        await host!.start();
      } else {
        final ip = InternetAddress.tryParse(address.trim());
        if (ip == null || ip.type != InternetAddressType.IPv4 ||
            !RegExp(r'^\d{6}$').hasMatch(code.trim())) {
          leave('Adresse IPv4 ou code invalide.');
          return;
        }
        final socket = await WebSocket.connect('ws://${ip.address}:8732/${code.trim()}',
          customClient: HttpClient()..connectionTimeout = const Duration(seconds: 8));
        if (!mounted) {
          await socket.close();
          return;
        }
        client = socket;
        socket.pingInterval = const Duration(seconds: 10);
        void lost() {
          if (mounted && client == socket) leave('Table fermée ou code incorrect.');
        }
        socket.listen((data) {
          if (client != socket) return;
          try {
            final state = jsonDecode(data) as Map<String, dynamic>;
            List<String>.from(state['hand']);
            update(state);
          } catch (_) {
            lost();
          }
        }, onError: (Object _) => lost(), onDone: lost);
      }
    } catch (_) {
      if (mounted) leave('Connexion impossible. Vérifiez le réseau local.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = snapshot;
    final cards = List<String>.from(state?['hand'] ?? []);
    return MaterialApp(
      title: 'Moju',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff97ffbf),
          brightness: Brightness.dark),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      home: Scaffold(
        backgroundColor: const Color(0xff102f28),
        body: SafeArea(child: Center(child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('♠  Moju', style: TextStyle(fontSize: 44,
                fontWeight: FontWeight.w800, letterSpacing: -2)),
              const SizedBox(height: 24),
              if (busy) const LinearProgressIndicator()
              else if (state == null) ...[
                const Text('Connectez tous les téléphones au même Wi-Fi ou point d’accès.'),
                const SizedBox(height: 20),
                FilledButton(onPressed: () => connect(true), child: const Text('Créer une table')),
                const Divider(height: 48),
                TextField(onChanged: (v) => address = v,
                  decoration: const InputDecoration(labelText: 'Adresse IP de la table')),
                const SizedBox(height: 12),
                TextField(onChanged: (v) => code = v, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Code à 6 chiffres')),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: () => connect(false), child: const Text('Rejoindre')),
                if (message.isNotEmpty) Text(message),
              ] else ...[
                Text("Joueur ${state['seat']}   ·   ${state['count']}/8 à table",
                  style: const TextStyle(fontSize: 20)),
                const SizedBox(height: 24),
                if (cards.isEmpty && host != null) ...[
                  const Text('Adresse(s) de la table'),
                  Text(ips, style: const TextStyle(fontSize: 22)),
                  Text('Code  ${host!.code}', style: const TextStyle(fontSize: 30,
                    color: Color(0xffadffca), fontWeight: FontWeight.bold)),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: state['count'] > 1 ? host!.deal : null,
                    child: const Text('Distribuer 5 cartes')),
                ] else if (cards.isEmpty)
                  const Text('En attente de la distribution…')
                else ...[
                  Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8,
                    children: [for (final card in cards)
                      Container(width: 84, height: 116, alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: visible ? Colors.white : const Color(0xff4056ad),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white70)),
                        child: Text(visible ? card : 'M', style: TextStyle(fontSize: 28,
                          fontWeight: FontWeight.bold, color: !visible ? Colors.white :
                          RegExp('[♥♦]').hasMatch(card) ? Colors.red.shade800 : Colors.black))),
                    ]),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: () => setState(() => visible = !visible),
                    child: Text(visible ? 'Masquer ma main' : 'Voir ma main')),
                ],
                TextButton(onPressed: () => leave(),
                  child: Text(host == null ? 'Quitter' : 'Fermer la table')),
              ],
            ]),
          ),
        ))),
      ),
    );
  }
}

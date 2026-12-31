import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'brand.dart';
import 'table.dart';

typedef FindNetworks = Future<Map<InternetAddress, String>> Function();

bool localNetwork(String name, InternetAddress ip) =>
    privateAddress(ip) &&
    !ip.isLoopback &&
    !RegExp(
      r'^(rmnet|pdp_ip|utun|tun[0-9]|ccmni|v4-rmnet|wwan|ipsec|clat|v4-ccmni|pdp[0-9]|r_rmnet|rev_rmnet)',
      caseSensitive: false,
    ).hasMatch(name);

Future<Map<InternetAddress, String>> findNetworks() async {
  final networks = await NetworkInterface.list(type: InternetAddressType.IPv4);
  return {
    for (final network in networks)
      for (final ip in network.addresses)
        if (localNetwork(network.name, ip)) ip: network.name,
  };
}

class HostSetup extends StatefulWidget {
  const HostSetup({
    super.key,
    required this.start,
    required this.cancel,
    required this.solo,
    this.discover = findNetworks,
  });
  final Future<void> Function(InternetAddress) start;
  final VoidCallback cancel, solo;
  final FindNetworks discover;

  @override
  State<HostSetup> createState() => _HostSetupState();
}

class _HostSetupState extends State<HostSetup> {
  late final AppLifecycleListener lifecycle;
  Timer? retry;
  bool active = true, scanning = false, starting = false, cancelled = false;
  Map<InternetAddress, String>? options;
  String? error;
  bool settingsUnavailable = false;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(
      onResume: () {
        active = true;
        scan();
      },
      onInactive: () {
        active = false;
        retry?.cancel();
      },
    );
    scan();
  }

  @override
  void dispose() {
    retry?.cancel();
    lifecycle.dispose();
    super.dispose();
  }

  void exit(VoidCallback action) {
    cancelled = true;
    retry?.cancel();
    action();
  }

  Future<void> scan() async {
    if (!active || cancelled || scanning || starting) return;
    retry?.cancel();
    scanning = true;
    try {
      final found = await widget.discover().timeout(const Duration(seconds: 5));
      if (!mounted || cancelled || !active) return;
      setState(() {
        options = found;
        error = null;
      });
      if (found.length == 1) {
        await open(found.keys.single);
      } else if (found.isEmpty) {
        retry = Timer(const Duration(seconds: 2), scan);
      }
    } on Exception {
      if (mounted && !cancelled) {
        setState(
          () => error =
              'Impossible de détecter le réseau. Vérifie l’accès au réseau local puis réessaie.',
        );
      }
    } finally {
      scanning = false;
    }
  }

  Future<void> open(InternetAddress ip) async {
    if (starting || cancelled) return;
    retry?.cancel();
    setState(() => starting = true);
    try {
      await widget.start(ip);
    } catch (e) {
      if (!mounted || cancelled) return;
      setState(() {
        starting = false;
        error = e is SocketException
            ? 'Impossible d’ouvrir la table sur ${ip.address}. Vérifie le réseau et les autorisations de Moju.'
            : 'La table n’a pas pu démarrer. Réessaie ou relance Moju.';
      });
    }
  }

  Future<void> settings(String target) async {
    try {
      const settingsChannel = MethodChannel('moju/network');
      if (await settingsChannel.invokeMethod<bool>(target) == true) return;
    } on Exception {
      // The settings shortcut is optional on customized Android devices.
    }
    if (mounted) setState(() => settingsUnavailable = true);
  }

  @override
  Widget build(BuildContext context) {
    final networks = options;
    final android = defaultTargetPlatform == TargetPlatform.android;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !starting) exit(widget.cancel);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.wifi_tethering_rounded, color: sun, size: 40),
          const SizedBox(height: 10),
          Text(
            starting ? 'Ouverture de la table…' : 'Créer une table',
            style: chunky(26),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (starting || (networks == null && error == null))
            const LinearProgressIndicator()
          else if (error != null) ...[
            Text(error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: scan, child: const Text('Réessayer')),
          ] else if (networks!.isNotEmpty) ...[
            const Text(
              'Choisis le réseau de tes invités.',
              textAlign: TextAlign.center,
            ),
            for (final entry in networks.entries) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => open(entry.key),
                child: Text(
                  '${entry.value} · ${entry.key.address}',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            TextButton(onPressed: scan, child: const Text('Actualiser')),
          ] else ...[
            Text(
              'En attente d’un réseau',
              style: chunky(20, sun),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Tu es en 4G/5G ? Active le partage de connexion sur ce téléphone. Tes amis doivent ensuite se connecter à ton Wi-Fi.\n\nVous pouvez aussi tous rejoindre le même réseau Wi-Fi.',
              textAlign: TextAlign.center,
            ),
            if (android && !settingsUnavailable) ...[
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => settings('hotspot'),
                child: const Text(
                  'Partage de connexion',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => settings('wifi'),
                child: const Text('Réglages Wi-Fi'),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              settingsUnavailable
                  ? 'Ouvre les réglages réseau de ton téléphone, puis reviens ici.'
                  : 'Reviens dans Moju pour afficher le QR code à scanner.',
              textAlign: TextAlign.center,
            ),
          ],
          if (!starting) ...[
            const Divider(height: 24),
            TextButton(
              onPressed: () => exit(widget.solo),
              child: Text(
                'Tester en solo',
                style: chunky(19, const Color(0xff43ebd4)),
              ),
            ),
            TextButton(
              onPressed: () => exit(widget.cancel),
              child: const Text('Retour'),
            ),
          ],
        ],
      ),
    );
  }
}

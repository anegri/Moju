import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moju/host_setup.dart';
import 'package:moju/main.dart';

void main() {
  final ip = InternetAddress('192.168.43.1');
  test('Les données mobiles seules ne constituent pas une table locale', () {
    expect(localNetwork('rmnet_data0', InternetAddress('10.5.0.2')), isFalse);
    expect(localNetwork('pdp_ip0', InternetAddress('10.1.1.5')), isFalse);
    expect(localNetwork('lo', InternetAddress.loopbackIPv4), isFalse);
    expect(localNetwork('ap0', ip), isTrue);
    expect(localNetwork('wlan0', ip), isTrue);
  });

  testWidgets('Créer reste ouvert sans Wi-Fi et le solo annule la recherche', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    int scans = 0;
    await t.pumpWidget(
      Moju(
        discover: () async {
          scans++;
          return {};
        },
      ),
    );
    await t.pump(const Duration(seconds: 3));
    Future<void> tap(String label) async {
      final item = find.text(label);
      await t.ensureVisible(item);
      await t.pumpAndSettle();
      await t.tap(item);
      await t.pumpAndSettle();
    }

    expect(
      find.textContaining('En 4G/5G, active le partage de connexion'),
      findsOneWidget,
    );
    await tap('Créer une table');
    await t.pump(const Duration(seconds: 3));
    expect(find.text('En attente d’un réseau'), findsOneWidget);
    expect(find.textContaining('se connecter à ton Wi-Fi'), findsOneWidget);
    expect(find.text('Partage de connexion'), findsOneWidget);
    expect(scans, greaterThan(1));
    await tap('Retour');
    final count = scans;
    await t.pump(const Duration(seconds: 4));
    expect(scans, count);
    await tap('Créer une table');
    await tap('Tester en solo');
    expect(find.text('Faire jouer J2'), findsOneWidget);
    await tap('Quitter');
  });

  testWidgets(
    'Revenir des réglages lance une seule table sur le nouveau point d’accès',
    (t) async {
      bool hotspot = false;
      final starts = <InternetAddress>[];
      const channel = MethodChannel('moju/network');
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'hotspot');
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HostSetup(
              discover: () async => hotspot ? {ip: 'ap0'} : {},
              start: (addr) async {
                starts.add(addr);
              },
              cancel: () {},
              solo: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Partage de connexion'));
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      hotspot = true;
      await t.pump(const Duration(seconds: 3));
      expect(starts, isEmpty);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      await t.pump(const Duration(seconds: 3));
      expect(starts, [ip]);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Plusieurs réseaux et erreur de démarrage restent à l’écran', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HostSetup(
            discover: () async => {
              ip: 'ap0',
              InternetAddress('192.168.0.10'): 'wlan0',
            },
            start: (_) async {
              throw const SocketException('bind');
            },
            cancel: () {},
            solo: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.textContaining('ap0'));
    await t.pumpAndSettle();
    expect(find.textContaining('Impossible d’ouvrir'), findsOneWidget);
    await t.tap(find.text('Réessayer'));
    await t.pumpAndSettle();
    expect(find.textContaining('wlan0'), findsOneWidget);
  });
}

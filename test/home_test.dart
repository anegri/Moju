import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:moju/main.dart';
import 'package:moju/table.dart';

void main() {
  test('Deux joueurs reçoivent chacun cinq cartes distinctes', () async {
    late Map<String, dynamic> local;
    final server = TableServer((state) => local = state);
    await server.start();
    addTearDown(server.close);
    final peer = await WebSocket.connect('ws://127.0.0.1:8732/${server.code}');
    addTearDown(() async { await peer.close(); });
    final messages = peer.map((value) => jsonDecode(value));
    final result = messages.firstWhere((state) => state['hand'].isNotEmpty);
    expect(local['count'], 2);
    server.deal();
    final remote = await result.timeout(const Duration(seconds: 5));
    expect(remote['hand'], hasLength(5));
    expect(remote.keys, unorderedEquals(['seat', 'count', 'hand']));
    expect(List.of(local['hand'] as List)..addAll(remote['hand']), hasLength(10));
    expect((local['hand'] as List).toSet().intersection((remote['hand'] as List).toSet()), isEmpty);
  });

  testWidgets('Accueil', (tester) async {
    await tester.pumpWidget(const Moju());
    expect(find.text('Créer une table'), findsOneWidget);
    expect(find.text('Rejoindre'), findsOneWidget);
  });
}

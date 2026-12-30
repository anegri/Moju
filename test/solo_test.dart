import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moju/brand.dart';
import 'package:moju/game.dart';
import 'package:moju/main.dart';
import 'package:moju/solo.dart';
import 'package:moju/version.dart';

void main() {
  testWidgets(
    'Pico, crédits, accès direct au solo et départ sans timer résiduel',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const Moju());
      expect(find.text(credits), findsOneWidget);
      expect(find.text('1 000 cartes • 2 000 indices'), findsOneWidget);
      expect(find.text('Version $appVersion'), findsOneWidget);
      Future<void> tap(Finder item) async {
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pumpAndSettle();
      }

      await tap(find.text(credits));
      await tap(find.text('Tester en solo'));
      expect(find.text('Faire jouer J2'), findsOneWidget);
      expect(find.byType(WordCard), findsNWidgets(5));
      await tap(
        find
            .descendant(
              of: find.byType(WordCard).first,
              matching: find.byType(InkWell),
            )
            .first,
      );
      expect(find.text('J2 choisit un mot…'), findsOneWidget);
      await tap(find.text('Quitter'));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Tester en solo'), findsOneWidget);
    },
  );

  testWidgets('Une partie solo complète, puis une nouvelle partie', (
    tester,
  ) async {
    late Data s;
    final solo = Solo((state) => s = state);
    addTearDown(solo.close);
    void action(String a) => solo.command({
      'turn': s['turn'],
      'phase': s['phase'],
      'action': a,
      'side': 0,
      'card': solo.game.hands.first.firstOrNull,
    });
    for (int r = 1; r <= 4; r++) {
      solo.deal();
      expect(s['round'], r);
      for (int i = 0; i < 5; i++) {
        if (i > 0) {
          expect(s['automatic'], isTrue);
          await tester.pump(const Duration(milliseconds: 1500));
          expect(s['phase'], 'reply');
        }
        action('play');
        if (i == 0) await tester.pump(const Duration(milliseconds: 1500));
        expect(s['phase'], 'red');
        action('count');
        action('stop');
        action('yes');
      }
      expect(s['phase'], 'end');
      expect(s['scores'][0], 0);
    }
    solo.deal();
    expect(s['scores'], [0, 0, 0]);
    expect(s['round'], 1);
  });

  test('Les deux joueurs simulés peuvent former le duo', () {
    late Data s;
    final solo = Solo((state) => s = state)..deal();
    addTearDown(solo.close);
    for (final i in [2, 3]) {
      expect(s['bot'], i);
      solo.command({'action': 'bot', 'turn': s['turn'], 'phase': s['phase']});
    }
    expect(s['pair'], [1, 2]);
    expect(s['phase'], 'red');
  });
}

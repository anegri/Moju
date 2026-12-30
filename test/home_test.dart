import 'package:flutter_test/flutter_test.dart';
import 'package:moju/main.dart';

void main() {
  testWidgets('Affiche la version de Moju', (tester) async {
    await tester.pumpWidget(const Moju());
    expect(find.text('Moju'), findsOneWidget);
    await tester.tap(find.text('À propos de Moju'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Développement'), findsOneWidget);
  });
}

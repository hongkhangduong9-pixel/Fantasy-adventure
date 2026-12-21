import 'package:flutter_test/flutter_test.dart';
import 'package:elyndra/main.dart';

void main() {
  testWidgets('app mounts the game screen', (tester) async {
    await tester.pumpWidget(const ElyndraApp());
    expect(find.byType(GameScreen), findsOneWidget);
  });
}

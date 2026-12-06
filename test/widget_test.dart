import 'package:flutter_test/flutter_test.dart';
import 'package:othello/main.dart';

void main() {
  testWidgets('shows a new Othello game', (tester) async {
    await tester.pumpWidget(const OthelloApp());
    expect(find.text('OTHELLO'), findsOneWidget);
    expect(find.text('Black starts'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(2));
  });
}

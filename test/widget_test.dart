

import 'package:flutter_test/flutter_test.dart';
import 'package:robina_matrimonial/main.dart';

void main() {
  testWidgets('Robina app smoke test',
          (WidgetTester tester) async {
        await tester.pumpWidget(const RobinaApp());
        expect(find.byType(RobinaApp), findsOneWidget);
      });
}
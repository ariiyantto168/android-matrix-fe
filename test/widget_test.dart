import 'package:flutter_test/flutter_test.dart';
import 'package:matrix_v5_android/main.dart';

void main() {
  testWidgets('Matrix app renders native dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(const MatrixApp());
    expect(find.text('MATRIX SIGNAL'), findsOneWidget);
    expect(find.text('KONTROL ANALISIS'), findsOneWidget);
  });
}

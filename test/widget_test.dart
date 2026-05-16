import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:duneix/app.dart';

void main() {
  testWidgets('DineIX app launches and shows login screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: DineIXApp()),
    );
    await tester.pumpAndSettle();
    expect(find.text('DineIX'), findsWidgets);
  });
}

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traceball_flutter/main.dart';

void main() {
  testWidgets('home explains anonymous board access', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const TraceballApp());
    await tester.pumpAndSettle();

    expect(find.text('Traceball Arena'), findsOneWidget);
    expect(find.text('Create a board'), findsOneWidget);
    expect(find.text('Local game (same device)'), findsOneWidget);
    expect(find.text('Enter a board code'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Browse live boards'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Browse live boards'), findsOneWidget);
    expect(find.textContaining('No account required'), findsOneWidget);
  });
}

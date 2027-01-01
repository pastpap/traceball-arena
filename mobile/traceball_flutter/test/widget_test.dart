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
    await tester.scrollUntilVisible(
      find.text('Enter a board code'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Enter a board code'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Browse live boards'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Browse live boards'), findsOneWidget);
    expect(find.textContaining('No account required'), findsOneWidget);
  });

  testWidgets('home menu exposes all sections', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const TraceballApp());
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('home-menu-button')),
      findsOneWidget,
    );
    expect(find.text('Push notifications (coming soon)'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('home-menu-button')));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Game History'), findsOneWidget);
    expect(find.text('Game Rules'), findsOneWidget);
  });

  testWidgets('settings sheet contains alert and haptic controls', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const TraceballApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('home-menu-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Local turn-ready alerts'), findsOneWidget);
    expect(find.text('Local board activity alerts'), findsOneWidget);
    expect(find.text('Haptics for turn/goal prompts'), findsOneWidget);
  });

  testWidgets('rules and history sheets contain their sections', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const TraceballApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('home-menu-button')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Game Rules'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Game Rules'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Move the ball one grid point on each turn'),
      findsOneWidget,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('home-menu-button')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Game History'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Game History'));
    await tester.pumpAndSettle();
    expect(find.text('No previous games yet.'), findsOneWidget);
  });
}

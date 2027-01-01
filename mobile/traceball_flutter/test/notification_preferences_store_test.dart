import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traceball_flutter/services/notification_preferences_store.dart';

void main() {
  test('loads defaults and persists changes', () async {
    SharedPreferences.setMockInitialValues({});
    final store = NotificationPreferencesStore();

    final defaults = await store.load();
    expect(defaults.turnAlertsEnabled, isTrue);
    expect(defaults.boardActivityAlertsEnabled, isTrue);
    expect(defaults.hapticsEnabled, isTrue);

    await store.save(
      defaults.copyWith(
        turnAlertsEnabled: false,
        boardActivityAlertsEnabled: true,
        hapticsEnabled: false,
      ),
    );

    final next = await store.load();
    expect(next.turnAlertsEnabled, isFalse);
    expect(next.boardActivityAlertsEnabled, isTrue);
    expect(next.hapticsEnabled, isFalse);
  });
}

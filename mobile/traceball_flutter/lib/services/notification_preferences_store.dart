import 'package:shared_preferences/shared_preferences.dart';

class NotificationPreferences {
  const NotificationPreferences({
    required this.turnAlertsEnabled,
    required this.boardActivityAlertsEnabled,
    required this.hapticsEnabled,
  });

  final bool turnAlertsEnabled;
  final bool boardActivityAlertsEnabled;
  final bool hapticsEnabled;

  NotificationPreferences copyWith({
    bool? turnAlertsEnabled,
    bool? boardActivityAlertsEnabled,
    bool? hapticsEnabled,
  }) {
    return NotificationPreferences(
      turnAlertsEnabled: turnAlertsEnabled ?? this.turnAlertsEnabled,
      boardActivityAlertsEnabled:
          boardActivityAlertsEnabled ?? this.boardActivityAlertsEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }
}

class NotificationPreferencesStore {
  static const _turnAlertsKey = 'traceballFlutterTurnAlertsEnabled';
  static const _boardAlertsKey = 'traceballFlutterBoardAlertsEnabled';
  static const _hapticsKey = 'traceballFlutterHapticsEnabled';

  Future<NotificationPreferences> load() async {
    final preferences = await SharedPreferences.getInstance();
    return NotificationPreferences(
      turnAlertsEnabled: preferences.getBool(_turnAlertsKey) ?? true,
      boardActivityAlertsEnabled: preferences.getBool(_boardAlertsKey) ?? true,
      hapticsEnabled: preferences.getBool(_hapticsKey) ?? true,
    );
  }

  Future<void> save(NotificationPreferences next) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_turnAlertsKey, next.turnAlertsEnabled);
    await preferences.setBool(_boardAlertsKey, next.boardActivityAlertsEnabled);
    await preferences.setBool(_hapticsKey, next.hapticsEnabled);
  }
}

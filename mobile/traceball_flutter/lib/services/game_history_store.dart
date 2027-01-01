import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_history_entry.dart';

class GameHistoryStore {
  static const _historyKey = 'traceballFlutterGameHistory';
  static const int _maxEntries = 50;

  Future<List<GameHistoryEntry>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_historyKey);
    if (raw == null || raw.isEmpty) return const <GameHistoryEntry>[];

    try {
      final values = jsonDecode(raw) as List<dynamic>;
      return values
          .whereType<Map<Object?, Object?>>()
          .map(
            (value) => GameHistoryEntry.fromJson(value.cast<String, dynamic>()),
          )
          .toList(growable: false);
    } on Object {
      return const <GameHistoryEntry>[];
    }
  }

  Future<void> record(GameHistoryEntry entry) async {
    final preferences = await SharedPreferences.getInstance();
    final entries = await load();
    if (entries.any((existing) => existing.id == entry.id)) return;
    final updated = <GameHistoryEntry>[entry, ...entries].take(_maxEntries);
    await preferences.setString(
      _historyKey,
      jsonEncode(updated.map((value) => value.toJson()).toList()),
    );
  }
}

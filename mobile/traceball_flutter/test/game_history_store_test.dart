import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traceball_flutter/models/game_history_entry.dart';
import 'package:traceball_flutter/services/game_history_store.dart';

void main() {
  test('persists and de-duplicates finished rounds', () async {
    SharedPreferences.setMockInitialValues({});
    final store = GameHistoryStore();
    final entry = GameHistoryEntry(
      id: 'LOCAL|1|0|p1|Blue scored!',
      mode: 'Local',
      blueName: 'Blue',
      redName: 'Red',
      blueScore: 1,
      redScore: 0,
      winner: 'p1',
      endReason: 'Blue scored!',
      endedAt: DateTime.fromMillisecondsSinceEpoch(1),
    );

    await store.record(entry);
    await store.record(entry);

    final entries = await store.load();
    expect(entries, hasLength(1));
    expect(entries.single.mode, 'Local');
    expect(entries.single.winnerName, 'Blue');
    expect(entries.single.blueScore, 1);
    expect(entries.single.endedAt, DateTime.fromMillisecondsSinceEpoch(1));
  });
}

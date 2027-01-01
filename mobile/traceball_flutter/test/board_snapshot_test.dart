import 'package:flutter_test/flutter_test.dart';
import 'package:traceball_flutter/models/board_snapshot.dart';

void main() {
  test('decodes the current authoritative public game payload', () {
    final snapshot = BoardSnapshot.fromStateMessage({
      'type': 'state',
      'boardCode': 'ABCDEF12',
      'version': 7,
      'game': {
        'roomId': 'ABCDEF12',
        'status': 'playing',
        'players': {
          'p1': {'name': 'Blue player', 'status': 'active'},
          'p2': {'name': 'Red player', 'status': 'active'},
        },
        'turn': 'p2',
        'ball': {'x': 4, 'y': 6},
        'visited': ['4,6'],
        'moves': [
          {
            'from': {'x': 4, 'y': 6},
            'to': {'x': 5, 'y': 5},
            'playerId': 'p1',
            'bounce': false,
          },
        ],
        'legalMoves': [
          {'x': 5, 'y': 4},
        ],
        'score': {'p1': 2, 'p2': 1},
        'winner': null,
        'endReason': null,
        'pause': null,
      },
    });

    expect(snapshot.boardCode, 'ABCDEF12');
    expect(snapshot.version, 7);
    expect(snapshot.blue.name, 'Blue player');
    expect(snapshot.redScore, 1);
    expect(snapshot.turn, 'p2');
    expect(snapshot.moves.single.to, const GamePoint(5, 5));
    expect(snapshot.legalMoves.single, const GamePoint(5, 4));
    expect(snapshot.isPaused, isFalse);
    expect(snapshot.watchers, isEmpty);
    expect(snapshot.waitingList, isEmpty);
  });

  test('decodes waiting-list/watcher and disconnected seat metadata', () {
    final snapshot = BoardSnapshot.fromStateMessage({
      'type': 'state',
      'boardCode': 'FULL1234',
      'version': 12,
      'game': {
        'roomId': 'FULL1234',
        'status': 'paused',
        'players': {
          'p1': {'name': 'Blue', 'status': 'active'},
          'p2': {
            'name': 'Red',
            'status': 'disconnected',
            'disconnectedAt': 1000,
            'canBeFreedAt': 61000,
            'canBeFreed': true,
          },
        },
        'turn': 'p1',
        'ball': {'x': 4, 'y': 6},
        'visited': [],
        'moves': [],
        'legalMoves': [],
        'score': {'p1': 3, 'p2': 2},
        'watchers': [
          {'displayName': 'Watcher One', 'joinedAt': 2000},
        ],
        'waitingList': [
          {'displayName': 'Next Up', 'joinedAt': 3000},
        ],
      },
    });

    expect(snapshot.isPaused, isTrue);
    expect(snapshot.red.isDisconnected, isTrue);
    expect(snapshot.red.canBeFreed, isTrue);
    expect(snapshot.red.canBeFreedAt, 61000);
    expect(snapshot.watchers.single.displayName, 'Watcher One');
    expect(snapshot.waitingList.single.displayName, 'Next Up');
  });
}

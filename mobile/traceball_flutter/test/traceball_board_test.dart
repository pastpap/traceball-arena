import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:traceball_flutter/models/board_snapshot.dart';
import 'package:traceball_flutter/widgets/traceball_board.dart';

void main() {
  test('board geometry allows only gate points on goal rows', () {
    expect(isOnBoardOrGoalPoint(const GamePoint(3, 0)), isTrue);
    expect(isOnBoardOrGoalPoint(const GamePoint(5, 12)), isTrue);
    expect(isOnBoardOrGoalPoint(const GamePoint(0, 0)), isFalse);
    expect(isOnBoardOrGoalPoint(const GamePoint(8, 12)), isFalse);
  });

  test('legal hint color follows active player turn', () {
    expect(legalHintColorForTurn('p1'), blueSeatColor);
    expect(legalHintColorForTurn('p2'), redSeatColor);
  });

  testWidgets(
    'board taps emit move for legal point and invalid callback otherwise',
    (tester) async {
      final snapshot = BoardSnapshot.fromStateMessage({
        'type': 'state',
        'boardCode': 'TEST1234',
        'version': 2,
        'game': {
          'roomId': 'TEST1234',
          'status': 'playing',
          'players': {
            'p1': {'name': 'Blue', 'status': 'active'},
            'p2': {'name': 'Red', 'status': 'active'},
          },
          'turn': 'p1',
          'ball': {'x': 4, 'y': 6},
          'visited': ['4,6'],
          'moves': const [],
          'legalMoves': [
            {'x': 4, 'y': 5},
          ],
          'score': {'p1': 0, 'p2': 0},
        },
      });

      GamePoint? movedTo;
      var invalidTapCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 180,
              height: 260,
              child: TraceballBoard(
                snapshot: snapshot,
                playerId: 'p1',
                onMove: (point) => movedTo = point,
                onInvalidMove: () => invalidTapCount += 1,
              ),
            ),
          ),
        ),
      );

      final box = tester.renderObject<RenderBox>(find.byType(TraceballBoard));
      final size = box.size;
      const padding = 24.0;
      final stepX = (size.width - padding * 2) / 8;
      final stepY = (size.height - padding * 2) / 12;

      Future<void> tapGamePoint(int x, int y) async {
        final local = Offset(padding + x * stepX, padding + y * stepY);
        await tester.tapAt(box.localToGlobal(local));
        await tester.pump();
      }

      await tapGamePoint(4, 5);
      expect(movedTo, const GamePoint(4, 5));

      await tapGamePoint(0, 0);
      expect(invalidTapCount, 1);
    },
  );

  testWidgets('board exposes turn puck and follows mobile width', (
    tester,
  ) async {
    final snapshot = BoardSnapshot.fromStateMessage({
      'type': 'state',
      'boardCode': 'TEST1234',
      'version': 3,
      'game': {
        'roomId': 'TEST1234',
        'status': 'playing',
        'players': {
          'p1': {'name': 'Blue', 'status': 'active'},
          'p2': {'name': 'Red', 'status': 'active'},
        },
        'turn': 'p1',
        'ball': {'x': 4, 'y': 6},
        'visited': const [],
        'moves': const [],
        'legalMoves': const [],
        'score': {'p1': 0, 'p2': 0},
      },
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: TraceballBoard(
              snapshot: snapshot,
              playerId: 'p1',
              onMove: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey<String>('traceball-turn-puck')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Blue turn puck'), findsOneWidget);
    final board = tester.renderObject<RenderBox>(find.byType(TraceballBoard));
    expect(board.size.width, 360);
  });
}

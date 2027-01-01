import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/board_snapshot.dart';

const int boardWidthPoints = 9;
const int boardHeightPoints = 13;
const int goalXMin = 3;
const int goalXMax = 5;
const int mainPitchTopY = 1;
const int mainPitchBottomY = boardHeightPoints - 2;
const Color blueSeatColor = Color(0xFF60A5FA);
const Color redSeatColor = Color(0xFFF87171);

Color legalHintColorForTurn(String turn) =>
    turn == 'p2' ? redSeatColor : blueSeatColor;

bool isOnBoardOrGoalPoint(GamePoint point) {
  final inMain =
      point.x >= 0 &&
      point.x < boardWidthPoints &&
      point.y > 0 &&
      point.y < boardHeightPoints - 1;
  final inGoal =
      point.x >= goalXMin &&
      point.x <= goalXMax &&
      (point.y == 0 || point.y == boardHeightPoints - 1);
  return inMain || inGoal;
}

class TraceballBoard extends StatefulWidget {
  const TraceballBoard({
    required this.snapshot,
    required this.playerId,
    required this.onMove,
    this.onInvalidMove,
    super.key,
  });

  final BoardSnapshot snapshot;
  final String? playerId;
  final ValueChanged<GamePoint> onMove;
  final VoidCallback? onInvalidMove;

  @override
  State<TraceballBoard> createState() => _TraceballBoardState();
}

class _TraceballBoardState extends State<TraceballBoard>
    with TickerProviderStateMixin {
  late final AnimationController _feedbackController;
  late final AnimationController _turnController;
  late String _puckFromTurn;

  @override
  void initState() {
    super.initState();
    _puckFromTurn = widget.snapshot.turn;
    _feedbackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    )..value = 1;
    _turnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..value = 1;
  }

  @override
  void didUpdateWidget(covariant TraceballBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.version != widget.snapshot.version) {
      _feedbackController.forward(from: 0);
    }
    if (oldWidget.snapshot.turn != widget.snapshot.turn) {
      _puckFromTurn = oldWidget.snapshot.turn;
      if (MediaQuery.maybeOf(context)?.disableAnimations == true) {
        _turnController.value = 1;
      } else {
        _turnController.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    _turnController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final legalHintColor = legalHintColorForTurn(widget.snapshot.turn);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return AspectRatio(
      aspectRatio: 9 / 13,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final canMove =
              widget.snapshot.status == 'playing' &&
              !widget.snapshot.isPaused &&
              widget.playerId != null &&
              widget.snapshot.turn == widget.playerId;
          return GestureDetector(
            onTapUp: canMove
                ? (details) {
                    final point = _nearestPoint(
                      details.localPosition,
                      constraints.biggest,
                    );
                    if (point != null &&
                        widget.snapshot.legalMoves.contains(point)) {
                      widget.onMove(point);
                    } else {
                      widget.onInvalidMove?.call();
                    }
                  }
                : null,
            child: Semantics(
              key: const ValueKey<String>('traceball-turn-puck'),
              label: widget.snapshot.turn == 'p2'
                  ? 'Red turn puck'
                  : 'Blue turn puck',
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _feedbackController,
                  _turnController,
                ]),
                builder: (context, _) => CustomPaint(
                  painter: _TraceballPainter(
                    widget.snapshot,
                    legalHintColor: legalHintColor,
                    feedbackProgress: _feedbackController.value,
                    turnProgress: _turnController.value,
                    puckFromTurn: _puckFromTurn,
                    reduceMotion: reduceMotion,
                  ),
                  size: Size.infinite,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  GamePoint? _nearestPoint(Offset position, Size size) {
    const padding = 24.0;
    final width = size.width - padding * 2;
    final height = size.height - padding * 2;
    final x = ((position.dx - padding) / (width / (boardWidthPoints - 1)))
        .round();
    final y = ((position.dy - padding) / (height / (boardHeightPoints - 1)))
        .round();
    if (x < 0 || x >= boardWidthPoints || y < 0 || y >= boardHeightPoints) {
      return null;
    }
    final distance = Offset(
      padding + x * width / (boardWidthPoints - 1) - position.dx,
      padding + y * height / (boardHeightPoints - 1) - position.dy,
    ).distance;
    if (distance >
        math.min(
              width / (boardWidthPoints - 1),
              height / (boardHeightPoints - 1),
            ) *
            0.42) {
      return null;
    }
    final candidate = GamePoint(x, y);
    return isOnBoardOrGoalPoint(candidate) ? candidate : null;
  }
}

class _TraceballPainter extends CustomPainter {
  const _TraceballPainter(
    this.snapshot, {
    required this.legalHintColor,
    required this.feedbackProgress,
    required this.turnProgress,
    required this.puckFromTurn,
    required this.reduceMotion,
  });

  final BoardSnapshot snapshot;
  final Color legalHintColor;
  final double feedbackProgress;
  final double turnProgress;
  final String puckFromTurn;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    const padding = 24.0;
    final pitch = Rect.fromLTWH(
      padding,
      padding,
      size.width - padding * 2,
      size.height - padding * 2,
    );
    final stepX = pitch.width / (boardWidthPoints - 1);
    final stepY = pitch.height / (boardHeightPoints - 1);

    Offset point(GamePoint gamePoint) => Offset(
      pitch.left + gamePoint.x * stepX,
      pitch.top + gamePoint.y * stepY,
    );

    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF152B35), Color(0xFF10212B)],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
      background,
    );

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var x = 0; x < boardWidthPoints; x++) {
      final offset = pitch.left + x * stepX;
      canvas.drawLine(
        Offset(offset, pitch.top),
        Offset(offset, pitch.bottom),
        gridPaint,
      );
    }
    for (var y = 0; y < boardHeightPoints; y++) {
      final offset = pitch.top + y * stepY;
      canvas.drawLine(
        Offset(pitch.left, offset),
        Offset(pitch.right, offset),
        gridPaint,
      );
    }

    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final goalMouthTint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromPoints(
        point(const GamePoint(goalXMin, 0)),
        point(const GamePoint(goalXMax, 1)),
      ),
      goalMouthTint,
    );
    canvas.drawRect(
      Rect.fromPoints(
        point(const GamePoint(goalXMin, mainPitchBottomY)),
        point(const GamePoint(goalXMax, boardHeightPoints - 1)),
      ),
      goalMouthTint,
    );

    void drawSegment(GamePoint from, GamePoint to) {
      canvas.drawLine(point(from), point(to), borderPaint);
    }

    drawSegment(
      const GamePoint(0, mainPitchTopY),
      const GamePoint(goalXMin, mainPitchTopY),
    );
    drawSegment(
      const GamePoint(goalXMax, mainPitchTopY),
      const GamePoint(boardWidthPoints - 1, mainPitchTopY),
    );
    drawSegment(
      const GamePoint(0, mainPitchBottomY),
      const GamePoint(goalXMin, mainPitchBottomY),
    );
    drawSegment(
      const GamePoint(goalXMax, mainPitchBottomY),
      const GamePoint(boardWidthPoints - 1, mainPitchBottomY),
    );
    drawSegment(
      const GamePoint(0, mainPitchTopY),
      const GamePoint(0, mainPitchBottomY),
    );
    drawSegment(
      const GamePoint(boardWidthPoints - 1, mainPitchTopY),
      const GamePoint(boardWidthPoints - 1, mainPitchBottomY),
    );
    drawSegment(
      const GamePoint(goalXMin, mainPitchTopY),
      const GamePoint(goalXMin, 0),
    );
    drawSegment(const GamePoint(goalXMin, 0), const GamePoint(goalXMax, 0));
    drawSegment(
      const GamePoint(goalXMax, 0),
      const GamePoint(goalXMax, mainPitchTopY),
    );
    drawSegment(
      const GamePoint(goalXMin, mainPitchBottomY),
      const GamePoint(goalXMin, boardHeightPoints - 1),
    );
    drawSegment(
      const GamePoint(goalXMin, boardHeightPoints - 1),
      const GamePoint(goalXMax, boardHeightPoints - 1),
    );
    drawSegment(
      const GamePoint(goalXMax, boardHeightPoints - 1),
      const GamePoint(goalXMax, mainPitchBottomY),
    );

    final postPaint = Paint()..color = Colors.white.withValues(alpha: 0.9);
    const postPoints = <GamePoint>[
      GamePoint(goalXMin, 0),
      GamePoint(goalXMax, 0),
      GamePoint(goalXMin, mainPitchTopY),
      GamePoint(goalXMax, mainPitchTopY),
      GamePoint(goalXMin, mainPitchBottomY),
      GamePoint(goalXMax, mainPitchBottomY),
      GamePoint(goalXMin, boardHeightPoints - 1),
      GamePoint(goalXMax, boardHeightPoints - 1),
    ];
    for (final post in postPoints) {
      canvas.drawCircle(point(post), 4.5, postPaint);
    }

    for (final move in snapshot.moves) {
      final movePaint = Paint()
        ..color = move.playerId == 'p1'
            ? const Color(0xFF60A5FA)
            : const Color(0xFFF87171)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(point(move.from), point(move.to), movePaint);
    }

    final lastMove = snapshot.moves.isEmpty ? null : snapshot.moves.last;
    if (lastMove != null) {
      final center = point(lastMove.to);
      final motion = Curves.easeOutCubic.transform(
        feedbackProgress.clamp(0, 1),
      );
      final impact = 1 - motion;
      final impactColor = lastMove.bounce
          ? const Color(0xFFFACC15)
          : lastMove.playerId == 'p1'
          ? const Color(0xFF60A5FA)
          : const Color(0xFFF87171);

      final highlightPaint = Paint()
        ..color = impactColor.withValues(alpha: 0.55 * impact)
        ..strokeWidth = 6 - (impact * 2)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(point(lastMove.from), center, highlightPaint);

      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = impactColor.withValues(alpha: 0.75 * impact);
      canvas.drawCircle(center, 10 + motion * 16, ringPaint);

      const particleCount = 12;
      for (var index = 0; index < particleCount; index++) {
        final angle =
            (2 * math.pi * index / particleCount) + snapshot.version * 0.29;
        final distance = 6 + motion * 26 + (index.isEven ? 2 : 0);
        final particleCenter = Offset(
          center.dx + math.cos(angle) * distance,
          center.dy + math.sin(angle) * distance,
        );
        final radius = math.max(1.2, 3.2 - motion * 2.4);
        canvas.drawCircle(
          particleCenter,
          radius,
          Paint()..color = impactColor.withValues(alpha: 0.85 * impact),
        );
      }
    }

    final visitedPaint = Paint()..color = Colors.white.withValues(alpha: 0.5);
    for (final key in snapshot.visited) {
      final parts = key.split(',');
      if (parts.length != 2) continue;
      final x = int.tryParse(parts.first);
      final y = int.tryParse(parts.last);
      if (x != null && y != null) {
        canvas.drawCircle(point(GamePoint(x, y)), 2.5, visitedPaint);
      }
    }

    for (final move in snapshot.legalMoves) {
      final center = point(move);
      canvas.drawCircle(
        center,
        13,
        Paint()..color = legalHintColor.withValues(alpha: 0.2),
      );
      canvas.drawCircle(
        center,
        8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = legalHintColor.withValues(alpha: 0.85),
      );
    }

    canvas.drawCircle(point(snapshot.ball), 11, Paint()..color = Colors.white);
    canvas.drawCircle(
      point(snapshot.ball),
      5,
      Paint()..color = Colors.black.withValues(alpha: 0.72),
    );

    if (snapshot.status == 'finished' || snapshot.winner != null) {
      final winnerColor = snapshot.winner == 'p1'
          ? const Color(0xFF60A5FA)
          : snapshot.winner == 'p2'
          ? const Color(0xFFF87171)
          : const Color(0xFFFACC15);
      final pulse = (1 - feedbackProgress).clamp(0, 1);
      final goalPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = winnerColor.withValues(alpha: 0.6 - pulse * 0.25);
      canvas.drawCircle(point(snapshot.ball), 17 + pulse * 18, goalPaint);

      if (!reduceMotion) {
        final celebrationCenter = point(snapshot.ball);
        for (var index = 0; index < 18; index++) {
          final angle = 2 * math.pi * index / 18 + snapshot.version * 0.11;
          final distance = 14 + feedbackProgress * 46 + (index % 3) * 5;
          final center = Offset(
            celebrationCenter.dx + math.cos(angle) * distance,
            celebrationCenter.dy + math.sin(angle) * distance,
          );
          final colors = <Color>[
            winnerColor,
            const Color(0xFFFACC15),
            Colors.white,
          ];
          canvas.drawCircle(
            center,
            2.5,
            Paint()
              ..color = colors[index % colors.length].withValues(
                alpha: (1 - feedbackProgress) * 0.85,
              ),
          );
        }
      }
    }

    final puckFromY = puckFromTurn == 'p2'
        ? point(const GamePoint(4, 0)).dy
        : point(const GamePoint(4, 12)).dy;
    final puckToY = snapshot.turn == 'p2'
        ? point(const GamePoint(4, 0)).dy
        : point(const GamePoint(4, 12)).dy;
    final puckCurve = Curves.easeInOutCubic.transform(turnProgress.clamp(0, 1));
    final puckCenter = Offset(
      point(const GamePoint(4, 6)).dx,
      puckFromY + (puckToY - puckFromY) * puckCurve,
    );
    final puckColor = snapshot.turn == 'p2'
        ? const Color(0xFFF87171)
        : const Color(0xFF60A5FA);
    final puckAlpha = snapshot.status == 'finished' || snapshot.winner != null
        ? 0.75
        : snapshot.isPaused
        ? 0.55
        : 1.0;
    canvas.drawCircle(
      puckCenter,
      13,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9 * puckAlpha)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      puckCenter,
      9,
      Paint()..color = puckColor.withValues(alpha: puckAlpha),
    );
    canvas.drawCircle(
      puckCenter,
      3.5,
      Paint()..color = Colors.white.withValues(alpha: puckAlpha),
    );
  }

  @override
  bool shouldRepaint(covariant _TraceballPainter oldDelegate) {
    return oldDelegate.snapshot.version != snapshot.version ||
        oldDelegate.feedbackProgress != feedbackProgress ||
        oldDelegate.turnProgress != turnProgress ||
        oldDelegate.puckFromTurn != puckFromTurn ||
        oldDelegate.reduceMotion != reduceMotion ||
        oldDelegate.legalHintColor != legalHintColor;
  }
}

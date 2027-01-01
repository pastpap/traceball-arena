class GamePoint {
  const GamePoint(this.x, this.y);

  final int x;
  final int y;

  factory GamePoint.fromJson(Map<String, dynamic> json) {
    return GamePoint(json['x'] as int, json['y'] as int);
  }

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  @override
  bool operator ==(Object other) =>
      other is GamePoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

class BoardSeat {
  const BoardSeat({
    required this.id,
    required this.name,
    required this.status,
    required this.disconnectedAt,
    required this.canBeFreedAt,
    required this.canBeFreed,
  });

  final String id;
  final String name;
  final String status;
  final int? disconnectedAt;
  final int? canBeFreedAt;
  final bool canBeFreed;

  bool get isVacant => status == 'vacant';
  bool get isActive => status == 'active';
  bool get isDisconnected => status == 'disconnected';

  factory BoardSeat.fromJson(String id, Map<String, dynamic> json) {
    return BoardSeat(
      id: id,
      name: (json['name'] as String? ?? 'Open').trim(),
      status: (json['status'] as String? ?? 'vacant').trim(),
      disconnectedAt: (json['disconnectedAt'] as num?)?.toInt(),
      canBeFreedAt: (json['canBeFreedAt'] as num?)?.toInt(),
      canBeFreed: json['canBeFreed'] as bool? ?? false,
    );
  }
}

class BoardPerson {
  const BoardPerson({required this.displayName, required this.joinedAt});

  final String displayName;
  final int? joinedAt;

  factory BoardPerson.fromJson(Map<String, dynamic> json) {
    return BoardPerson(
      displayName: (json['displayName'] as String? ?? 'Guest').trim(),
      joinedAt: (json['joinedAt'] as num?)?.toInt(),
    );
  }
}

class BoardMove {
  const BoardMove({
    required this.from,
    required this.to,
    required this.playerId,
    required this.bounce,
  });

  final GamePoint from;
  final GamePoint to;
  final String playerId;
  final bool bounce;

  factory BoardMove.fromJson(Map<String, dynamic> json) {
    return BoardMove(
      from: GamePoint.fromJson(
        (json['from'] as Map<Object?, Object?>).cast<String, dynamic>(),
      ),
      to: GamePoint.fromJson(
        (json['to'] as Map<Object?, Object?>).cast<String, dynamic>(),
      ),
      playerId: json['playerId'] as String? ?? '',
      bounce: json['bounce'] as bool? ?? false,
    );
  }
}

class BoardSnapshot {
  const BoardSnapshot({
    required this.boardCode,
    required this.version,
    required this.status,
    required this.blue,
    required this.red,
    required this.turn,
    required this.ball,
    required this.visited,
    required this.moves,
    required this.legalMoves,
    required this.blueScore,
    required this.redScore,
    required this.winner,
    required this.endReason,
    required this.isPaused,
    required this.watchers,
    required this.waitingList,
  });

  final String boardCode;
  final int version;
  final String status;
  final BoardSeat blue;
  final BoardSeat red;
  final String turn;
  final GamePoint ball;
  final List<String> visited;
  final List<BoardMove> moves;
  final List<GamePoint> legalMoves;
  final int blueScore;
  final int redScore;
  final String? winner;
  final String? endReason;
  final bool isPaused;
  final List<BoardPerson> watchers;
  final List<BoardPerson> waitingList;

  BoardSeat seat(String id) => id == 'p1' ? blue : red;

  factory BoardSnapshot.fromStateMessage(Map<String, dynamic> message) {
    final game = (message['game'] as Map<Object?, Object?>)
        .cast<String, dynamic>();
    final players = (game['players'] as Map<Object?, Object?>)
        .cast<String, dynamic>();
    final score =
        (game['score'] as Map<Object?, Object?>?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};

    return BoardSnapshot(
      boardCode:
          message['boardCode'] as String? ?? game['roomId'] as String? ?? '',
      version: (message['version'] as num? ?? 0).toInt(),
      status: game['status'] as String? ?? 'waiting',
      blue: BoardSeat.fromJson(
        'p1',
        (players['p1'] as Map<Object?, Object?>?)?.cast<String, dynamic>() ??
            const <String, dynamic>{},
      ),
      red: BoardSeat.fromJson(
        'p2',
        (players['p2'] as Map<Object?, Object?>?)?.cast<String, dynamic>() ??
            const <String, dynamic>{},
      ),
      turn: game['turn'] as String? ?? 'p1',
      ball: GamePoint.fromJson(
        (game['ball'] as Map<Object?, Object?>).cast<String, dynamic>(),
      ),
      visited: (game['visited'] as List<dynamic>? ?? const <dynamic>[])
          .map((value) => value.toString())
          .toList(growable: false),
      moves: (game['moves'] as List<dynamic>? ?? const <dynamic>[])
          .map(
            (value) => BoardMove.fromJson(
              (value as Map<Object?, Object?>).cast<String, dynamic>(),
            ),
          )
          .toList(growable: false),
      legalMoves: (game['legalMoves'] as List<dynamic>? ?? const <dynamic>[])
          .map(
            (value) => GamePoint.fromJson(
              (value as Map<Object?, Object?>).cast<String, dynamic>(),
            ),
          )
          .toList(growable: false),
      blueScore: (score['p1'] as num? ?? 0).toInt(),
      redScore: (score['p2'] as num? ?? 0).toInt(),
      winner: game['winner'] as String?,
      endReason: game['endReason'] as String?,
      isPaused: game['pause'] != null || game['status'] == 'paused',
      watchers: (game['watchers'] as List<dynamic>? ?? const <dynamic>[])
          .map(
            (value) => BoardPerson.fromJson(
              (value as Map<Object?, Object?>).cast<String, dynamic>(),
            ),
          )
          .toList(growable: false),
      waitingList: (game['waitingList'] as List<dynamic>? ?? const <dynamic>[])
          .map(
            (value) => BoardPerson.fromJson(
              (value as Map<Object?, Object?>).cast<String, dynamic>(),
            ),
          )
          .toList(growable: false),
    );
  }
}

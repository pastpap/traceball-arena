import 'board_snapshot.dart';

class GameHistoryEntry {
  const GameHistoryEntry({
    required this.id,
    required this.mode,
    required this.blueName,
    required this.redName,
    required this.blueScore,
    required this.redScore,
    required this.winner,
    required this.endReason,
    required this.endedAt,
  });

  final String id;
  final String mode;
  final String blueName;
  final String redName;
  final int blueScore;
  final int redScore;
  final String? winner;
  final String endReason;
  final DateTime endedAt;

  String get winnerName {
    if (winner == 'p1') return blueName;
    if (winner == 'p2') return redName;
    return 'No winner';
  }

  factory GameHistoryEntry.fromSnapshot({
    required BoardSnapshot snapshot,
    required bool isLocalGame,
    String? sessionId,
    DateTime? endedAt,
  }) {
    final reason = snapshot.endReason?.trim() ?? '';
    return GameHistoryEntry(
      id: [
        if (isLocalGame) sessionId ?? 'LOCAL' else snapshot.boardCode,
        snapshot.blueScore,
        snapshot.redScore,
        snapshot.winner ?? '',
        reason,
      ].join('|'),
      mode: isLocalGame ? 'Local' : 'Online',
      blueName: snapshot.blue.name,
      redName: snapshot.red.name,
      blueScore: snapshot.blueScore,
      redScore: snapshot.redScore,
      winner: snapshot.winner,
      endReason: reason,
      endedAt: endedAt ?? DateTime.now(),
    );
  }

  factory GameHistoryEntry.fromJson(Map<String, dynamic> json) {
    return GameHistoryEntry(
      id: json['id'] as String? ?? '',
      mode: json['mode'] as String? ?? 'Online',
      blueName: json['blueName'] as String? ?? 'Blue',
      redName: json['redName'] as String? ?? 'Red',
      blueScore: (json['blueScore'] as num? ?? 0).toInt(),
      redScore: (json['redScore'] as num? ?? 0).toInt(),
      winner: json['winner'] as String?,
      endReason: json['endReason'] as String? ?? '',
      endedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['endedAt'] as num? ?? 0).toInt(),
        isUtc: true,
      ).toLocal(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'mode': mode,
    'blueName': blueName,
    'redName': redName,
    'blueScore': blueScore,
    'redScore': redScore,
    'winner': winner,
    'endReason': endReason,
    'endedAt': endedAt.toUtc().millisecondsSinceEpoch,
  };
}

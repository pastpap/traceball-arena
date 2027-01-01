class BoardSummary {
  const BoardSummary({
    required this.roomId,
    required this.url,
    required this.state,
    required this.status,
    required this.blueName,
    required this.blueStatus,
    required this.redName,
    required this.redStatus,
    required this.activeCount,
    required this.occupiedCount,
    required this.vacantCount,
    required this.blueScore,
    required this.redScore,
    required this.moveCount,
    required this.lastActivityAt,
    required this.expiresAt,
  });

  final String roomId;
  final String url;
  final String state;
  final String status;
  final String blueName;
  final String blueStatus;
  final String redName;
  final String redStatus;
  final int activeCount;
  final int occupiedCount;
  final int vacantCount;
  final int blueScore;
  final int redScore;
  final int moveCount;
  final int? lastActivityAt;
  final int? expiresAt;

  bool get isFull => vacantCount <= 0;

  factory BoardSummary.fromJson(Map<String, dynamic> json) {
    final players =
        (json['players'] as Map<Object?, Object?>?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final occupancy =
        (json['occupancy'] as Map<Object?, Object?>?)
            ?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final score =
        (json['score'] as Map<Object?, Object?>?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final blue =
        (players['p1'] as Map<Object?, Object?>?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final red =
        (players['p2'] as Map<Object?, Object?>?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};

    return BoardSummary(
      roomId: (json['roomId'] as String? ?? '').trim(),
      url: (json['url'] as String? ?? '').trim(),
      state: (json['state'] as String? ?? 'WaitingForPlayers').trim(),
      status: (json['status'] as String? ?? 'waiting').trim(),
      blueName: (blue['name'] as String? ?? 'Open').trim(),
      blueStatus: (blue['status'] as String? ?? 'vacant').trim(),
      redName: (red['name'] as String? ?? 'Open').trim(),
      redStatus: (red['status'] as String? ?? 'vacant').trim(),
      activeCount: (occupancy['activeCount'] as num? ?? 0).toInt(),
      occupiedCount: (occupancy['occupiedCount'] as num? ?? 0).toInt(),
      vacantCount: (occupancy['vacantCount'] as num? ?? 2).toInt(),
      blueScore: (score['p1'] as num? ?? 0).toInt(),
      redScore: (score['p2'] as num? ?? 0).toInt(),
      moveCount: (json['moveCount'] as num? ?? 0).toInt(),
      lastActivityAt: (json['lastActivityAt'] as num?)?.toInt(),
      expiresAt: (json['expiresAt'] as num?)?.toInt(),
    );
  }
}

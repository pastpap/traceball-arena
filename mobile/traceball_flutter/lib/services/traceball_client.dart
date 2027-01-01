// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/board_snapshot.dart';

abstract class TraceballSocket {
  Stream<dynamic> get stream;
  Future<void> get ready;
  void send(String message);
  Future<void> close();
}

class _ChannelTraceballSocket implements TraceballSocket {
  _ChannelTraceballSocket(this._channel);

  final WebSocketChannel _channel;

  @override
  Stream<dynamic> get stream => _channel.stream;

  @override
  Future<void> get ready => _channel.ready;

  @override
  void send(String message) {
    _channel.sink.add(message);
  }

  @override
  Future<void> close() => _channel.sink.close();
}

typedef TraceballSocketConnector = TraceballSocket Function(Uri uri);

class TraceballClient extends ChangeNotifier {
  TraceballClient({
    required String baseUrl,
    http.Client? httpClient,
    TraceballSocketConnector? socketConnector,
    Duration reconnectBaseDelay = const Duration(seconds: 2),
    Duration reconnectMaxDelay = const Duration(seconds: 12),
  }) : _socketConnector =
           socketConnector ??
           ((uri) => _ChannelTraceballSocket(WebSocketChannel.connect(uri))),
       _baseUri = Uri.parse(baseUrl),
       _httpClient = httpClient ?? http.Client(),
       _reconnectBaseDelay = reconnectBaseDelay,
       _reconnectMaxDelay = reconnectMaxDelay,
       _localRuntime = null;

  TraceballClient.localGame({required String blueName, required String redName})
    : _socketConnector = ((_) => throw UnsupportedError('Local runtime')),
      _baseUri = Uri.parse('https://local.traceball.invalid'),
      _httpClient = http.Client(),
      _reconnectBaseDelay = Duration.zero,
      _reconnectMaxDelay = Duration.zero,
      _localRuntime = _LocalGameRuntime(blueName: blueName, redName: redName);

  final TraceballSocketConnector _socketConnector;
  final Duration _reconnectBaseDelay;
  final Duration _reconnectMaxDelay;
  final Uri _baseUri;
  final http.Client _httpClient;
  final _LocalGameRuntime? _localRuntime;

  TraceballSocket? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  String? _requestedBoardCode;
  String? _requestedClientId;
  String? _requestedName;
  bool _createdBoard = false;
  bool _autoJoinAttempted = false;
  bool _initialStateSeen = false;
  bool _watchOnlyBoard = false;
  bool _manualClose = false;
  bool _waitingListMember = false;
  bool _appIsForeground = true;
  int _reconnectAttempts = 0;

  BoardSnapshot? snapshot;
  String? playerId;
  String? error;
  bool connected = false;
  bool reconnecting = false;

  bool get waitingListMember => _waitingListMember;
  bool get isLocalGame => _localRuntime != null;

  String inviteUrl(String boardCode) {
    return _baseUri
        .replace(path: '/', queryParameters: {'board': boardCode})
        .toString();
  }

  Future<String> createBoard({
    required String clientId,
    int moveTimeLimitSeconds = 15,
  }) async {
    if (isLocalGame) {
      throw StateError('Local runtime does not create online boards.');
    }
    error = null;
    final response = await _httpClient.post(
      _baseUri.replace(path: '/api/rooms'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'clientId': clientId,
        'moveTimeLimitSeconds': moveTimeLimitSeconds,
      }),
    );

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        payload['error'] as String? ??
            'Unable to create a board (${response.statusCode}).',
      );
    }
    final boardCode =
        (payload['boardCode'] as String?) ?? (payload['roomId'] as String?);
    if (boardCode == null || boardCode.trim().isEmpty) {
      throw StateError('Server create response did not include a board code.');
    }
    return boardCode;
  }

  Future<void> openBoard({
    required String boardCode,
    required String clientId,
    required String name,
    bool createdBoard = false,
  }) async {
    _requestedBoardCode = boardCode.trim();
    _requestedClientId = clientId;
    _requestedName = name.trim().isEmpty ? 'Player' : name.trim();
    _createdBoard = createdBoard;
    _manualClose = false;
    _waitingListMember = false;
    if (isLocalGame) {
      reconnecting = false;
      connected = true;
      snapshot = _localRuntime!.snapshot();
      playerId = snapshot?.turn;
      error = null;
      notifyListeners();
      return;
    }
    await _connect(clearSnapshot: true);
  }

  void setAppActive(bool active) {
    if (isLocalGame) return;
    if (_appIsForeground == active || _manualClose) return;
    _appIsForeground = active;
    if (!active) {
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      reconnecting = true;
      unawaited(_disconnectTransport());
      connected = false;
      notifyListeners();
      return;
    }
    if (!connected && _requestedBoardCode != null) {
      _scheduleReconnect(immediate: true);
    }
  }

  Future<void> _connect({bool clearSnapshot = false}) async {
    if (isLocalGame) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _disconnectTransport();
    connected = false;
    error = null;
    if (clearSnapshot) {
      snapshot = null;
      playerId = null;
      _autoJoinAttempted = false;
      _initialStateSeen = false;
      _watchOnlyBoard = false;
    }
    reconnecting = !clearSnapshot;
    notifyListeners();

    final websocketUri = _baseUri.replace(
      scheme: _baseUri.scheme == 'https' ? 'wss' : 'ws',
      path: '/ws',
    );
    try {
      final channel = _socketConnector(websocketUri);
      _channel = channel;
      await channel.ready;
      connected = true;
      reconnecting = false;
      _reconnectAttempts = 0;
      _subscription = channel.stream.listen(
        _onMessage,
        onError: (Object message) => _connectionFailed(message.toString()),
        onDone: _onDisconnected,
        cancelOnError: true,
      );
      _send({
        'type': 'watch',
        'roomId': _requestedBoardCode,
        'clientId': _requestedClientId,
      });
      notifyListeners();
    } catch (exception) {
      _connectionFailed(exception.toString());
    }
  }

  Future<void> _disconnectTransport() async {
    if (isLocalGame) return;
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.close();
    _channel = null;
  }

  void _onMessage(dynamic raw) {
    if (isLocalGame) return;
    try {
      final message = jsonDecode(raw as String) as Map<String, dynamic>;
      final type = message['type'];
      if (type == 'joined') {
        playerId = message['playerId'] as String?;
        _waitingListMember = false;
        _autoJoinAttempted = true;
      } else if (type == 'left') {
        playerId = null;
      } else if (type == 'waitingListJoined') {
        _waitingListMember = true;
      } else if (type == 'waitingListLeft') {
        _waitingListMember = false;
      } else if (type == 'state') {
        final next = BoardSnapshot.fromStateMessage(message);
        if (snapshot == null || next.version > snapshot!.version) {
          snapshot = next;
          _syncSeatOwnership(next);
          _maybeClaimAvailableSeat();
        }
      } else if (type == 'error') {
        error =
            message['error'] as String? ?? 'The server rejected the action.';
      } else if (type == 'BoardNotFound') {
        error = message['message'] as String? ?? 'Board not found or expired.';
      }
    } catch (exception) {
      error = 'Unreadable server message: $exception';
    }
    notifyListeners();
  }

  void _syncSeatOwnership(BoardSnapshot state) {
    if (playerId == null) return;
    final seat = state.seat(playerId!);
    if (seat.isVacant) {
      playerId = null;
      _autoJoinAttempted = false;
    }
  }

  void _maybeClaimAvailableSeat() {
    final state = snapshot;
    if (state == null || playerId != null || _autoJoinAttempted) return;
    if (!_initialStateSeen) {
      _initialStateSeen = true;
      _watchOnlyBoard = !state.blue.isVacant && !state.red.isVacant;
      if (_watchOnlyBoard) return;
    }
    if (_watchOnlyBoard) return;

    final vacant = <String>[
      if (state.blue.isVacant) 'p1',
      if (state.red.isVacant) 'p2',
    ];
    final occupiedCount = [
      state.blue,
      state.red,
    ].where((seat) => !seat.isVacant).length;

    if (_createdBoard && state.blue.isVacant) {
      claimSeat('p1');
    } else if (vacant.length == 1 && occupiedCount == 1) {
      claimSeat(vacant.single);
    }
  }

  void claimSeat(String seatId) {
    if (isLocalGame) return;
    _autoJoinAttempted = true;
    _send({
      'type': 'claimSeat',
      'roomId': _requestedBoardCode,
      'seatId': seatId,
      'name': _requestedName,
      'clientId': _requestedClientId,
    });
  }

  void joinWaitingList() {
    if (isLocalGame) return;
    _send({
      'type': 'joinWaitingList',
      'roomId': _requestedBoardCode,
      'name': _requestedName,
      'clientId': _requestedClientId,
    });
  }

  void leaveWaitingList() {
    if (isLocalGame) return;
    _send({
      'type': 'leaveWaitingList',
      'roomId': _requestedBoardCode,
      'clientId': _requestedClientId,
    });
  }

  void freeSeat(String seatId) {
    if (isLocalGame) return;
    _send({'type': 'freeSeat', 'seatId': seatId});
  }

  void moveTo(GamePoint point) {
    if (isLocalGame) {
      final result = _localRuntime?.moveTo(point);
      snapshot = _localRuntime?.snapshot();
      playerId = snapshot?.turn;
      error = result;
      notifyListeners();
      return;
    }
    _send({'type': 'move', 'to': point.toJson()});
  }

  void pause() {
    if (isLocalGame) {
      error = _localRuntime?.pause();
      snapshot = _localRuntime?.snapshot();
      playerId = snapshot?.turn;
      notifyListeners();
      return;
    }
    _send({'type': 'pause'});
  }

  void resume() {
    if (isLocalGame) {
      error = _localRuntime?.resume();
      snapshot = _localRuntime?.snapshot();
      playerId = snapshot?.turn;
      notifyListeners();
      return;
    }
    _send({'type': 'resume'});
  }

  void nextRound() {
    if (isLocalGame) {
      error = _localRuntime?.nextRound();
      snapshot = _localRuntime?.snapshot();
      playerId = snapshot?.turn;
      notifyListeners();
      return;
    }
    _send({'type': 'reset'});
  }

  void leave() {
    if (isLocalGame) {
      snapshot = _localRuntime?.snapshot();
      playerId = null;
      return;
    }
    _send({'type': 'leave'});
  }

  void clearError() {
    error = null;
    notifyListeners();
  }

  void _send(Map<String, dynamic> message) {
    if (isLocalGame) return;
    if (!connected) {
      error = 'Not connected to the board.';
      notifyListeners();
      return;
    }
    _channel?.send(jsonEncode(message));
  }

  void _connectionFailed(String message) {
    if (isLocalGame) return;
    connected = false;
    reconnecting = true;
    error = message;
    _scheduleReconnect();
    notifyListeners();
  }

  void _onDisconnected() {
    if (isLocalGame) return;
    connected = false;
    reconnecting = true;
    _scheduleReconnect();
    notifyListeners();
  }

  void _scheduleReconnect({bool immediate = false}) {
    if (isLocalGame) return;
    if (_manualClose ||
        !_appIsForeground ||
        _requestedBoardCode == null ||
        _reconnectTimer != null) {
      return;
    }
    final int multiplier = 1 << _reconnectAttempts.clamp(0, 3);
    final Duration delay = immediate
        ? Duration.zero
        : Duration(
            milliseconds: math.min(
              _reconnectMaxDelay.inMilliseconds,
              _reconnectBaseDelay.inMilliseconds * multiplier,
            ),
          );
    _reconnectAttempts += 1;
    reconnecting = true;
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      unawaited(_connect(clearSnapshot: false));
    });
  }

  @override
  void dispose() {
    _manualClose = true;
    _reconnectTimer?.cancel();
    if (!isLocalGame) {
      unawaited(_disconnectTransport());
    }
    _httpClient.close();
    super.dispose();
  }
}

class _LocalGameRuntime {
  _LocalGameRuntime({required String blueName, required String redName})
    : _blueName = blueName.trim().isEmpty ? 'Blue' : blueName.trim(),
      _redName = redName.trim().isEmpty ? 'Red' : redName.trim() {
    _visited.add(_pointKey(_start));
  }

  static const int _width = 9;
  static const int _height = 13;
  static const int _topGoalY = 0;
  static const int _bottomGoalY = _height - 1;
  static const int _goalXMin = 3;
  static const int _goalXMax = 5;
  static const GamePoint _start = GamePoint(4, 6);

  final String _blueName;
  final String _redName;

  int _version = 1;
  String _status = 'playing';
  String _turn = 'p1';
  GamePoint _ball = _start;
  final Set<String> _visited = <String>{};
  final Set<String> _segments = <String>{};
  final List<BoardMove> _moves = <BoardMove>[];
  int _blueScore = 0;
  int _redScore = 0;
  String? _winner;
  String? _endReason;
  bool _isPaused = false;

  BoardSnapshot snapshot() {
    return BoardSnapshot(
      boardCode: 'LOCAL',
      version: _version,
      status: _status,
      blue: BoardSeat(
        id: 'p1',
        name: _blueName,
        status: 'active',
        disconnectedAt: null,
        canBeFreedAt: null,
        canBeFreed: false,
      ),
      red: BoardSeat(
        id: 'p2',
        name: _redName,
        status: 'active',
        disconnectedAt: null,
        canBeFreedAt: null,
        canBeFreed: false,
      ),
      turn: _turn,
      ball: _ball,
      visited: _visited.toList(growable: false),
      moves: List<BoardMove>.unmodifiable(_moves),
      legalMoves: _status == 'playing' && !_isPaused
          ? List<GamePoint>.unmodifiable(_legalMoves())
          : const <GamePoint>[],
      blueScore: _blueScore,
      redScore: _redScore,
      winner: _winner,
      endReason: _endReason,
      isPaused: _isPaused,
      watchers: const <BoardPerson>[],
      waitingList: const <BoardPerson>[],
    );
  }

  String? moveTo(GamePoint to) {
    if (_status != 'playing') return 'Round is complete. Start the next round.';
    if (_isPaused) return 'Game is paused.';
    if (!_legalMoves().contains(to)) return 'That move is not legal.';

    final from = _ball;
    final visitedBefore = _visited.contains(_pointKey(to));
    _segments.add(_segmentKey(from, to));
    _ball = to;
    if (!visitedBefore) _visited.add(_pointKey(to));

    final goal = _goalForMove(_turn, to);
    final move = BoardMove(from: from, to: to, playerId: _turn, bounce: false);

    if (goal != null) {
      _status = 'finished';
      _winner = goal.$1;
      _endReason = goal.$2;
      if (_winner == 'p1') {
        _blueScore += 1;
      } else {
        _redScore += 1;
      }
      _moves.add(move);
      _bumpVersion();
      return null;
    }

    final bounce = visitedBefore || _isBoundaryPoint(to);
    _moves.add(BoardMove(from: from, to: to, playerId: _turn, bounce: bounce));
    if (!bounce) _turn = _otherPlayer(_turn);
    final nextMoves = _legalMoves();
    if (nextMoves.isEmpty) {
      _status = 'finished';
      _winner = _otherPlayer(_turn);
      _endReason = '${_nameFor(_turn)} is stuck — ${_nameFor(_winner!)} wins.';
      if (_winner == 'p1') {
        _blueScore += 1;
      } else {
        _redScore += 1;
      }
    }
    _bumpVersion();
    return null;
  }

  String? pause() {
    if (_status != 'playing') return 'Only active rounds can be paused.';
    if (_isPaused) return null;
    _isPaused = true;
    _status = 'paused';
    _bumpVersion();
    return null;
  }

  String? resume() {
    if (_status != 'paused') return 'Game is not paused.';
    _isPaused = false;
    _status = 'playing';
    _bumpVersion();
    return null;
  }

  String? nextRound() {
    if (_status != 'finished') return 'Round is still in progress.';
    _status = 'playing';
    _turn = 'p1';
    _ball = _start;
    _visited
      ..clear()
      ..add(_pointKey(_start));
    _segments.clear();
    _moves.clear();
    _winner = null;
    _endReason = null;
    _isPaused = false;
    _bumpVersion();
    return null;
  }

  List<GamePoint> _legalMoves() {
    final options = <GamePoint>[];
    for (var dy = -1; dy <= 1; dy += 1) {
      for (var dx = -1; dx <= 1; dx += 1) {
        if (dx == 0 && dy == 0) continue;
        final to = GamePoint(_ball.x + dx, _ball.y + dy);
        if (_isOnBoardOrGoal(to) &&
            !_hasSegment(_ball, to) &&
            !_isTracedMarginSegment(_ball, to) &&
            !_isBlockedCornerCut(_ball, to)) {
          options.add(to);
        }
      }
    }
    return options;
  }

  String _pointKey(GamePoint point) => '${point.x},${point.y}';

  String _segmentKey(GamePoint a, GamePoint b) {
    final ak = _pointKey(a);
    final bk = _pointKey(b);
    return ak.compareTo(bk) <= 0 ? '$ak|$bk' : '$bk|$ak';
  }

  bool _hasSegment(GamePoint from, GamePoint to) =>
      _segments.contains(_segmentKey(from, to));

  bool _isOnBoardOrGoal(GamePoint point) {
    final inMain =
        point.x >= 0 &&
        point.x < _width &&
        point.y > _topGoalY &&
        point.y < _bottomGoalY;
    final inGate =
        point.x >= _goalXMin &&
        point.x <= _goalXMax &&
        (point.y == _topGoalY || point.y == _bottomGoalY);
    return inMain || inGate;
  }

  bool _isBoundaryPoint(GamePoint point) {
    return point.x == 0 ||
        point.x == _width - 1 ||
        point.y == 1 ||
        point.y == _height - 2;
  }

  bool _isTracedMarginSegment(GamePoint from, GamePoint to) {
    final dx = (from.x - to.x).abs();
    final dy = (from.y - to.y).abs();
    if (dx + dy != 1) return false;

    final verticalSide =
        from.x == to.x &&
        (from.x == 0 || from.x == _width - 1) &&
        from.y >= 1 &&
        from.y <= _height - 2 &&
        to.y >= 1 &&
        to.y <= _height - 2;
    if (verticalSide) return true;

    final horizontalPitchEdge =
        from.y == to.y &&
        (from.y == 1 || from.y == _height - 2) &&
        from.x >= 0 &&
        from.x < _width &&
        to.x >= 0 &&
        to.x < _width;
    if (!horizontalPitchEdge) return false;

    final inGateMouth =
        (from.x < to.x ? from.x : to.x) >= _goalXMin &&
        (from.x > to.x ? from.x : to.x) <= _goalXMax;
    return !inGateMouth;
  }

  bool _isBlockedCornerCut(GamePoint from, GamePoint to) {
    final diagonal = (from.x - to.x).abs() == 1 && (from.y - to.y).abs() == 1;
    if (!diagonal) return false;
    final touchesTopOutside =
        (from.y == 1 && to.y == 0) || (from.y == 0 && to.y == 1);
    final touchesBottomOutside =
        (from.y == _height - 2 && to.y == _height - 1) ||
        (from.y == _height - 1 && to.y == _height - 2);
    if ((touchesTopOutside || touchesBottomOutside) &&
        (to.x < _goalXMin ||
            to.x > _goalXMax ||
            from.x < _goalXMin ||
            from.x > _goalXMax)) {
      return true;
    }
    return false;
  }

  (String, String)? _goalForMove(String playerId, GamePoint target) {
    if (target.y != _topGoalY && target.y != _bottomGoalY) return null;
    final attacksTop = playerId == 'p1';
    final scoredOpponentGoal =
        (attacksTop && target.y == _topGoalY) ||
        (!attacksTop && target.y == _bottomGoalY);
    if (scoredOpponentGoal) {
      return (playerId, '${_nameFor(playerId)} scored!');
    }
    final winner = _otherPlayer(playerId);
    return (winner, 'Own goal by ${_nameFor(playerId)}.');
  }

  String _otherPlayer(String id) => id == 'p1' ? 'p2' : 'p1';
  String _nameFor(String id) => id == 'p1' ? _blueName : _redName;
  void _bumpVersion() => _version += 1;
}

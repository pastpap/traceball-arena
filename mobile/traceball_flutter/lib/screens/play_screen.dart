import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/board_snapshot.dart';
import '../models/game_history_entry.dart';
import '../services/game_history_store.dart';
import '../services/identity_store.dart';
import '../services/notification_preferences_store.dart';
import '../services/traceball_client.dart';
import '../widgets/traceball_board.dart';

class PlayScreen extends StatefulWidget {
  const PlayScreen({
    required this.client,
    required this.boardCode,
    required this.identity,
    this.notifications,
    this.createdBoard = false,
    super.key,
  });

  final TraceballClient client;
  final String boardCode;
  final AnonymousIdentity identity;
  final NotificationPreferences? notifications;
  final bool createdBoard;

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> with WidgetsBindingObserver {
  final _notificationStore = NotificationPreferencesStore();
  final _historyStore = GameHistoryStore();
  late NotificationPreferences _notifications;
  Timer? _clockTimer;
  BoardSnapshot? _lastSnapshot;
  String? _acknowledgedWinnerKey;
  bool _winnerDialogOpen = false;
  final Set<String> _recordedRounds = <String>{};
  late final String _historySessionId =
      'LOCAL-${DateTime.now().microsecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    _notifications =
        widget.notifications ??
        const NotificationPreferences(
          turnAlertsEnabled: true,
          boardActivityAlertsEnabled: true,
          hapticsEnabled: true,
        );
    _lastSnapshot = widget.client.snapshot;
    WidgetsBinding.instance.addObserver(this);
    widget.client.addListener(_onClientChanged);
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    widget.client.openBoard(
      boardCode: widget.boardCode,
      clientId: widget.identity.clientId,
      name: widget.identity.name,
      createdBoard: widget.createdBoard,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeShowWinnerDialog(widget.client.snapshot);
    });
  }

  void _onClientChanged() {
    final previous = _lastSnapshot;
    final next = widget.client.snapshot;
    if (previous != null && next != null && next.version > previous.version) {
      _runLocalHooks(previous, next);
    }
    if (next != null &&
        next.status == 'finished' &&
        next.winner != null &&
        (previous == null || _winnerKey(previous) != _winnerKey(next))) {
      unawaited(_recordFinishedRound(next));
    }
    _lastSnapshot = next;
    if (mounted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeShowWinnerDialog(next);
      });
    }
  }

  String _winnerKey(BoardSnapshot snapshot) =>
      '${snapshot.boardCode}|${snapshot.status}|${snapshot.winner}|'
      '${snapshot.blueScore}|${snapshot.redScore}|${snapshot.endReason}';

  Future<void> _recordFinishedRound(BoardSnapshot snapshot) async {
    final key = _winnerKey(snapshot);
    if (!_recordedRounds.add(key)) return;
    await _historyStore.record(
      GameHistoryEntry.fromSnapshot(
        snapshot: snapshot,
        isLocalGame: widget.client.isLocalGame,
        sessionId: _historySessionId,
      ),
    );
  }

  Future<void> _maybeShowWinnerDialog(BoardSnapshot? snapshot) async {
    if (!mounted ||
        _winnerDialogOpen ||
        snapshot == null ||
        (snapshot.status != 'finished' && snapshot.winner == null)) {
      if (snapshot != null &&
          snapshot.status != 'finished' &&
          snapshot.winner == null) {
        _acknowledgedWinnerKey = null;
      }
      return;
    }

    final key = _winnerKey(snapshot);
    if (_acknowledgedWinnerKey == key) return;

    _winnerDialogOpen = true;
    final winner = snapshot.winner == null
        ? null
        : snapshot.seat(snapshot.winner!).name;
    final reason = snapshot.endReason?.trim();
    final canStartNextRound =
        widget.client.playerId != null && snapshot.status == 'finished';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          key: const ValueKey<String>('winner-dialog'),
          icon: const Icon(Icons.emoji_events, color: Color(0xFFFACC15)),
          title: Text(winner == null ? 'Round complete' : '$winner wins!'),
          content: Text(
            reason == null || reason.isEmpty
                ? 'The round is complete.'
                : reason,
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                if (canStartNextRound) {
                  widget.client.nextRound();
                }
              },
              child: Text(canStartNextRound ? 'Next round' : 'Continue'),
            ),
          ],
        ),
      ),
    );

    _acknowledgedWinnerKey = key;
    _winnerDialogOpen = false;
  }

  void _runLocalHooks(BoardSnapshot previous, BoardSnapshot next) {
    if (!mounted) return;
    final ownSeat = widget.client.playerId;
    if (_notifications.turnAlertsEnabled &&
        ownSeat != null &&
        previous.turn != next.turn &&
        next.turn == ownSeat &&
        next.status == 'playing' &&
        !next.isPaused) {
      _haptic(HapticFeedback.mediumImpact);
      _showHookSnack('Your turn.');
    }

    if (_notifications.boardActivityAlertsEnabled) {
      if (previous.status != next.status && next.status == 'finished') {
        _haptic(HapticFeedback.heavyImpact);
      }
      if ((previous.red.canBeFreed != next.red.canBeFreed &&
              next.red.canBeFreed) ||
          (previous.blue.canBeFreed != next.blue.canBeFreed &&
              next.blue.canBeFreed)) {
        _haptic(HapticFeedback.lightImpact);
        _showHookSnack('A disconnected seat can now be made available.');
      }
    }
  }

  Future<void> _haptic(Future<void> Function() trigger) async {
    if (!_notifications.hapticsEnabled) return;
    await trigger();
  }

  void _showHookSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _setNotifications(NotificationPreferences next) async {
    setState(() {
      _notifications = next;
    });
    await _notificationStore.save(next);
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.client.removeListener(_onClientChanged);
    widget.client.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    widget.client.setAppActive(active);
  }

  Future<void> _copyInvite() async {
    await Clipboard.setData(
      ClipboardData(text: widget.client.inviteUrl(widget.boardCode)),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Invite link copied.')));
  }

  Future<void> _confirmLeave() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave board?'),
        content: const Text(
          'If your opponent is active (or still within reconnect grace), '
          'leaving counts as a forfeit and awards them the point.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Leave board'),
          ),
        ],
      ),
    );
    if (shouldLeave != true || !mounted) return;
    widget.client.leave();
    Navigator.of(context).pop();
  }

  String? _graceLabel(BoardSeat seat) {
    if (!seat.isDisconnected || seat.canBeFreedAt == null) return null;
    final remainingMs =
        seat.canBeFreedAt! - DateTime.now().millisecondsSinceEpoch;
    final remaining = remainingMs > 0
        ? Duration(milliseconds: remainingMs)
        : Duration.zero;
    if (remaining == Duration.zero) return 'Grace ended';
    final seconds = remaining.inSeconds % 60;
    final minutes = remaining.inMinutes;
    return 'Grace ${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _openNotificationHooksSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Push notifications (coming soon)',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Native push delivery is disabled in this build. '
                'These toggles only affect local in-app alert hooks.',
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                value: _notifications.turnAlertsEnabled,
                title: const Text('Local turn-ready alerts'),
                onChanged: (value) => _setNotifications(
                  _notifications.copyWith(turnAlertsEnabled: value),
                ),
              ),
              SwitchListTile(
                value: _notifications.boardActivityAlertsEnabled,
                title: const Text('Local board activity alerts'),
                onChanged: (value) => _setNotifications(
                  _notifications.copyWith(boardActivityAlertsEnabled: value),
                ),
              ),
              SwitchListTile(
                value: _notifications.hapticsEnabled,
                title: const Text('Haptics for turn/goal prompts'),
                onChanged: (value) => _setNotifications(
                  _notifications.copyWith(hapticsEnabled: value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _StatusPresentation _statusPresentation() {
    final client = widget.client;
    final state = client.snapshot;
    if (client.reconnecting) {
      return const _StatusPresentation(
        title: 'Reconnecting',
        subtitle: 'Trying to restore the board socket.',
        icon: Icons.wifi_tethering_off_rounded,
        color: Color(0xFFF59E0B),
      );
    }

    if (state == null) {
      return _StatusPresentation(
        title: client.connected ? 'Opening board' : 'Connecting',
        subtitle: 'Waiting for an authoritative state snapshot.',
        icon: Icons.sync,
        color: Colors.white.withValues(alpha: 0.9),
      );
    }

    final disconnected = [
      state.blue,
      state.red,
    ].where((seat) => seat.isDisconnected).toList(growable: false);
    if (disconnected.isNotEmpty) {
      final seat = disconnected.first;
      final grace = _graceLabel(seat);
      return _StatusPresentation(
        title: seat.canBeFreed
            ? 'Seat can be made available'
            : 'Player disconnected',
        subtitle: grace == null
            ? 'Waiting for reconnect.'
            : seat.canBeFreed
            ? '$grace · Free seat to continue.'
            : '$grace · Waiting for reconnect.',
        icon: Icons.person_off,
        color: const Color(0xFFF59E0B),
      );
    }

    if (state.status == 'finished') {
      return const _StatusPresentation(
        title: 'Round complete',
        subtitle: 'Press Next round to continue play.',
        icon: Icons.emoji_events,
        color: Color(0xFFFACC15),
      );
    }

    if (state.isPaused) {
      return const _StatusPresentation(
        title: 'Session paused',
        subtitle: 'Only the current-turn player can resume.',
        icon: Icons.pause_circle_filled_rounded,
        color: Color(0xFF93C5FD),
      );
    }

    if (state.status == 'waiting') {
      if (client.playerId == null) {
        return _StatusPresentation(
          title: client.waitingListMember ? 'Waiting list' : 'Watch mode',
          subtitle: client.waitingListMember
              ? 'You are queued for the next open seat.'
              : 'No seat right now. Join waiting list to queue.',
          icon: client.waitingListMember
              ? Icons.hourglass_top_rounded
              : Icons.remove_red_eye_rounded,
          color: const Color(0xFF93C5FD),
        );
      }
      return const _StatusPresentation(
        title: 'Waiting for opponent',
        subtitle: 'Share the board code to start.',
        icon: Icons.group_add_rounded,
        color: Color(0xFF93C5FD),
      );
    }

    if (client.playerId == null) {
      return const _StatusPresentation(
        title: 'Watching live',
        subtitle: 'Server is authoritative for active turns.',
        icon: Icons.remove_red_eye_rounded,
        color: Color(0xFF93C5FD),
      );
    }

    if (client.isLocalGame) {
      return _StatusPresentation(
        title: state.turn == 'p1'
            ? '${state.blue.name} turn'
            : '${state.red.name} turn',
        subtitle: 'Local match on this device.',
        icon: Icons.sports_soccer_rounded,
        color: state.turn == 'p1'
            ? const Color(0xFF60A5FA)
            : const Color(0xFFF87171),
      );
    }

    return _StatusPresentation(
      title: state.turn == client.playerId ? 'Your turn' : 'Opponent turn',
      subtitle: state.turn == 'p1'
          ? '${state.blue.name} is active'
          : '${state.red.name} is active',
      icon: state.turn == client.playerId
          ? Icons.touch_app_rounded
          : Icons.timer_outlined,
      color: state.turn == 'p1'
          ? const Color(0xFF60A5FA)
          : const Color(0xFFF87171),
    );
  }

  @override
  Widget build(BuildContext context) {
    final client = widget.client;
    final state = client.snapshot;
    final isFull = state != null && !state.blue.isVacant && !state.red.isVacant;
    final ownSeat = client.playerId == null
        ? null
        : state?.seat(client.playerId!);
    final status = _statusPresentation();
    final disconnectedSeatId = state == null
        ? null
        : state.blue.canBeFreed
        ? 'p1'
        : state.red.canBeFreed
        ? 'p2'
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.client.isLocalGame
              ? 'Local game'
              : 'Board ${widget.boardCode}',
        ),
        actions: [
          IconButton(
            onPressed: _openNotificationHooksSheet,
            tooltip: 'Alert settings (local-only)',
            icon: const Icon(Icons.notifications_active_outlined),
          ),
          if (!widget.client.isLocalGame)
            IconButton(
              onPressed: _copyInvite,
              tooltip: 'Copy invite link',
              icon: const Icon(Icons.ios_share),
            ),
        ],
      ),
      body: SafeArea(
        child: state == null
            ? _LoadingBoard(error: client.error, code: widget.boardCode)
            : ListView(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                children: [
                  if (client.error != null)
                    _ErrorBanner(
                      message: client.error!,
                      onDismiss: client.clearError,
                    ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'STATUS',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  letterSpacing: 1.2,
                                  color: Colors.white70,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(status.icon, color: status.color),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  status.title,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            status.subtitle,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _Score(
                                label: state.blue.name,
                                color: const Color(0xFF60A5FA),
                              ),
                              Text(
                                '${state.blueScore}  —  ${state.redScore}',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium,
                              ),
                              _Score(
                                label: state.red.name,
                                color: const Color(0xFFF87171),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'v${state.version} · ${state.moves.length} moves · '
                            '${state.watchers.length} watching · '
                            '${state.waitingList.length} waiting',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Blue: ${state.blue.status}${_graceLabel(state.blue) == null ? '' : ' (${_graceLabel(state.blue)})'} · '
                            'Red: ${state.red.status}${_graceLabel(state.red) == null ? '' : ' (${_graceLabel(state.red)})'}',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: _BoardStage(
                      snapshot: state,
                      ownSeatId: client.playerId,
                      onMove: client.moveTo,
                      onInvalidMove: () {
                        _haptic(HapticFeedback.selectionClick);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: widget.client.isLocalGame
                            ? null
                            : () async {
                                await Clipboard.setData(
                                  ClipboardData(text: widget.boardCode),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Board code copied.'),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.copy),
                        label: Text(
                          widget.client.isLocalGame
                              ? 'Local board'
                              : 'Copy code',
                        ),
                      ),
                      if (client.playerId == null && state.blue.isVacant)
                        FilledButton(
                          onPressed: () => client.claimSeat('p1'),
                          child: const Text('Join Blue'),
                        ),
                      if (client.playerId == null && state.red.isVacant)
                        FilledButton(
                          onPressed: () => client.claimSeat('p2'),
                          child: const Text('Join Red'),
                        ),
                      if (client.playerId == null &&
                          isFull &&
                          !client.waitingListMember)
                        FilledButton.icon(
                          onPressed: client.joinWaitingList,
                          icon: const Icon(Icons.hourglass_top),
                          label: const Text('Join waiting list'),
                        ),
                      if (client.playerId == null && client.waitingListMember)
                        OutlinedButton.icon(
                          onPressed: client.leaveWaitingList,
                          icon: const Icon(Icons.person_remove),
                          label: const Text('Leave waiting list'),
                        ),
                      if (ownSeat != null &&
                          (state.status == 'playing' || state.isPaused))
                        FilledButton.tonalIcon(
                          onPressed: state.isPaused
                              ? (state.turn == client.playerId
                                    ? client.resume
                                    : null)
                              : (state.turn == client.playerId
                                    ? client.pause
                                    : null),
                          icon: Icon(
                            state.isPaused ? Icons.play_arrow : Icons.pause,
                          ),
                          label: Text(state.isPaused ? 'Resume' : 'Pause'),
                        ),
                      if (ownSeat != null && state.status == 'finished')
                        FilledButton.icon(
                          onPressed: client.nextRound,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Next round'),
                        ),
                      if (ownSeat != null && disconnectedSeatId != null)
                        FilledButton.tonalIcon(
                          onPressed: () => client.freeSeat(disconnectedSeatId),
                          icon: const Icon(Icons.person_off),
                          label: const Text('Make seat available'),
                        ),
                      if (ownSeat != null)
                        TextButton.icon(
                          onPressed: _confirmLeave,
                          icon: const Icon(Icons.exit_to_app),
                          label: const Text('Leave board…'),
                        ),
                    ],
                  ),
                  if (state.endReason != null) ...[
                    const SizedBox(height: 12),
                    Text(state.endReason!, textAlign: TextAlign.center),
                  ],
                ],
              ),
      ),
    );
  }
}

class _LoadingBoard extends StatelessWidget {
  const _LoadingBoard({required this.code, this.error});

  final String code;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 18),
            Text('Opening board $code…'),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MaterialBanner(
        content: Text(message),
        actions: [
          TextButton(onPressed: onDismiss, child: const Text('Dismiss')),
        ],
      ),
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 90,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _BoardStage extends StatelessWidget {
  const _BoardStage({
    required this.snapshot,
    required this.ownSeatId,
    required this.onMove,
    this.onInvalidMove,
  });

  final BoardSnapshot snapshot;
  final String? ownSeatId;
  final ValueChanged<GamePoint> onMove;
  final VoidCallback? onInvalidMove;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PlayerBadge(
              label: 'Red',
              name: snapshot.red.name,
              score: snapshot.redScore,
              color: const Color(0xFFF87171),
              isActive: snapshot.turn == 'p2',
            ),
            const SizedBox(height: 10),
            TraceballBoard(
              snapshot: snapshot,
              playerId: ownSeatId,
              onMove: onMove,
              onInvalidMove: onInvalidMove,
            ),
            const SizedBox(height: 10),
            _PlayerBadge(
              label: 'Blue',
              name: snapshot.blue.name,
              score: snapshot.blueScore,
              color: const Color(0xFF60A5FA),
              isActive: snapshot.turn == 'p1',
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerBadge extends StatelessWidget {
  const _PlayerBadge({
    required this.label,
    required this.name,
    required this.score,
    required this.color,
    required this.isActive,
  });

  final String label;
  final String name;
  final int score;
  final Color color;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final border = isActive ? color.withValues(alpha: 0.95) : Colors.white24;
    final glow = isActive
        ? [
            BoxShadow(
              color: color.withValues(alpha: 0.34),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ]
        : const <BoxShadow>[];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: isActive ? 2 : 1),
        boxShadow: glow,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (isActive)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                'TURN',
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          Text(
            '$score',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPresentation {
  const _StatusPresentation({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
}

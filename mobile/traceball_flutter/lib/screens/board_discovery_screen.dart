import 'package:material_ui/material_ui.dart';

import '../models/board_summary.dart';
import '../services/board_discovery_service.dart';
import '../services/identity_store.dart';
import '../services/notification_preferences_store.dart';
import '../services/traceball_client.dart';
import 'play_screen.dart';

class BoardDiscoveryScreen extends StatefulWidget {
  const BoardDiscoveryScreen({
    required this.baseUrl,
    required this.identity,
    required this.notifications,
    super.key,
  });

  final String baseUrl;
  final AnonymousIdentity identity;
  final NotificationPreferences? notifications;

  @override
  State<BoardDiscoveryScreen> createState() => _BoardDiscoveryScreenState();
}

class _BoardDiscoveryScreenState extends State<BoardDiscoveryScreen> {
  late final BoardDiscoveryService _service;
  bool _loading = true;
  String? _error;
  List<BoardSummary> _boards = const <BoardSummary>[];

  @override
  void initState() {
    super.initState();
    _service = BoardDiscoveryService(baseUrl: widget.baseUrl);
    _refresh();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final boards = await _service.fetchBoards(
        clientId: widget.identity.clientId,
      );
      if (!mounted) return;
      setState(() {
        _boards = boards;
      });
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        _error = exception.toString();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openBoard(BoardSummary board) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayScreen(
          client: TraceballClient(baseUrl: widget.baseUrl),
          boardCode: board.roomId,
          identity: widget.identity,
          notifications: widget.notifications,
        ),
      ),
    );
    if (!mounted) return;
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live boards'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    if (_error != null)
                      Card(
                        color: Theme.of(context).colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(_error!),
                        ),
                      ),
                    if (_boards.isEmpty && _error == null)
                      const _EmptyBoards()
                    else
                      ..._boards.map(
                        (board) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _BoardCard(
                            board: board,
                            onOpen: () => _openBoard(board),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.board, required this.onOpen});

  final BoardSummary board;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    final metaStyle = Theme.of(context).textTheme.labelMedium;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    board.roomId,
                    style: titleStyle?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(
                  label: Text(board.state),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Blue: ${board.blueName} (${board.blueStatus}) · '
              'Red: ${board.redName} (${board.redStatus})',
            ),
            const SizedBox(height: 6),
            Text(
              'Score ${board.blueScore}-${board.redScore} · '
              '${board.moveCount} moves · '
              '${board.occupiedCount}/2 occupied · '
              '${board.vacantCount} vacant',
              style: metaStyle,
            ),
            if (board.lastActivityAt != null || board.expiresAt != null) ...[
              const SizedBox(height: 4),
              Text(
                'Last activity: ${_relativeTime(board.lastActivityAt)} · '
                'Expires: ${_relativeTime(board.expiresAt)}',
                style: metaStyle,
              ),
            ],
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: onOpen,
              icon: const Icon(Icons.open_in_new),
              label: Text(board.isFull ? 'Watch board' : 'Open board'),
            ),
          ],
        ),
      ),
    );
  }

  String _relativeTime(int? timestampMs) {
    if (timestampMs == null || timestampMs <= 0) return 'unknown';
    final now = DateTime.now().millisecondsSinceEpoch;
    final deltaMs = now - timestampMs;
    final absoluteMinutes = deltaMs.abs() ~/ 60000;
    if (absoluteMinutes < 1) return 'just now';
    if (absoluteMinutes < 60) {
      return deltaMs >= 0
          ? '${absoluteMinutes}m ago'
          : 'in ${absoluteMinutes}m';
    }
    final absoluteHours = absoluteMinutes ~/ 60;
    if (absoluteHours < 24) {
      return deltaMs >= 0 ? '${absoluteHours}h ago' : 'in ${absoluteHours}h';
    }
    final absoluteDays = absoluteHours ~/ 24;
    return deltaMs >= 0 ? '${absoluteDays}d ago' : 'in ${absoluteDays}d';
  }
}

class _EmptyBoards extends StatelessWidget {
  const _EmptyBoards();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.grid_off, size: 36),
            const SizedBox(height: 12),
            Text(
              'No active public boards right now.',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const Text(
              'Create a board from Home, then invite a friend to join.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

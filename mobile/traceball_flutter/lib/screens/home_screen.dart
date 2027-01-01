import 'package:material_ui/material_ui.dart';

import '../services/deep_link_service.dart';
import '../services/identity_store.dart';
import '../services/notification_preferences_store.dart';
import '../services/traceball_client.dart';
import 'board_discovery_screen.dart';
import 'enter_board_screen.dart';
import 'play_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.baseUrl, super.key});

  final String baseUrl;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _nameController = TextEditingController();
  final _identityStore = IdentityStore();
  final _notificationStore = NotificationPreferencesStore();
  final _deepLinkService = DeepLinkService();
  AnonymousIdentity? _identity;
  NotificationPreferences? _notifications;
  String? _pendingBoardFromLink;
  bool _busy = false;
  int _moveTimeLimitSeconds = 15;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadIdentity();
    _loadNotifications();
    _startDeepLinkHandling();
  }

  Future<void> _loadIdentity() async {
    final identity = await _identityStore.load();
    if (!mounted) return;
    _identity = identity;
    _nameController.text = identity.name;
    setState(() {});
    await _consumePendingLink();
  }

  Future<void> _loadNotifications() async {
    final preferences = await _notificationStore.load();
    if (!mounted) return;
    setState(() {
      _notifications = preferences;
    });
  }

  Future<void> _startDeepLinkHandling() async {
    try {
      _deepLinkService.boardCodes.listen((code) async {
        _pendingBoardFromLink = code;
        await _consumePendingLink();
      });
      await _deepLinkService.start();
    } catch (_) {
      // Deep links are additive; manual board-open still works when unavailable.
    }
  }

  Future<void> _consumePendingLink() async {
    final identity = _identity;
    final code = _pendingBoardFromLink;
    if (identity == null || code == null || _busy) return;
    _pendingBoardFromLink = null;
    final name = _name();
    await _identityStore.saveName(name);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayScreen(
          client: TraceballClient(baseUrl: widget.baseUrl),
          boardCode: code,
          identity: AnonymousIdentity(clientId: identity.clientId, name: name),
          notifications: _notifications,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _deepLinkService.dispose();
    super.dispose();
  }

  Future<void> _createBoard() async {
    final identity = _identity;
    if (identity == null || _busy) return;
    final name = _name();
    await _identityStore.saveName(name);
    setState(() {
      _busy = true;
      _error = null;
    });
    final client = TraceballClient(baseUrl: widget.baseUrl);
    try {
      final code = await client.createBoard(
        clientId: identity.clientId,
        moveTimeLimitSeconds: _moveTimeLimitSeconds,
      );
      if (!mounted) {
        client.dispose();
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlayScreen(
            client: client,
            boardCode: code,
            identity: AnonymousIdentity(
              clientId: identity.clientId,
              name: name,
            ),
            notifications: _notifications,
            createdBoard: true,
          ),
        ),
      );
    } catch (exception) {
      client.dispose();
      if (mounted) _error = exception.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startLocalGame() async {
    if (_busy) return;
    final blueName = _name();
    await _identityStore.saveName(blueName);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayScreen(
          client: TraceballClient.localGame(blueName: blueName, redName: 'Red'),
          boardCode: 'LOCAL',
          identity: AnonymousIdentity(
            clientId: _identity?.clientId ?? 'local-device',
            name: blueName,
          ),
          notifications: _notifications,
        ),
      ),
    );
  }

  String _name() {
    final value = _nameController.text.trim();
    return value.isEmpty ? 'Player' : value;
  }

  Future<void> _updateNotifications(NotificationPreferences next) async {
    await _notificationStore.save(next);
    if (!mounted) return;
    setState(() {
      _notifications = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final identity = _identity;
    final notifications = _notifications;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 42),
                const Icon(Icons.sports_soccer, size: 64),
                const SizedBox(height: 20),
                Text(
                  'Traceball Arena',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Online boards + local game. No account required.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 36),
                TextField(
                  controller: _nameController,
                  enabled: identity != null && !_busy,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Your name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                DropdownButtonFormField<int>(
                  initialValue: _moveTimeLimitSeconds,
                  decoration: const InputDecoration(
                    labelText: 'Online move timer',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Off')),
                    DropdownMenuItem(value: 5, child: Text('5s')),
                    DropdownMenuItem(value: 10, child: Text('10s')),
                    DropdownMenuItem(value: 15, child: Text('15s')),
                    DropdownMenuItem(value: 20, child: Text('20s')),
                    DropdownMenuItem(value: 30, child: Text('30s')),
                  ],
                  onChanged: identity == null || _busy
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() {
                            _moveTimeLimitSeconds = value;
                          });
                        },
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: identity == null || _busy ? null : _createBoard,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add),
                  label: const Text('Create a board'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: identity == null || _busy ? null : _startLocalGame,
                  icon: const Icon(Icons.smartphone),
                  label: const Text('Local game (same device)'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: identity == null || _busy
                      ? null
                      : () async {
                          final name = _name();
                          await _identityStore.saveName(name);
                          if (!context.mounted) return;
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => EnterBoardScreen(
                                baseUrl: widget.baseUrl,
                                identity: AnonymousIdentity(
                                  clientId: identity.clientId,
                                  name: name,
                                ),
                                notifications: notifications,
                              ),
                            ),
                          );
                        },
                  icon: const Icon(Icons.key),
                  label: const Text('Enter a board code'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: identity == null || _busy
                      ? null
                      : () async {
                          final name = _name();
                          await _identityStore.saveName(name);
                          if (!context.mounted) return;
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => BoardDiscoveryScreen(
                                baseUrl: widget.baseUrl,
                                identity: AnonymousIdentity(
                                  clientId: identity.clientId,
                                  name: name,
                                ),
                                notifications: notifications,
                              ),
                            ),
                          );
                        },
                  icon: const Icon(Icons.travel_explore),
                  label: const Text('Browse live boards'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (notifications != null) ...[
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Push notifications (coming soon)',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Native push delivery is disabled in this build. '
                            'These toggles only control local in-app alerts and '
                            'save preferences for future push channels.',
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: notifications.turnAlertsEnabled,
                            onChanged: (value) {
                              _updateNotifications(
                                notifications.copyWith(
                                  turnAlertsEnabled: value,
                                ),
                              );
                            },
                            title: const Text('Local turn-ready alerts'),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: notifications.boardActivityAlertsEnabled,
                            onChanged: (value) {
                              _updateNotifications(
                                notifications.copyWith(
                                  boardActivityAlertsEnabled: value,
                                ),
                              );
                            },
                            title: const Text('Local board activity alerts'),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: notifications.hapticsEnabled,
                            onChanged: (value) {
                              _updateNotifications(
                                notifications.copyWith(hapticsEnabled: value),
                              );
                            },
                            title: const Text('Haptics for turn/goal prompts'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 36),
                const Text(
                  'Online play is free and anonymous in this first version. '
                  'The server remains authoritative for turns and scoring.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

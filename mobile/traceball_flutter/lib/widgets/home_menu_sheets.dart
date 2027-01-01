import 'package:material_ui/material_ui.dart';

import '../models/game_history_entry.dart';
import '../services/game_history_store.dart';
import '../services/notification_preferences_store.dart';

typedef NotificationPreferencesChanged = Future<void> Function(
  NotificationPreferences preferences,
);

Future<void> showHomeMenuSheet({
  required BuildContext context,
  required NotificationPreferences? notifications,
  required NotificationPreferencesChanged onNotificationsChanged,
}) async {
  final selection = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                'Menu',
                style: Theme.of(sheetContext).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Traceball Arena'),
            ),
            const Divider(),
            _MenuItem(
              icon: Icons.settings_outlined,
              title: 'Settings',
              subtitle: 'Alerts and haptics',
              onTap: () => Navigator.of(sheetContext).pop('settings'),
            ),
            _MenuItem(
              icon: Icons.history,
              title: 'Game History',
              subtitle: 'Previous Games',
              onTap: () => Navigator.of(sheetContext).pop('history'),
            ),
            _MenuItem(
              icon: Icons.menu_book_outlined,
              title: 'Game Rules',
              subtitle: 'How to play Traceball',
              onTap: () => Navigator.of(sheetContext).pop('rules'),
            ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted) return;
  switch (selection) {
    case 'settings':
      if (notifications != null) {
        await showSettingsSheet(
          context: context,
          notifications: notifications,
          onNotificationsChanged: onNotificationsChanged,
        );
      }
    case 'history':
      await showGameHistorySheet(context: context);
    case 'rules':
      await showGameRulesSheet(context: context);
  }
}

Future<void> showSettingsSheet({
  required BuildContext context,
  required NotificationPreferences notifications,
  required NotificationPreferencesChanged onNotificationsChanged,
}) async {
  var current = notifications;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: StatefulBuilder(
        builder: (context, setSheetState) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Settings',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Choose how Traceball gets your attention. Native push is '
                'not enabled in this build; these controls apply to local '
                'in-app alerts and haptics.',
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: current.turnAlertsEnabled,
                title: const Text('Local turn-ready alerts'),
                subtitle: const Text('Alert when your next turn is ready.'),
                onChanged: (value) async {
                  final next = current.copyWith(turnAlertsEnabled: value);
                  await onNotificationsChanged(next);
                  if (context.mounted) setSheetState(() => current = next);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: current.boardActivityAlertsEnabled,
                title: const Text('Local board activity alerts'),
                subtitle: const Text('Alert on round and board activity.'),
                onChanged: (value) async {
                  final next = current.copyWith(
                    boardActivityAlertsEnabled: value,
                  );
                  await onNotificationsChanged(next);
                  if (context.mounted) setSheetState(() => current = next);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: current.hapticsEnabled,
                title: const Text('Haptics for turn/goal prompts'),
                subtitle: const Text('Use subtle vibration for key moments.'),
                onChanged: (value) async {
                  final next = current.copyWith(hapticsEnabled: value);
                  await onNotificationsChanged(next);
                  if (context.mounted) setSheetState(() => current = next);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showGameHistorySheet({required BuildContext context}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.68,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Game History',
                style: Theme.of(sheetContext).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Previous Games',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              const Text('Rounds completed on this device.'),
              const SizedBox(height: 16),
              Expanded(
                child: FutureBuilder<List<GameHistoryEntry>>(
                  future: GameHistoryStore().load(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final entries = snapshot.data!;
                    if (entries.isEmpty) {
                      return const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.history,
                              size: 52,
                              color: Colors.white38,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'No previous games yet.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            SizedBox(height: 4),
                            Text('Finished rounds will appear here.'),
                          ],
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) =>
                          _HistoryEntryCard(entry: entries[index]),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showGameRulesSheet({required BuildContext context}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Game Rules',
                style: Theme.of(sheetContext).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text('Traceball is a fast game of connected moves.'),
              const SizedBox(height: 16),
              const Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _RuleItem(
                        icon: Icons.timeline,
                        text:
                            'Move the ball one grid point on each turn, in any '
                            'available direction.',
                      ),
                      _RuleItem(
                        icon: Icons.restart_alt,
                        text:
                            'Bouncing on a visited point or wall is allowed, '
                            'but a traced segment cannot be crossed or reused.',
                      ),
                      _RuleItem(
                        icon: Icons.sports_soccer,
                        text:
                            'Score by moving the ball into your opponent’s '
                            'goal gate.',
                      ),
                      _RuleItem(
                        icon: Icons.block,
                        text:
                            'If you have no legal move, your opponent wins '
                            'the round.',
                      ),
                      _RuleItem(
                        icon: Icons.timer_outlined,
                        text:
                            'In timed online games, an expired turn passes to '
                            'the other player.',
                      ),
                      SizedBox(height: 12),
                      Text(
                        'A variant of Paper Soccer. First to the agreed score '
                        'wins the match.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _HistoryEntryCard extends StatelessWidget {
  const _HistoryEntryCard({required this.entry});

  final GameHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(entry.endedAt);
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(entry.endedAt));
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
                    '${entry.blueName} vs ${entry.redName}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Chip(
                  label: Text(entry.mode),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${entry.blueScore} – ${entry.redScore}  ·  ${entry.winnerName}',
            ),
            if (entry.endReason.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                entry.endReason,
                style: const TextStyle(color: Colors.white70),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              '$date · $time',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleItem extends StatelessWidget {
  const _RuleItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

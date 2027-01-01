import 'package:material_ui/material_ui.dart';

import '../services/identity_store.dart';
import '../services/notification_preferences_store.dart';
import '../services/traceball_client.dart';
import 'play_screen.dart';

class EnterBoardScreen extends StatefulWidget {
  const EnterBoardScreen({
    required this.baseUrl,
    required this.identity,
    required this.notifications,
    super.key,
  });

  final String baseUrl;
  final AnonymousIdentity identity;
  final NotificationPreferences? notifications;

  static String? parseBoardCodeInput(String input) {
    final code = input.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{6,32}$').hasMatch(code)) {
      return null;
    }
    return code;
  }

  @override
  State<EnterBoardScreen> createState() => _EnterBoardScreenState();
}

class _EnterBoardScreenState extends State<EnterBoardScreen> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openBoard() {
    final code = EnterBoardScreen.parseBoardCodeInput(_controller.text);
    if (code == null) {
      setState(() => _error = 'Enter a valid board code.');
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PlayScreen(
          client: TraceballClient(baseUrl: widget.baseUrl),
          boardCode: code,
          identity: widget.identity,
          notifications: widget.notifications,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Open a board')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Ask a friend for the board code, then paste it below.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _controller,
                    autofocus: true,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => _openBoard(),
                    decoration: InputDecoration(
                      labelText: 'Board code',
                      errorText: _error,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _openBoard,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Open board'),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'If one seat is free, you join it automatically. '
                    'Full boards open in watch-only mode.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

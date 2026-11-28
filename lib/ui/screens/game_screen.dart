import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme.dart';
import '../../game/models.dart';
import '../../net/session.dart';
import '../widgets/common.dart';
import 'lobby_view.dart';
import 'summary_view.dart';
import 'table_view.dart';

/// Owns a [GameSession] for its lifetime and swaps between lobby, table and
/// summary as the shared game status changes.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.session});
  final GameSession session;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final StreamSubscription<String> _errSub;
  bool _closedShown = false;

  GameSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _errSub = s.errors.listen((m) {
      if (mounted) showError(context, m);
    });
    s.addListener(_onSession);
  }

  void _onSession() {
    if (s.status == LinkStatus.closed && !_closedShown && !s.isHost) {
      _closedShown = true;
      _showClosed();
    }
  }

  Future<void> _showClosed() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: const Text('Table closed'),
        content: Text(s.closeReason ?? 'You were disconnected.'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<bool> _confirmLeave() async {
    final ended = s.state?.status == GameStatus.ended;
    if (ended) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(s.isHost ? Icons.power_settings_new_rounded
            : Icons.logout_rounded),
        title: Text(s.isHost ? 'Close the table?' : 'Leave the table?'),
        content: Text(s.isHost
            ? 'Everyone will be disconnected and the game ends.'
            : 'Your seat and balance stay. You can rejoin while the host is '
                'still at the table.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.isHost ? 'Close' : 'Leave'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> leave() async {
    if (!await _confirmLeave()) return;
    _closedShown = true;
    await s.close();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    s.removeListener(_onSession);
    _errSub.cancel();
    s.close();
    s.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final state = s.state;
          if (state == null) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          final Widget view = switch (state.status) {
            GameStatus.lobby => LobbyView(session: s, onLeave: leave),
            GameStatus.playing => TableView(session: s, onLeave: leave),
            GameStatus.ended => SummaryView(session: s, onLeave: leave),
          };
          return AnimatedSwitcher(
            duration: Motion.slow,
            switchInCurve: Motion.effects,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(
                scale: Tween(begin: 0.94, end: 1.0).animate(a),
                child: child,
              ),
            ),
            child: KeyedSubtree(key: ValueKey(state.status), child: view),
          );
        },
      ),
    );
  }
}

/// Small pill showing link health for guests.
class LinkPill extends StatelessWidget {
  const LinkPill({super.key, required this.session});
  final GameSession session;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (label, color, icon) = switch (session.status) {
      LinkStatus.connected => (
          session.isHost ? 'Hosting' : 'Live',
          cs.primary,
          Icons.wifi_rounded
        ),
      LinkStatus.connecting => ('Connecting', cs.tertiary, Icons.sync_rounded),
      LinkStatus.reconnecting => (
          'Reconnecting',
          cs.error,
          Icons.wifi_off_rounded
        ),
      LinkStatus.closed => ('Offline', cs.outline, Icons.cloud_off_rounded),
    };
    return AnimatedContainer(
      duration: Motion.fast,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.w800, fontSize: 12)),
        ],
      ),
    );
  }
}

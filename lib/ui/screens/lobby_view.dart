import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/currency.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../net/session.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/money_visuals.dart';
import 'game_screen.dart';

class LobbyView extends StatelessWidget {
  const LobbyView({super.key, required this.session, required this.onLeave});

  final GameSession session;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final state = session.state!;
    final cfg = state.config;
    final cur = cfg.currency;
    final host = session is HostSession ? session as HostSession : null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: onLeave,
        ),
        title: const Text('Lobby'),
        actions: [
          LinkPill(session: session),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        children: [
          // Table summary card.
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(36),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(cfg.roomName,
                          style: t.textTheme.headlineMedium
                              ?.copyWith(color: cs.onPrimaryContainer)),
                    ),
                    const ChipInLogo(size: 52),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Tag(icon: Icons.style_rounded, text: cfg.gameType.label),
                    _Tag(
                        icon: Icons.payments_rounded,
                        text: '${cur.flag} ${cur.code}'),
                    _Tag(
                      icon: cfg.moneyStyle == MoneyStyle.chips
                          ? Icons.toll_rounded
                          : Icons.money_rounded,
                      text: cfg.moneyStyle == MoneyStyle.chips
                          ? 'Chips'
                          : 'Cash',
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Everyone starts with',
                    style: t.textTheme.labelLarge?.copyWith(
                        color: cs.onPrimaryContainer.withValues(alpha: 0.8))),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatMoney(cfg.startingBalance, cur),
                          style: t.textTheme.displayMedium
                              ?.copyWith(color: cs.onPrimaryContainer),
                        ),
                      ),
                    ),
                    MoneyPile(
                        amount: cfg.startingBalance,
                        config: cfg,
                        size: 30,
                        maxColumns: 3),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Invite / waiting card.
          if (host != null)
            _InviteCard(host: host)
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    const SizedBox.square(
                        dimension: 28,
                        child: CircularProgressIndicator(strokeWidth: 3)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        'Waiting for ${state.player(state.hostId)?.name ?? 'the host'} '
                        'to start the game…',
                        style: t.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          SectionLabel('At the table · ${state.players.length}'),
          Wrap(
            spacing: 12,
            runSpacing: 16,
            children: [
              for (final p in state.players)
                _SeatTile(
                  key: ValueKey(p.id),
                  player: p,
                  isMe: p.id == session.myId,
                  onLongPress: session.isHost && !p.isHost
                      ? () => _confirmKick(context, p)
                      : null,
                ),
            ],
          ),
          if (session.isHost && state.players.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Long-press a player to remove them.',
                  style: t.textTheme.bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant)),
            ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: session.isHost
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                height: 64,
                child: FilledButton.icon(
                  onPressed: () {
                    HapticFeedback.heavyImpact();
                    session.act({'type': 'start'});
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 28),
                  label: Text(state.players.length == 1
                      ? 'Start solo'
                      : 'Start game · ${state.players.length} players'),
                ),
              ),
            )
          : null,
    );
  }

  Future<void> _confirmKick(BuildContext context, Player p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${p.name}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true) session.act({'type': 'kick', 'player': p.id});
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.onPrimaryContainer.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: cs.onPrimaryContainer),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(
                  color: cs.onPrimaryContainer, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.host});
  final HostSession host;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final addr = host.addresses.isEmpty
        ? null
        : host.port == kDefaultPort
            ? host.addresses.first
            : '${host.addresses.first}:${host.port}';
    return Card(
      color: cs.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.campaign_rounded, color: cs.onTertiaryContainer),
                const SizedBox(width: 10),
                Text('Invite players',
                    style: t.textTheme.titleMedium
                        ?.copyWith(color: cs.onTertiaryContainer)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Friends open ChipIn → Join a table. Your table shows up '
              'automatically on the same Wi-Fi or your hotspot.',
              style: t.textTheme.bodyMedium?.copyWith(
                  color: cs.onTertiaryContainer.withValues(alpha: 0.85)),
            ),
            const SizedBox(height: 14),
            if (addr != null)
              Material(
                color: cs.surface.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: addr));
                    HapticFeedback.selectionClick();
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Address copied')));
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Manual address',
                                  style: t.textTheme.labelSmall),
                              Text(addr,
                                  style: t.textTheme.headlineSmall?.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ])),
                            ],
                          ),
                        ),
                        const Icon(Icons.copy_rounded),
                      ],
                    ),
                  ),
                ),
              )
            else
              Text('No Wi-Fi found. Turn on Wi-Fi or your hotspot.',
                  style: t.textTheme.bodyMedium?.copyWith(color: cs.error)),
          ],
        ),
      ),
    );
  }
}

class _SeatTile extends StatelessWidget {
  const _SeatTile({
    super.key,
    required this.player,
    required this.isMe,
    this.onLongPress,
  });

  final Player player;
  final bool isMe;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.slow,
      curve: Motion.spatialFast,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: GestureDetector(
        onLongPress: onLongPress,
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              PlayerAvatar(
                name: player.name,
                colorIndex: player.colorIndex,
                size: 64,
                isHost: player.isHost,
                online: player.connected,
              ),
              const SizedBox(height: 6),
              Text(
                isMe ? '${player.name} (you)' : player.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: t.textTheme.labelMedium,
              ),
              if (player.isHost)
                Text('Host',
                    style: t.textTheme.labelSmall
                        ?.copyWith(color: t.colorScheme.primary)),
            ],
          ),
        ),
      ),
    );
  }
}

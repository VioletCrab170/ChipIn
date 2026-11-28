import 'package:flutter/material.dart';

import '../../core/currency.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../net/session.dart';
import '../widgets/common.dart';
import '../widgets/shapes.dart';

/// Final standings: who is up, who is down.
class SummaryView extends StatelessWidget {
  const SummaryView({super.key, required this.session, required this.onLeave});

  final GameSession session;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final st = session.state!;
    final cur = st.config.currency;
    final ranked = [...st.players]..sort((a, b) => b.net.compareTo(a.net));
    final top = ranked.isEmpty ? null : ranked.first;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Final standings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
        children: [
          if (top != null)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Motion.slow,
              curve: Motion.spatialFast,
              builder: (_, v, child) =>
                  Transform.scale(scale: 0.6 + 0.4 * v, child: child),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Brand.gold,
                  borderRadius: BorderRadius.circular(40),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      alignment: Alignment.center,
                      decoration: const ShapeDecoration(
                        color: Brand.ink,
                        shape: CookieBorder(lobes: 10, depth: 0.08),
                      ),
                      child: const Icon(Icons.emoji_events_rounded,
                          color: Brand.gold, size: 44),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Top of the table',
                              style: t.textTheme.labelLarge
                                  ?.copyWith(color: Brand.ink)),
                          Text(top.name,
                              style: t.textTheme.headlineMedium
                                  ?.copyWith(color: Brand.ink)),
                          Text(formatMoney(top.net, cur, signed: true),
                              style: t.textTheme.titleLarge
                                  ?.copyWith(color: Brand.ink)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          for (var i = 0; i < ranked.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _Row(
                rank: i + 1,
                player: ranked[i],
                currency: cur,
                isMe: ranked[i].id == session.myId,
              ),
            ),
          if (st.config.gameType == GameType.blackjack)
            Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                leading: const Icon(Icons.account_balance_rounded),
                title: const Text('House'),
                trailing: Text(
                  formatMoney(st.houseBalance, cur, signed: true),
                  style: t.textTheme.titleMedium?.copyWith(
                      color: st.houseBalance >= 0 ? cs.primary : cs.error),
                ),
              ),
            ),
          if (st.pot > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  '${formatMoney(st.pot, cur)} was left unclaimed in the pot.',
                  style: t.textTheme.bodyMedium
                      ?.copyWith(color: cs.onSurfaceVariant)),
            ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          width: double.infinity,
          height: 64,
          child: FilledButton.icon(
            onPressed: onLeave,
            icon: const Icon(Icons.home_rounded),
            label: const Text('Back home'),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.rank,
    required this.player,
    required this.currency,
    required this.isMe,
  });

  final int rank;
  final Player player;
  final CurrencyInfo currency;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final net = player.net;
    final up = net >= 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isMe ? cs.secondaryContainer : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text('$rank',
                style: t.textTheme.titleLarge
                    ?.copyWith(color: cs.onSurfaceVariant)),
          ),
          PlayerAvatar(
            name: player.name,
            colorIndex: player.colorIndex,
            isHost: player.isHost,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isMe ? '${player.name} (you)' : player.name,
                    style: t.textTheme.titleMedium),
                Text(
                    'Ended with ${formatMoney(player.balance, currency)}',
                    style: t.textTheme.bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: (up ? cs.primary : cs.error).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              formatMoney(net, currency, signed: true),
              style: t.textTheme.titleMedium
                  ?.copyWith(color: up ? cs.primary : cs.error),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/currency.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../net/session.dart';
import '../widgets/common.dart';

IconData logIcon(LogKind k) => switch (k) {
      LogKind.bet => Icons.arrow_upward_rounded,
      LogKind.win => Icons.emoji_events_rounded,
      LogKind.pay => Icons.swap_horiz_rounded,
      LogKind.adjust => Icons.account_balance_wallet_rounded,
      LogKind.system => Icons.info_outline_rounded,
    };

Color logColor(LogKind k, ColorScheme cs) => switch (k) {
      LogKind.bet => cs.primary,
      LogKind.win => const Color(0xFFE0A100),
      LogKind.pay => cs.tertiary,
      LogKind.adjust => cs.secondary,
      LogKind.system => cs.outline,
    };

Future<T?> _sheet<T>(BuildContext context, GameSession s,
    Widget Function(BuildContext, GameState) builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => ListenableBuilder(
      listenable: s,
      builder: (ctx, _) {
        final st = s.state;
        if (st == null) return const SizedBox.shrink();
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: builder(ctx, st),
        );
      },
    ),
  );
}

Widget _title(BuildContext context, String title, [String? subtitle]) {
  final t = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: t.textTheme.headlineSmall),
        if (subtitle != null)
          Text(subtitle,
              style: t.textTheme.bodyMedium
                  ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Activity log
// ---------------------------------------------------------------------------

void showLogSheet(BuildContext context, GameSession s) {
  _sheet<void>(context, s, (ctx, st) {
    final t = Theme.of(ctx);
    final cs = t.colorScheme;
    final entries = st.log.reversed.toList();
    return SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(ctx, 'Activity', 'Round ${st.round}'),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: entries.length,
              itemBuilder: (_, i) {
                final e = entries[i];
                final time = TimeOfDay.fromDateTime(e.at).format(ctx);
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: logColor(e.kind, cs).withValues(alpha: 0.15),
                    child: Icon(logIcon(e.kind),
                        color: logColor(e.kind, cs), size: 20),
                  ),
                  title: Text(e.text, style: t.textTheme.bodyLarge),
                  trailing: Text(time, style: t.textTheme.labelSmall),
                );
              },
            ),
          ),
        ],
      ),
    );
  });
}

// ---------------------------------------------------------------------------
// Award pot (poker / freeform)
// ---------------------------------------------------------------------------

void showAwardSheet(BuildContext context, GameSession s) {
  final selected = <String>{};
  _sheet<void>(context, s, (ctx, st) {
    final t = Theme.of(ctx);
    final cs = t.colorScheme;
    final cur = st.config.currency;
    return StatefulBuilder(builder: (ctx, setLocal) {
      selected.removeWhere((id) => st.player(id) == null);
      final n = selected.length;
      final share = n == 0 ? 0 : st.pot ~/ n;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(ctx, 'Who won ${formatMoney(st.pot, cur)}?',
              'Pick one winner, or several to split.'),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final p in st.players)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _SelectTile(
                      player: p,
                      selected: selected.contains(p.id),
                      subtitle: p.folded
                          ? 'Folded'
                          : p.inPot > 0
                              ? '${formatMoney(p.inPot, cur)} in the pot'
                              : 'No bet this round',
                      trailing: selected.contains(p.id) && n > 0
                          ? '+${formatMoney(share, cur)}'
                          : null,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setLocal(() => selected.contains(p.id)
                            ? selected.remove(p.id)
                            : selected.add(p.id));
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              height: 60,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: Brand.gold, foregroundColor: Brand.ink),
                onPressed: n == 0
                    ? null
                    : () {
                        HapticFeedback.heavyImpact();
                        s.act({'type': 'award', 'winners': selected.toList()});
                        Navigator.pop(ctx);
                      },
                icon: const Icon(Icons.emoji_events_rounded),
                label: Text(n <= 1
                    ? 'Award pot'
                    : 'Split between $n · ${formatMoney(share, cur)} each'),
              ),
            ),
          ),
          if (n == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Text('Starts the next round after awarding.',
                  style: t.textTheme.bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant)),
            ),
        ],
      );
    });
  });
}

class _SelectTile extends StatelessWidget {
  const _SelectTile({
    required this.player,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });

  final Player player;
  final bool selected;
  final VoidCallback onTap;
  final String? subtitle;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return AnimatedContainer(
      duration: Motion.fast,
      curve: Motion.spatial,
      decoration: BoxDecoration(
        color: selected ? cs.primaryContainer : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(selected ? 28 : 18),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(selected ? 28 : 18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              PlayerAvatar(
                name: player.name,
                colorIndex: player.colorIndex,
                isHost: player.isHost,
                dimmed: player.folded,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(player.name, style: t.textTheme.titleMedium),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: t.textTheme.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              if (trailing != null)
                Text(trailing!,
                    style: t.textTheme.titleMedium
                        ?.copyWith(color: cs.primary)),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: Motion.fast,
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  key: ValueKey(selected),
                  color: selected ? cs.primary : cs.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Settle hands (blackjack)
// ---------------------------------------------------------------------------

void showSettleSheet(BuildContext context, GameSession s) {
  _sheet<void>(context, s, (ctx, st) {
    final t = Theme.of(ctx);
    final cs = t.colorScheme;
    final cur = st.config.currency;
    final betting = st.players.where((p) => p.inPot > 0).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(
          ctx,
          'Settle hands',
          'House ${formatMoney(st.houseBalance, cur, signed: true)} so far',
        ),
        if (betting.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Text('All hands settled. Start a new round from the menu.',
                style: t.textTheme.bodyLarge),
          )
        else
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                for (final p in betting)
                  Container(
                    key: ValueKey(p.id),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            PlayerAvatar(
                                name: p.name, colorIndex: p.colorIndex),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(p.name,
                                  style: t.textTheme.titleMedium),
                            ),
                            Text('Bet ${formatMoney(p.inPot, cur)}',
                                style: t.textTheme.titleMedium),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _OutcomeBtn('Lose', cs.errorContainer,
                                cs.onErrorContainer, () {
                              s.act({
                                'type': 'settle',
                                'player': p.id,
                                'outcome': Outcome.lose.name
                              });
                            }),
                            _OutcomeBtn('Push', cs.surfaceContainerHighest,
                                cs.onSurface, () {
                              s.act({
                                'type': 'settle',
                                'player': p.id,
                                'outcome': Outcome.push.name
                              });
                            }),
                            _OutcomeBtn('Win 1:1', cs.primaryContainer,
                                cs.onPrimaryContainer, () {
                              s.act({
                                'type': 'settle',
                                'player': p.id,
                                'outcome': Outcome.win.name
                              });
                            }),
                            _OutcomeBtn('BJ 3:2', Brand.gold, Brand.ink, () {
                              s.act({
                                'type': 'settle',
                                'player': p.id,
                                'outcome': Outcome.blackjack.name
                              });
                            }),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  });
}

class _OutcomeBtn extends StatelessWidget {
  const _OutcomeBtn(this.label, this.bg, this.fg, this.onTap);
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () {
            HapticFeedback.mediumImpact();
            onTap();
          },
          child: FittedBox(child: Text(label)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pay a player
// ---------------------------------------------------------------------------

void showPaySheet(BuildContext context, GameSession s) {
  String? from = s.myId;
  String? to;
  final amountCtl = TextEditingController();
  _sheet<void>(context, s, (ctx, st) {
    final t = Theme.of(ctx);
    final cur = st.config.currency;
    final hostMode = s.isHost;
    final bj = st.config.gameType == GameType.blackjack;
    return StatefulBuilder(builder: (ctx, setLocal) {
      final amount = int.tryParse(amountCtl.text) ?? 0;
      final payers = <(String, String)>[
        for (final p in st.players) (p.id, p.id == s.myId ? 'Me' : p.name),
        if (hostMode && bj) (kHouseId, 'House'),
      ];
      final receivers = <(String, String)>[
        for (final p in st.players)
          if (p.id != from) (p.id, p.id == s.myId ? 'Me' : p.name),
        if (hostMode && bj && from != kHouseId) (kHouseId, 'House'),
      ];
      if (to != null && !receivers.any((r) => r.$1 == to)) to = null;
      final fromBal =
          from == kHouseId ? null : st.player(from ?? '')?.balance ?? 0;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title(ctx, 'Pay', 'Side bets, debts, dealer payouts.'),
            if (hostMode) ...[
              const SectionLabel('From'),
              _PeopleChips(
                items: payers,
                selected: from,
                onSelect: (v) => setLocal(() => from = v),
              ),
            ],
            const SectionLabel('To'),
            _PeopleChips(
              items: receivers,
              selected: to,
              onSelect: (v) => setLocal(() => to = v),
            ),
            const SectionLabel('Amount'),
            _AmountField(
              controller: amountCtl,
              currency: cur,
              quick: st.config.denominations,
              max: fromBal,
              onChanged: () => setLocal(() {}),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: FilledButton.icon(
                onPressed: to == null || amount <= 0 || from == null
                    ? null
                    : () {
                        HapticFeedback.heavyImpact();
                        s.act({
                          'type': 'pay',
                          'from': from,
                          'to': to,
                          'amount': amount,
                        });
                        Navigator.pop(ctx);
                      },
                icon: const Icon(Icons.send_rounded),
                label: Text(amount > 0
                    ? 'Send ${formatMoney(amount, cur)}'
                    : 'Send'),
              ),
            ),
            if (fromBal != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 8),
                child: Text('Available ${formatMoney(fromBal, cur)}',
                    style: t.textTheme.bodySmall),
              ),
          ],
        ),
      );
    });
  });
}

class _PeopleChips extends StatelessWidget {
  const _PeopleChips({
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  final List<(String, String)> items;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (id, name) in items)
          ChoiceChip(
            label: Text(name),
            avatar: id == kHouseId
                ? const Icon(Icons.account_balance_rounded, size: 18)
                : null,
            selected: selected == id,
            onSelected: (_) {
              HapticFeedback.selectionClick();
              onSelect(id);
            },
          ),
      ],
    );
  }
}

class _AmountField extends StatelessWidget {
  const _AmountField({
    required this.controller,
    required this.currency,
    required this.quick,
    required this.onChanged,
    this.max,
  });

  final TextEditingController controller;
  final CurrencyInfo currency;
  final List<int> quick;
  final VoidCallback onChanged;
  final int? max;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(9),
          ],
          style: t.textTheme.headlineMedium,
          decoration: InputDecoration(
            prefixText: '${currency.symbol} ',
            hintText: '0',
          ),
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in quick)
              ActionChip(
                label: Text('+${compactValue(q)}'),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  final now = int.tryParse(controller.text) ?? 0;
                  var next = now + q;
                  if (max != null && next > max!) next = max!;
                  controller.text = '$next';
                  onChanged();
                },
              ),
            if (max != null && max! > 0)
              ActionChip(
                label: const Text('Max'),
                onPressed: () {
                  controller.text = '$max';
                  onChanged();
                },
              ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Take back from pot
// ---------------------------------------------------------------------------

void showRetractSheet(BuildContext context, GameSession s) {
  final ctl = TextEditingController();
  _sheet<void>(context, s, (ctx, st) {
    final me = st.player(s.myId);
    if (me == null) return const SizedBox.shrink();
    final cur = st.config.currency;
    return StatefulBuilder(builder: (ctx, setLocal) {
      final amount = int.tryParse(ctl.text) ?? 0;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title(ctx, 'Take back',
                'Misclicked? Pull money back from the pot. Everyone sees it.'),
            _AmountField(
              controller: ctl,
              currency: cur,
              quick: st.config.denominations,
              max: me.inPot,
              onChanged: () => setLocal(() {}),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: FilledButton.tonalIcon(
                onPressed: amount <= 0 || amount > me.inPot
                    ? null
                    : () {
                        s.act({'type': 'retract', 'amount': amount});
                        Navigator.pop(ctx);
                      },
                icon: const Icon(Icons.undo_rounded),
                label: Text('Take back ${formatMoney(amount, cur)}'),
              ),
            ),
          ],
        ),
      );
    });
  });
}

// ---------------------------------------------------------------------------
// Host: buy-ins, cash-outs, per-player actions
// ---------------------------------------------------------------------------

void showAdjustSheet(BuildContext context, GameSession s) {
  _sheet<void>(context, s, (ctx, st) {
    final t = Theme.of(ctx);
    final cur = st.config.currency;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(ctx, 'Buy-ins & cash-outs',
            'Top up a busted player or take money off the table.'),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              for (final p in st.players)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: PlayerAvatar(
                      name: p.name,
                      colorIndex: p.colorIndex,
                      isHost: p.isHost),
                  title: Text(p.name, style: t.textTheme.titleMedium),
                  subtitle: Text(
                      '${formatMoney(p.balance, cur)} · bought ${formatMoney(p.bought, cur)}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        icon: const Icon(Icons.remove_rounded),
                        onPressed: p.balance == 0
                            ? null
                            : () => _adjust(ctx, s, p, cur, negative: true),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        icon: const Icon(Icons.add_rounded),
                        onPressed: () => _adjust(ctx, s, p, cur),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  });
}

Future<void> _adjust(BuildContext context, GameSession s, Player p,
    CurrencyInfo cur, {bool negative = false}) async {
  final start = s.state!.config.startingBalance;
  final v = await askAmount(
    context,
    title: negative ? 'Cash out ${p.name}' : 'Buy-in for ${p.name}',
    currency: cur,
    initial: negative ? p.balance : start,
    max: negative ? p.balance : null,
  );
  if (v == null || v <= 0) return;
  s.act({'type': 'adjust', 'player': p.id, 'delta': negative ? -v : v});
}

void showPlayerActions(BuildContext context, GameSession s, Player player) {
  _sheet<void>(context, s, (ctx, st) {
    final t = Theme.of(ctx);
    final p = st.player(player.id);
    if (p == null) return const SizedBox(height: 120);
    final cur = st.config.currency;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlayerAvatar(
            name: p.name,
            colorIndex: p.colorIndex,
            size: 72,
            isHost: p.isHost,
            online: p.connected,
          ),
          const SizedBox(height: 8),
          Text(p.name, style: t.textTheme.headlineSmall),
          Text(formatMoney(p.balance, cur), style: t.textTheme.titleLarge),
          Text(
              'Net ${formatMoney(p.net, cur, signed: true)}'
              '${p.connected ? '' : ' · offline'}',
              style: t.textTheme.bodyMedium),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.add_card_rounded),
            title: const Text('Buy-in / top up'),
            onTap: () => _adjust(ctx, s, p, cur),
          ),
          ListTile(
            leading: const Icon(Icons.outbox_rounded),
            title: const Text('Cash out'),
            enabled: p.balance > 0,
            onTap: () => _adjust(ctx, s, p, cur, negative: true),
          ),
          ListTile(
            leading: Icon(Icons.person_remove_rounded,
                color: t.colorScheme.error),
            title: Text('Remove from table',
                style: TextStyle(color: t.colorScheme.error)),
            onTap: () {
              s.act({'type': 'kick', 'player': p.id});
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  });
}

Future<int?> askAmount(
  BuildContext context, {
  required String title,
  required CurrencyInfo currency,
  int? initial,
  int? max,
}) {
  final ctl = TextEditingController(text: initial?.toString() ?? '');
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(9),
        ],
        style: Theme.of(ctx).textTheme.headlineMedium,
        decoration: InputDecoration(
          prefixText: '${currency.symbol} ',
          helperText:
              max == null ? null : 'Up to ${formatMoney(max, currency)}',
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            var v = int.tryParse(ctl.text) ?? 0;
            if (max != null && v > max) v = max;
            Navigator.pop(ctx, v);
          },
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
}

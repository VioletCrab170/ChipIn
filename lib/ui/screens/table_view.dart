import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/currency.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../net/session.dart';
import '../widgets/common.dart';
import '../widgets/money_visuals.dart';
import '../widgets/shapes.dart';
import 'game_screen.dart';
import 'table_sheets.dart';

class TableView extends StatefulWidget {
  const TableView({super.key, required this.session, required this.onLeave});

  final GameSession session;
  final VoidCallback onLeave;

  @override
  State<TableView> createState() => _TableViewState();
}

class _TableViewState extends State<TableView> {
  final GlobalKey _potKey = GlobalKey();
  final GlobalKey _betKey = GlobalKey();
  int _bet = 0;
  int _lastLogId = 0;
  int _lastBalance = 0;

  GameSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    final st = s.state!;
    _lastLogId = st.log.isEmpty ? 0 : st.log.last.id;
    _lastBalance = s.me?.balance ?? 0;
    s.addListener(_onChange);
  }

  @override
  void dispose() {
    s.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final st = s.state;
    final me = s.me;
    if (st == null || me == null) return;
    final fresh = st.log.where((e) => e.id > _lastLogId).toList();
    if (fresh.isNotEmpty) _lastLogId = fresh.last.id;
    final gained = me.balance - _lastBalance;
    _lastBalance = me.balance;
    final won = fresh.any((e) => e.kind == LogKind.win);
    if (won && gained > 0 && mounted) {
      HapticFeedback.heavyImpact();
      _celebrate(gained);
    }
    if (_bet > me.balance && mounted) setState(() => _bet = me.balance);
  }

  // ---- Animations -------------------------------------------------------

  void _fly(BuildContext from, GlobalKey to, int value, {int delayMs = 0}) {
    final fromBox = from.findRenderObject() as RenderBox?;
    final toBox = to.currentContext?.findRenderObject() as RenderBox?;
    if (fromBox == null || toBox == null || !fromBox.attached) return;
    final start = fromBox.localToGlobal(fromBox.size.center(Offset.zero));
    final end = toBox.localToGlobal(toBox.size.center(Offset.zero));
    final overlay = Overlay.of(context);
    final cfg = s.state!.config;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _FlyingToken(
        start: start,
        end: end,
        delay: Duration(milliseconds: delayMs),
        child: MoneyToken(value: value, config: cfg, size: 44),
        onDone: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }

  void _celebrate(int amount) {
    final overlay = Overlay.of(context);
    final cur = s.state!.config.currency;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _WinBurst(
        text: formatMoney(amount, cur, signed: true),
        onDone: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }

  // ---- Actions ----------------------------------------------------------

  void _addToBet(BuildContext tokenCtx, int value) {
    final me = s.me!;
    if (_bet + value > me.balance) {
      HapticFeedback.vibrate();
      return;
    }
    HapticFeedback.selectionClick();
    _fly(tokenCtx, _betKey, value);
    setState(() => _bet += value);
  }

  void _placeBet(BuildContext btnCtx) {
    if (_bet <= 0) return;
    final cfg = s.state!.config;
    final parts = breakdown(_bet, cfg.denominations);
    var i = 0;
    final betCtx = _betKey.currentContext;
    for (final e in parts.entries) {
      for (var k = 0; k < math.min(e.value, 3) && i < 6; k++, i++) {
        if (betCtx != null) _fly(betCtx, _potKey, e.key, delayMs: i * 60);
      }
    }
    HapticFeedback.heavyImpact();
    s.act({'type': 'bet', 'amount': _bet});
    setState(() => _bet = 0);
  }

  // ---- Build ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final st = s.state!;
    final me = s.me;
    if (me == null) {
      return const Scaffold(body: Center(child: Text('You left the table')));
    }
    final cfg = st.config;
    final others = st.players.where((p) => p.id != me.id).toList();
    final canAward = cfg.gameType != GameType.blackjack &&
        (s.isHost || cfg.playersCanAward);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: widget.onLeave,
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cfg.roomName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.titleMedium),
            Text('${cfg.gameType.label} · Round ${st.round}',
                style: t.textTheme.labelMedium
                    ?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ),
        actions: [
          LinkPill(session: s),
          IconButton(
            tooltip: 'Activity',
            icon: const Icon(Icons.receipt_long_rounded),
            onPressed: () => showLogSheet(context, s),
          ),
          if (s.isHost)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              onSelected: (v) => _hostMenu(context, v),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'round',
                  child: ListTile(
                    leading: Icon(Icons.replay_rounded),
                    title: Text('New round'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'adjust',
                  child: ListTile(
                    leading: Icon(Icons.account_balance_wallet_rounded),
                    title: Text('Buy-ins & cash-outs'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'end',
                  child: ListTile(
                    leading: Icon(Icons.flag_rounded),
                    title: Text('End game'),
                  ),
                ),
              ],
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 124,
            child: others.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Card(
                      child: Center(
                        child: Text('Waiting for friends to join…',
                            style: t.textTheme.titleMedium?.copyWith(
                                color: cs.onSurfaceVariant)),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: others.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => _OpponentCard(
                      player: others[i],
                      config: cfg,
                      onTap: s.isHost
                          ? () => showPlayerActions(context, s, others[i])
                          : null,
                    ),
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: _Felt(
                potKey: _potKey,
                state: st,
                actions: [
                  if (canAward && st.pot > 0)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Brand.gold,
                        foregroundColor: Brand.ink,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => showAwardSheet(context, s),
                      icon: const Icon(Icons.emoji_events_rounded),
                      label: const Text('Award pot'),
                    ),
                  if (cfg.gameType == GameType.blackjack &&
                      s.isHost &&
                      st.pot > 0)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Brand.gold,
                        foregroundColor: Brand.ink,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => showSettleSheet(context, s),
                      icon: const Icon(Icons.gavel_rounded),
                      label: const Text('Settle hands'),
                    ),
                ],
              ),
            ),
          ),
          _Ticker(entry: st.log.isEmpty ? null : st.log.last),
          _MyPanel(
            me: me,
            config: cfg,
            bet: _bet,
            betKey: _betKey,
            isHost: s.isHost,
            onToken: _addToBet,
            onClear: () => setState(() => _bet = 0),
            onAllIn: () {
              HapticFeedback.mediumImpact();
              setState(() => _bet = me.balance);
            },
            onBet: _placeBet,
            onFold: cfg.gameType == GameType.poker
                ? () {
                    HapticFeedback.lightImpact();
                    s.act({'type': 'fold'});
                  }
                : null,
            onPay: () => showPaySheet(context, s),
            onTakeBack: me.inPot > 0
                ? () => showRetractSheet(context, s)
                : null,
          ),
        ],
      ),
    );
  }

  Future<void> _hostMenu(BuildContext context, String v) async {
    switch (v) {
      case 'round':
        HapticFeedback.mediumImpact();
        s.act({'type': 'newRound'});
      case 'adjust':
        showAdjustSheet(context, s);
      case 'end':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.flag_rounded),
            title: const Text('End the game?'),
            content: const Text(
                'Everyone sees the final standings. Money left in the pot '
                'stays unclaimed.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Keep playing')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('End game')),
            ],
          ),
        );
        if (ok == true) s.act({'type': 'end'});
    }
  }
}

// ---------------------------------------------------------------------------
// Felt (pot)
// ---------------------------------------------------------------------------

class _Felt extends StatelessWidget {
  const _Felt({
    required this.potKey,
    required this.state,
    required this.actions,
  });

  final GlobalKey potKey;
  final GameState state;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cfg = state.config;
    final contributors = state.players.where((p) => p.inPot > 0).toList();
    final isBj = cfg.gameType == GameType.blackjack;

    return Container(
      // Wooden rail.
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(56),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8A5A36), Color(0xFF4E2F1B)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(50),
          gradient: const RadialGradient(
            radius: 1.0,
            colors: [Color(0xFF17A564), Color(0xFF0C6B40), Color(0xFF084D2E)],
            stops: [0, 0.7, 1],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxHeight < 230;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(isBj ? 'ON THE TABLE' : 'POT',
                      style: t.textTheme.labelMedium?.copyWith(
                          color: Colors.white70,
                          letterSpacing: 3,
                          fontWeight: FontWeight.w800)),
                  FittedBox(
                    child: AnimatedMoney(
                      value: state.pot,
                      currency: cfg.currency,
                      style: (compact
                              ? t.textTheme.displaySmall
                              : t.textTheme.displayMedium)
                          ?.copyWith(color: Colors.white),
                    ),
                  ),
                  SizedBox(height: compact ? 4 : 10),
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: Motion.medium,
                      switchInCurve: Motion.spatialFast,
                      transitionBuilder: (c, a) =>
                          ScaleTransition(scale: a, child: c),
                      child: KeyedSubtree(
                        key: ValueKey(state.pot),
                        child: FittedBox(
                          child: SizedBox(
                            key: potKey,
                            child: state.pot > 0
                                ? MoneyPile(
                                    amount: state.pot, config: cfg, size: 44)
                                : Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Icon(Icons.blur_circular_rounded,
                                        size: 56,
                                        color: Colors.white
                                            .withValues(alpha: 0.18)),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (contributors.isNotEmpty && !compact) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 30,
                      child: ListView(
                        shrinkWrap: true,
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final p in contributors)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _Contribution(player: p, config: cfg),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (actions.isNotEmpty) ...[
                    SizedBox(height: compact ? 6 : 12),
                    Wrap(spacing: 8, runSpacing: 8, children: actions),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Contribution extends StatelessWidget {
  const _Contribution({required this.player, required this.config});
  final Player player;
  final GameConfig config;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(3, 3, 10, 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlayerAvatar(
              name: player.name, colorIndex: player.colorIndex, size: 24),
          const SizedBox(width: 6),
          Text(formatMoney(player.inPot, config.currency),
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 12)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Opponents
// ---------------------------------------------------------------------------

class _OpponentCard extends StatelessWidget {
  const _OpponentCard({
    required this.player,
    required this.config,
    this.onTap,
  });

  final Player player;
  final GameConfig config;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final p = player;
    final color = Brand.player(p.colorIndex);
    return AnimatedOpacity(
      duration: Motion.fast,
      opacity: p.folded ? 0.5 : 1,
      child: Material(
        color: cs.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(
              color: p.inPot > 0 ? color : Colors.transparent, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Container(
            width: 132,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PlayerAvatar(
                      name: p.name,
                      colorIndex: p.colorIndex,
                      size: 34,
                      isHost: p.isHost,
                      online: p.connected,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.labelLarge),
                    ),
                  ],
                ),
                const Spacer(),
                AnimatedMoney(
                  value: p.balance,
                  currency: config.currency,
                  style: t.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                AnimatedSwitcher(
                  duration: Motion.fast,
                  child: p.folded
                      ? _Badge(
                          key: const ValueKey('fold'),
                          text: 'Folded',
                          color: cs.outline)
                      : p.inPot > 0
                          ? _Badge(
                              key: ValueKey('in${p.inPot}'),
                              text:
                                  '${formatMoney(p.inPot, config.currency)} in',
                              color: color)
                          : p.balance == 0
                              ? _Badge(
                                  key: const ValueKey('broke'),
                                  text: 'Busted',
                                  color: cs.error)
                              : const SizedBox(height: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({super.key, required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text,
          maxLines: 1,
          style: TextStyle(
              color: color, fontWeight: FontWeight.w800, fontSize: 11)),
    );
  }
}

// ---------------------------------------------------------------------------
// Ticker
// ---------------------------------------------------------------------------

class _Ticker extends StatelessWidget {
  const _Ticker({required this.entry});
  final LogEntry? entry;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final e = entry;
    return SizedBox(
      height: 32,
      child: AnimatedSwitcher(
        duration: Motion.medium,
        switchInCurve: Motion.spatial,
        transitionBuilder: (c, a) => SlideTransition(
          position:
              Tween(begin: const Offset(0, 0.8), end: Offset.zero).animate(a),
          child: FadeTransition(opacity: a, child: c),
        ),
        child: e == null
            ? const SizedBox.shrink()
            : Row(
                key: ValueKey(e.id),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(logIcon(e.kind), size: 16, color: logColor(e.kind, cs)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(e.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.textTheme.labelLarge
                            ?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                ],
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// My panel
// ---------------------------------------------------------------------------

class _MyPanel extends StatelessWidget {
  const _MyPanel({
    required this.me,
    required this.config,
    required this.bet,
    required this.betKey,
    required this.isHost,
    required this.onToken,
    required this.onClear,
    required this.onAllIn,
    required this.onBet,
    required this.onPay,
    this.onFold,
    this.onTakeBack,
  });

  final Player me;
  final GameConfig config;
  final int bet;
  final GlobalKey betKey;
  final bool isHost;
  final void Function(BuildContext tokenCtx, int value) onToken;
  final VoidCallback onClear;
  final VoidCallback onAllIn;
  final void Function(BuildContext) onBet;
  final VoidCallback onPay;
  final VoidCallback? onFold;
  final VoidCallback? onTakeBack;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final cur = config.currency;
    final denoms = config.denominations;
    final remaining = me.balance - bet;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Stack + in-pot.
              Row(
                children: [
                  PlayerAvatar(
                    name: me.name,
                    colorIndex: me.colorIndex,
                    size: 44,
                    isHost: isHost,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your stack',
                            style: t.textTheme.labelMedium
                                ?.copyWith(color: cs.onSurfaceVariant)),
                        AnimatedMoney(
                          value: me.balance,
                          currency: cur,
                          style: t.textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                  if (me.inPot > 0)
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: onTakeBack,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('In pot',
                                style: t.textTheme.labelMedium
                                    ?.copyWith(color: cs.onSurfaceVariant)),
                            Row(
                              children: [
                                Icon(Icons.undo_rounded,
                                    size: 16, color: cs.primary),
                                const SizedBox(width: 4),
                                Text(formatMoney(me.inPot, cur),
                                    style: t.textTheme.titleMedium
                                        ?.copyWith(color: cs.primary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Bet builder display.
              AnimatedContainer(
                duration: Motion.fast,
                curve: Motion.spatial,
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
                decoration: BoxDecoration(
                  color: bet > 0 ? cs.primaryContainer : cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(bet > 0 ? 28 : 20),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(bet > 0 ? 'Your bet' : 'Tap money to build a bet',
                              style: t.textTheme.labelMedium?.copyWith(
                                  color: bet > 0
                                      ? cs.onPrimaryContainer
                                      : cs.onSurfaceVariant)),
                          TweenAnimationBuilder<double>(
                            key: betKey,
                            tween: Tween(end: bet.toDouble()),
                            duration: Motion.fast,
                            curve: Motion.effects,
                            builder: (_, v, _) => Text(
                              formatMoney(v.round(), cur),
                              style: t.textTheme.headlineLarge?.copyWith(
                                color: bet > 0
                                    ? cs.onPrimaryContainer
                                    : cs.onSurfaceVariant
                                        .withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedScale(
                      scale: bet > 0 ? 1 : 0,
                      duration: Motion.fast,
                      curve: Motion.spatialFast,
                      child: IconButton.filledTonal(
                        onPressed: onClear,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Money tray.
              SizedBox(
                height: config.moneyStyle == MoneyStyle.chips ? 60 : 56,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: denoms.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final d = denoms[i];
                    final enabled = d <= remaining;
                    return Builder(
                      builder: (tokenCtx) => _TrayToken(
                        enabled: enabled,
                        onTap: () => onToken(tokenCtx, d),
                        child: MoneyToken(value: d, config: config, size: 56),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Actions.
              Row(
                children: [
                  if (onFold != null) ...[
                    _RoundAction(
                      icon: me.folded
                          ? Icons.front_hand_rounded
                          : Icons.do_not_touch_rounded,
                      label: me.folded ? 'Back in' : 'Fold',
                      onTap: onFold!,
                    ),
                    const SizedBox(width: 8),
                  ],
                  _RoundAction(
                    icon: Icons.send_rounded,
                    label: 'Pay',
                    onTap: onPay,
                  ),
                  const SizedBox(width: 8),
                  _RoundAction(
                    icon: Icons.bolt_rounded,
                    label: 'All in',
                    onTap: me.balance > 0 ? onAllIn : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Builder(
                      builder: (btnCtx) => SizedBox(
                        height: 60,
                        child: FilledButton(
                          onPressed: bet > 0 ? () => onBet(btnCtx) : null,
                          child: FittedBox(
                            child: Text(bet > 0
                                ? 'Bet ${formatMoney(bet, cur)}'
                                : 'Bet'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrayToken extends StatefulWidget {
  const _TrayToken({
    required this.enabled,
    required this.onTap,
    required this.child,
  });

  final bool enabled;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_TrayToken> createState() => _TrayTokenState();
}

class _TrayTokenState extends State<_TrayToken> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedOpacity(
        duration: Motion.fast,
        opacity: widget.enabled ? 1 : 0.3,
        child: AnimatedScale(
          scale: _down ? 0.86 : 1,
          duration: const Duration(milliseconds: 200),
          curve: Motion.spatialFast,
          child: widget.child,
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 44,
          child: IconButton.filledTonal(
            padding: EdgeInsets.zero,
            onPressed: onTap,
            icon: Icon(icon, size: 22),
          ),
        ),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: cs.onSurfaceVariant)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Overlays
// ---------------------------------------------------------------------------

class _FlyingToken extends StatefulWidget {
  const _FlyingToken({
    required this.start,
    required this.end,
    required this.child,
    required this.onDone,
    this.delay = Duration.zero,
  });

  final Offset start;
  final Offset end;
  final Widget child;
  final VoidCallback onDone;
  final Duration delay;

  @override
  State<_FlyingToken> createState() => _FlyingTokenState();
}

class _FlyingTokenState extends State<_FlyingToken>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.forward().whenComplete(widget.onDone);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final anim = AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final v = Motion.effects.transform(_c.value);
        // Quadratic arc that lifts toward the top of the screen.
        final mid = Offset(
          (widget.start.dx + widget.end.dx) / 2,
          math.min(widget.start.dy, widget.end.dy) - 60,
        );
        final p = Offset(
          (1 - v) * (1 - v) * widget.start.dx +
              2 * (1 - v) * v * mid.dx +
              v * v * widget.end.dx,
          (1 - v) * (1 - v) * widget.start.dy +
              2 * (1 - v) * v * mid.dy +
              v * v * widget.end.dy,
        );
        final scale = 1 - 0.3 * v;
        final fade = _c.value == 0
            ? 0.0
            : (1 - math.max(0.0, v - 0.85) * 6.6).clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(p.dx - 40, p.dy - 24),
          child: Opacity(
            opacity: fade,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: SizedBox(
        width: 80,
        height: 48,
        child: Center(
          child: OverflowBox(
            maxWidth: 120,
            maxHeight: 80,
            child: widget.child,
          ),
        ),
      ),
    );
    return Positioned.fill(
      child: IgnorePointer(
        child: Align(alignment: Alignment.topLeft, child: anim),
      ),
    );
  }
}

class _WinBurst extends StatefulWidget {
  const _WinBurst({required this.text, required this.onDone});
  final String text;
  final VoidCallback onDone;

  @override
  State<_WinBurst> createState() => _WinBurstState();
}

class _WinBurstState extends State<_WinBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final v = _c.value;
          final inT = Motion.spatialFast.transform((v / 0.3).clamp(0, 1));
          final out = v > 0.8 ? (v - 0.8) / 0.2 : 0.0;
          return Opacity(
            opacity: 1 - out,
            child: Center(
              child: Transform.scale(
                scale: 0.4 + 0.6 * inT,
                child: Transform.rotate(
                  angle: (1 - inT) * -0.5,
                  child: Container(
                    width: 240,
                    height: 240,
                    alignment: Alignment.center,
                    decoration: const ShapeDecoration(
                      color: Brand.gold,
                      shape: CookieBorder(lobes: 14, depth: 0.07),
                      shadows: [
                        BoxShadow(blurRadius: 40, color: Colors.black38),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.emoji_events_rounded,
                            size: 48, color: Brand.ink),
                        Text('You won',
                            style: t.textTheme.titleMedium
                                ?.copyWith(color: Brand.ink)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: FittedBox(
                            child: Text(widget.text,
                                style: t.textTheme.displaySmall
                                    ?.copyWith(color: Brand.ink)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

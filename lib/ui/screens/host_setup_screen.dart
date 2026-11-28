import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/currency.dart';
import '../../core/profile.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../net/session.dart';
import '../widgets/common.dart';
import '../widgets/money_visuals.dart';
import 'game_screen.dart';

class HostSetupScreen extends StatefulWidget {
  const HostSetupScreen({super.key, required this.profile});
  final Profile profile;

  @override
  State<HostSetupScreen> createState() => _HostSetupScreenState();
}

class _HostSetupScreenState extends State<HostSetupScreen> {
  late final TextEditingController _room =
      TextEditingController(text: "${widget.profile.name}'s table");
  final TextEditingController _amount = TextEditingController(text: '1000');

  GameType _type = GameType.poker;
  String _currency = 'BDT';
  MoneyStyle _style = MoneyStyle.chips;
  bool _playersCanAward = true;
  bool _busy = false;

  int get _start => int.tryParse(_amount.text.replaceAll(',', '')) ?? 0;

  @override
  void dispose() {
    _room.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final room = _room.text.trim();
    if (room.isEmpty) return showError(context, 'Give the table a name');
    if (_start <= 0) return showError(context, 'Starting money must be above 0');
    if (_start > 100000000) return showError(context, 'That is a lot. Max 100M');
    setState(() => _busy = true);
    HapticFeedback.heavyImpact();
    try {
      final session = await HostSession.start(
        widget.profile,
        GameConfig(
          roomName: room,
          gameType: _type,
          currencyCode: _currency,
          moneyStyle: _style,
          startingBalance: _start,
          playersCanAward: _playersCanAward,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => GameScreen(session: session)),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showError(context, 'Could not open the table: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final cur = Currencies.byCode(_currency);
    final presets = const [100, 500, 1000, 5000, 10000];
    final previewCfg = GameConfig(
      roomName: '',
      gameType: _type,
      currencyCode: _currency,
      moneyStyle: _style,
      startingBalance: _start,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Host a table')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          TextField(
            controller: _room,
            maxLength: 32,
            textCapitalization: TextCapitalization.words,
            style: t.textTheme.titleLarge,
            decoration: const InputDecoration(
              labelText: 'Table name',
              counterText: '',
              prefixIcon: Icon(Icons.table_restaurant_rounded),
            ),
          ),

          const SectionLabel('Game'),
          for (final g in GameType.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _GameOption(
                type: g,
                selected: _type == g,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _type = g);
                },
              ),
            ),

          const SectionLabel('Currency'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in Currencies.all)
                ChoiceChip(
                  label: Text('${c.flag}  ${c.code}  ${c.symbol}'),
                  selected: c.code == _currency,
                  showCheckmark: false,
                  labelStyle: t.textTheme.labelLarge,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _currency = c.code);
                  },
                ),
            ],
          ),

          const SectionLabel('Play with'),
          Row(
            children: [
              Expanded(
                child: _StyleOption(
                  label: 'Chips',
                  selected: _style == MoneyStyle.chips,
                  onTap: () => setState(() => _style = MoneyStyle.chips),
                  preview: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PokerChip(value: 5, size: 40),
                      SizedBox(width: 4),
                      PokerChip(value: 25, size: 48),
                      SizedBox(width: 4),
                      PokerChip(value: 100, size: 40),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StyleOption(
                  label: 'Cash',
                  selected: _style == MoneyStyle.cash,
                  onTap: () => setState(() => _style = MoneyStyle.cash),
                  preview: CashNote(
                      value: cur.notes[cur.notes.length ~/ 2],
                      currency: cur,
                      width: 104),
                ),
              ),
            ],
          ),

          const SectionLabel('Everyone starts with'),
          Card(
            color: cs.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(cur.symbol,
                          style: t.textTheme.displaySmall?.copyWith(
                              color: cs.onSecondaryContainer
                                  .withValues(alpha: 0.6))),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _amount,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(9),
                          ],
                          onChanged: (_) => setState(() {}),
                          style: t.textTheme.displaySmall
                              ?.copyWith(color: cs.onSecondaryContainer),
                          decoration: const InputDecoration(
                            filled: false,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final v in presets)
                        ActionChip(
                          label: Text(groupDigits(v,
                              indian: cur.indianGrouping)),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() => _amount.text = '$v');
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: Motion.medium,
                    switchInCurve: Motion.spatial,
                    transitionBuilder: (c, a) =>
                        ScaleTransition(scale: a, child: c),
                    child: SizedBox(
                      key: ValueKey('$_start$_style$_currency'),
                      height: 96,
                      child: Center(
                        child: FittedBox(
                          child: MoneyPile(
                              amount: _start, config: previewCfg, size: 40),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_type != GameType.blackjack) ...[
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                title: const Text('Players can award the pot'),
                subtitle: const Text('Honor system. Off = only you decide.'),
                value: _playersCanAward,
                onChanged: (v) => setState(() => _playersCanAward = v),
              ),
            ),
          ],
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          width: double.infinity,
          height: 64,
          child: FilledButton.icon(
            onPressed: _busy ? null : _open,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 3))
                : const Icon(Icons.rocket_launch_rounded),
            label: Text(_busy ? 'Opening…' : 'Open table'),
          ),
        ),
      ),
    );
  }
}

class _GameOption extends StatelessWidget {
  const _GameOption({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final GameType type;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (type) {
        GameType.poker => Icons.style_rounded,
        GameType.blackjack => Icons.filter_9_plus_rounded,
        GameType.freeform => Icons.all_inclusive_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final fg = selected ? cs.onPrimaryContainer : cs.onSurface;
    return AnimatedContainer(
      duration: Motion.fast,
      curve: Motion.spatial,
      decoration: BoxDecoration(
        color: selected ? cs.primaryContainer : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(selected ? 32 : 20),
        border: Border.all(
          color: selected ? cs.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(selected ? 32 : 20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              AnimatedContainer(
                duration: Motion.fast,
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: selected ? cs.primary : cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(selected ? 24 : 14),
                ),
                child: Icon(_icon,
                    color: selected ? cs.onPrimary : cs.onSurfaceVariant),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(type.label,
                        style: t.textTheme.titleMedium?.copyWith(color: fg)),
                    Text(type.blurb,
                        style: t.textTheme.bodySmall
                            ?.copyWith(color: fg.withValues(alpha: 0.8))),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, color: cs.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _StyleOption extends StatelessWidget {
  const _StyleOption({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.preview,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: Motion.fast,
        curve: Motion.spatial,
        height: 140,
        decoration: BoxDecoration(
          color: selected ? cs.tertiaryContainer : cs.surfaceContainer,
          borderRadius: BorderRadius.circular(selected ? 36 : 22),
          border: Border.all(
              color: selected ? cs.tertiary : Colors.transparent, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: selected ? 1.08 : 0.94,
              duration: Motion.medium,
              curve: Motion.spatialFast,
              child: preview,
            ),
            const SizedBox(height: 14),
            Text(label,
                style: t.textTheme.titleMedium?.copyWith(
                    color: selected ? cs.onTertiaryContainer : cs.onSurface)),
          ],
        ),
      ),
    );
  }
}

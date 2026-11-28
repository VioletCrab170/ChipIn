import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/currency.dart';
import '../../core/profile.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../net/discovery.dart';
import '../../net/session.dart';
import '../widgets/common.dart';
import 'game_screen.dart';

class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key, required this.profile});
  final Profile profile;

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen>
    with SingleTickerProviderStateMixin {
  final TableFinder _finder = TableFinder();
  final TextEditingController _addr = TextEditingController();
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();
  String? _joiningKey;

  @override
  void initState() {
    super.initState();
    _finder.start();
  }

  @override
  void dispose() {
    _finder.dispose();
    _addr.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _join(String host, int port, String key) async {
    if (_joiningKey != null) return;
    setState(() => _joiningKey = key);
    HapticFeedback.mediumImpact();
    try {
      final s = await ClientSession.join(widget.profile, host, port);
      await _finder.stop();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => GameScreen(session: s)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _joiningKey = null);
      final msg = e is String ? e : 'Could not reach $host. Same Wi-Fi?';
      showError(context, msg);
    }
  }

  void _joinManual() {
    final raw = _addr.text.trim();
    if (raw.isEmpty) return showError(context, 'Type the address the host sees');
    final parts = raw.split(':');
    final host = parts.first;
    final port = parts.length > 1 ? int.tryParse(parts[1]) : kDefaultPort;
    if (port == null) return showError(context, 'Port must be a number');
    _join(host, port, 'manual');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Join a table')),
      body: ListenableBuilder(
        listenable: _finder,
        builder: (context, _) {
          final tables = _finder.tables;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              // Radar.
              SizedBox(
                height: 180,
                child: Center(
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, _) => CustomPaint(
                      size: const Size(180, 180),
                      painter: _RadarPainter(_pulse.value, cs.primary),
                      child: SizedBox.square(
                        dimension: 180,
                        child: Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: cs.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.wifi_tethering_rounded,
                                color: cs.onPrimary, size: 32),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                tables.isEmpty ? 'Looking for tables…' : 'Tables nearby',
                textAlign: TextAlign.center,
                style: t.textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                _finder.error ??
                    'Make sure you are on the same Wi-Fi or hotspot as the host.',
                textAlign: TextAlign.center,
                style: t.textTheme.bodyMedium
                    ?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              for (final tb in tables)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _TableCard(
                    table: tb,
                    loading: _joiningKey == tb.key,
                    onTap: () => _join(tb.address, tb.port, tb.key),
                  ),
                ),
              const SectionLabel('Or enter the host address'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _addr,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.:]')),
                      ],
                      decoration: const InputDecoration(
                        hintText: '192.168.1.5',
                        prefixIcon: Icon(Icons.lan_rounded),
                      ),
                      onSubmitted: (_) => _joinManual(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: _joiningKey == null ? _joinManual : null,
                      child: _joiningKey == 'manual'
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 3))
                          : const Text('Join'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'The host sees this address in their lobby.',
                style:
                    t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TableCard extends StatelessWidget {
  const _TableCard({
    required this.table,
    required this.loading,
    required this.onTap,
  });

  final FoundTable table;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    GameType? type;
    try {
      type = table.gameType == null
          ? null
          : GameType.values.byName(table.gameType!);
    } catch (_) {}
    final cur = table.currency == null ? null : Currencies.byCode(table.currency!);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: Motion.medium,
      curve: Motion.spatialFast,
      builder: (_, s, child) => Transform.scale(scale: s, child: child),
      child: Material(
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: loading ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: cs.secondary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(Icons.table_restaurant_rounded,
                      color: cs.onSecondary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(table.room,
                          style: t.textTheme.titleMedium
                              ?.copyWith(color: cs.onSecondaryContainer)),
                      Text(
                        [
                          if (table.hostName.isNotEmpty) 'by ${table.hostName}',
                          ?type?.label,
                          if (cur != null) '${cur.flag} ${cur.code}',
                        ].join(' · '),
                        style: t.textTheme.bodySmall?.copyWith(
                            color: cs.onSecondaryContainer
                                .withValues(alpha: 0.8)),
                      ),
                    ],
                  ),
                ),
                loading
                    ? const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 3))
                    : Icon(Icons.arrow_forward_rounded,
                        color: cs.onSecondaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final maxR = size.shortestSide / 2;
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1;
      canvas.drawCircle(
        c,
        32 + (maxR - 32) * p,
        Paint()
          ..color = color.withValues(alpha: (1 - p) * 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => old.t != t;
}

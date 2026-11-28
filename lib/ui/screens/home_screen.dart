import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/profile.dart';
import '../../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/money_visuals.dart';
import '../widgets/shapes.dart';
import 'host_setup_screen.dart';
import 'join_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.profile});
  final Profile profile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _name =
      TextEditingController(text: widget.profile.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool _ensureName() {
    final n = _name.text.trim();
    if (n.isEmpty) {
      showError(context, 'Add your name first so the table knows you');
      return false;
    }
    widget.profile.name = n;
    return true;
  }

  void _go(Widget screen) {
    if (!_ensureName()) return;
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final p = widget.profile;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: ChipInWordmark(size: 36),
            ),
            const SizedBox(height: 20),
            const _Hero(),
            const SizedBox(height: 20),

            // Profile card.
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: ListenableBuilder(
                  listenable: p,
                  builder: (context, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PlayerAvatar(
                            name: _name.text.isEmpty ? '?' : _name.text,
                            colorIndex: p.colorIndex,
                            size: 56,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextField(
                              controller: _name,
                              maxLength: 18,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                hintText: 'Your name',
                                counterText: '',
                              ),
                              style: t.textTheme.titleLarge,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (v) => p.name = v,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: Brand.players.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, i) {
                            final sel = i == p.colorIndex;
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                p.colorIndex = i;
                              },
                              child: AnimatedContainer(
                                duration: Motion.fast,
                                curve: Motion.spatialFast,
                                width: 40,
                                height: 40,
                                decoration: ShapeDecoration(
                                  color: Brand.player(i),
                                  shape: sel
                                      ? const CookieBorder(lobes: 8, depth: 0.1)
                                      : const CircleBorder(),
                                ),
                                child: sel
                                    ? const Icon(Icons.check_rounded,
                                        color: Colors.white, size: 20)
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Primary actions — shape contrast: tall rounded vs. pill.
            MorphButton(
              color: cs.primary,
              radius: 36,
              pressedRadius: 18,
              padding: const EdgeInsets.fromLTRB(24, 24, 20, 24),
              onTap: () => _go(HostSetupScreen(profile: p)),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Host a table',
                            style: t.textTheme.headlineSmall?.copyWith(
                                color: cs.onPrimary,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('Set the stack, currency and game',
                            style: t.textTheme.bodyMedium?.copyWith(
                                color: cs.onPrimary.withValues(alpha: 0.85))),
                      ],
                    ),
                  ),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: ShapeDecoration(
                      color: cs.onPrimary,
                      shape: const CookieBorder(lobes: 8, depth: 0.09),
                    ),
                    child: Icon(Icons.add_rounded, color: cs.primary, size: 32),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            MorphButton(
              color: cs.tertiaryContainer,
              radius: 999,
              pressedRadius: 24,
              padding: const EdgeInsets.fromLTRB(24, 18, 18, 18),
              onTap: () => _go(JoinScreen(profile: p)),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Join a table',
                        style: t.textTheme.titleLarge?.copyWith(
                            color: cs.onTertiaryContainer,
                            fontWeight: FontWeight.w800)),
                  ),
                  Icon(Icons.wifi_tethering_rounded,
                      color: cs.onTertiaryContainer, size: 28),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 18, color: cs.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Everyone joins the same Wi-Fi, or the host\'s mobile '
                    'hotspot. No internet needed.',
                    style: t.textTheme.bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return Container(
      height: 230,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -40,
            top: -30,
            child: ChipInLogo(size: 220, spin: true),
          ),
          const Positioned(
            right: 140,
            bottom: 22,
            child: PokerChip(value: 25, size: 46),
          ),
          const Positioned(
            right: 104,
            bottom: 56,
            child: PokerChip(value: 100, size: 38),
          ),
          Positioned(
            left: 24,
            bottom: 24,
            right: 150,
            child: Text(
              'Leave the cash.\nBring the game.',
              style: t.textTheme.headlineMedium?.copyWith(
                color: cs.onPrimaryContainer,
                height: 1.05,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

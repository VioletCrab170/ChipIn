import 'package:flutter/material.dart';

import '../../core/currency.dart';
import '../../core/theme.dart';
import 'shapes.dart';

/// Initials avatar. Hosts get the scalloped cookie shape, guests a circle,
/// so the host is recognisable at a glance.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.name,
    required this.colorIndex,
    this.size = 44,
    this.isHost = false,
    this.online = true,
    this.dimmed = false,
  });

  final String name;
  final int colorIndex;
  final double size;
  final bool isHost;
  final bool online;
  final bool dimmed;

  static String initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.characters.take(2).toString().toUpperCase();
    }
    return (parts[0].characters.first + parts[1].characters.first)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final color = Brand.player(colorIndex);
    final cs = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedOpacity(
            duration: Motion.fast,
            opacity: dimmed ? 0.4 : 1,
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: color,
                shape: isHost
                    ? const CookieBorder(lobes: 9, depth: 0.1)
                    : const CircleBorder(),
              ),
              child: Text(
                initials(name),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: size * 0.36,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
          if (!online)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: size * 0.36,
                height: size * 0.36,
                decoration: BoxDecoration(
                  color: cs.error,
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.surface, width: 2),
                ),
                child: Icon(Icons.wifi_off_rounded,
                    size: size * 0.2, color: cs.onError),
              ),
            ),
        ],
      ),
    );
  }
}

/// Money text that rolls to its new value with an expressive ease.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney({
    super.key,
    required this.value,
    required this.currency,
    this.style,
    this.signed = false,
  });

  final int value;
  final CurrencyInfo currency;
  final TextStyle? style;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: Motion.slow,
      curve: Motion.effects,
      builder: (context, v, _) => Text(
        formatMoney(v.round(), currency, signed: signed),
        style: style,
        maxLines: 1,
        overflow: TextOverflow.fade,
        softWrap: false,
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Text(
        text.toUpperCase(),
        style: t.textTheme.labelMedium?.copyWith(
          color: t.colorScheme.primary,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
      ),
    );
  }
}

void showError(BuildContext context, String msg) {
  final cs = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg, style: TextStyle(color: cs.onErrorContainer)),
      backgroundColor: cs.errorContainer,
      showCloseIcon: true,
      closeIconColor: cs.onErrorContainer,
    ));
}

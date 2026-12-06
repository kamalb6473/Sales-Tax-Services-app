import 'package:flutter/material.dart';

/// Local vector-style rendering of the BRA wordmark for offline use.
/// The app is an independent prototype and is not an official BRA product.
class BraBrand extends StatelessWidget {
  const BraBrand({
    super.key,
    this.compact = false,
    this.onDark = false,
    this.showDisclaimer = false,
    this.centered = false,
  });

  final bool compact;
  final bool onDark;
  final bool showDisclaimer;
  final bool centered;

  static const green = Color(0xFF087044);
  static const deepGreen = Color(0xFF075638);
  static const navy = Color(0xFF0B2340);
  static const gold = Color(0xFFD6B45B);

  @override
  Widget build(BuildContext context) {
    final foreground = onDark ? Colors.white : navy;
    final markColor = onDark ? const Color(0xFF72D6A5) : green;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: centered ? MainAxisSize.min : MainAxisSize.max,
          mainAxisAlignment: centered ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            Text(
              'BRA',
              style: TextStyle(
                color: markColor,
                fontSize: compact ? 25 : 42,
                height: 0.95,
                letterSpacing: compact ? -1.8 : -3.2,
                fontWeight: FontWeight.w900,
                fontFamily: 'serif',
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 12),
              Container(width: 2, height: 42, color: gold),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  'BALOCHISTAN\nREVENUE AUTHORITY',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 13,
                    height: 1.05,
                    letterSpacing: 0.45,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (!compact) ...[
          const SizedBox(height: 5),
          Text(
            'Generating Revenue for People of Balochistan',
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              color: onDark ? Colors.white70 : deepGreen,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.12,
            ),
          ),
        ],
        if (showDisclaimer) ...[
          const SizedBox(height: 8),
          Text(
            'Independent offline prototype • Not an official BRA application',
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              color: onDark ? Colors.white60 : Colors.black54,
              fontSize: 10,
            ),
          ),
        ],
      ],
    );
  }
}

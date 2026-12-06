import 'package:flutter/material.dart';
import '../app_strings.dart';

/// Offline BRA identity assets for this independent taxpayer-services prototype.
/// The compact mark and full lockup are image assets, not a claim of BRA affiliation.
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
    final logo = Image.asset(
      compact ? 'assets/images/bra_logo_mark.png' : 'assets/images/bra_logo_full.png',
      fit: BoxFit.contain,
      height: compact ? 28 : 104,
      width: compact ? 104 : 360,
      semanticLabel: compact
          ? 'BRA'
          : 'Balochistan Revenue Authority — Generating Revenue for People of Balochistan',
      filterQuality: FilterQuality.high,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        if (onDark)
          Container(
            padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 10, vertical: compact ? 3 : 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: logo,
          )
        else
          logo,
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

import 'package:flutter/material.dart';

/// Unified embossed Islamic Gold Dinar vector icon used across Home, Knights
/// Store, and Conquest Map HUD — replaces inconsistent OS emoji (`🪙`) and
/// culturally mismatched dollar icons (`$`).
class RoyalCoinIcon extends StatelessWidget {
  final double size;

  const RoyalCoinIcon({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          center: Alignment(-0.28, -0.28),
          radius: 0.9,
          colors: [
            Color(0xFFFFF3B0),
            Color(0xFFF3C644),
            Color(0xFFB45309),
          ],
          stops: [0.0, 0.55, 1.0],
        ),
        border: Border.all(
          color: const Color(0xFFFFE082),
          width: (size * 0.09).clamp(1.0, 1.8),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD97706).withValues(alpha: 0.45),
            blurRadius: size * 0.25,
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: size * 0.52,
          height: size * 0.52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFF78350F).withValues(alpha: 0.65),
              width: (size * 0.07).clamp(0.8, 1.3),
            ),
          ),
          child: Center(
            child: Transform.rotate(
              angle: 0.785398, // 45 deg Islamic geometric star/diamond mint mark
              child: Container(
                width: size * 0.22,
                height: size * 0.22,
                color: const Color(0xFF78350F).withValues(alpha: 0.75),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

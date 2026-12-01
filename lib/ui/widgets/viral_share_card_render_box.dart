import 'package:flutter/material.dart';

import '../../data/models/share_card_data_model.dart';

/// Branded Andalusian Royal Victory / Wisdom Share Card rendered inside a
/// `RepaintBoundary` for high-DPI (`2.0x–2.5x`) PNG export via [ViralShareHelper].
class ViralShareCardRenderBox extends StatelessWidget {
  final GlobalKey boundaryKey;
  final ShareCardData data;

  const ViralShareCardRenderBox({
    super.key,
    required this.boundaryKey,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final accent = data.accentColor;

    return RepaintBoundary(
      key: boundaryKey,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          width: 340,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Color(0xFF1F103D),
                Color(0xFF120826),
                Color(0xFF0A0416),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: accent.withValues(alpha: 0.85),
              width: 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.25),
                blurRadius: 22,
                spreadRadius: 1,
              ),
            ],
          ),
          child: CustomPaint(
            painter: _AndalusianFramePainter(accent: accent),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTopBrandRow(accent),
                  const SizedBox(height: 14),
                  _buildKindPill(accent),
                  const SizedBox(height: 12),
                  if (data.stars != null) ...[
                    _buildStarsRow(data.stars!),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    data.headline,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      color: Color(0xFFFFF8E1),
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.34),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          data.subtitle,
                          textAlign: TextAlign.center,
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            color: Color(0xFFF1F5F9),
                            fontSize: 13.5,
                            height: 1.6,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (data.highlightText.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.55),
                              ),
                            ),
                            child: Text(
                              data.highlightText,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                color: accent,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (data.playerName.trim().isNotEmpty ||
                      data.secondaryMeta.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildPlayerOrMetaRow(accent),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    height: 1,
                    color: accent.withValues(alpha: 0.28),
                  ),
                  const SizedBox(height: 10),
                  _buildFooterCta(accent),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBrandRow(Color accent) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/images/logo.png',
            width: 34,
            height: 34,
            cacheWidth: 128,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(
              Icons.shield_rounded,
              color: accent,
              size: 28,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'معركة أحفاد الصحابة',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: accent,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  height: 1.2,
                ),
              ),
              const Text(
                'ميادين السيرة والمعرفة الإسلامية',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: Color(0xFFCBD5E1),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKindPill(Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(data.kind.badgeIcon, color: accent, size: 15),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              data.kind.arabicBadge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarsRow(int stars) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
        final filled = index < stars;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Icon(
            filled ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 30,
            color: filled
                ? const Color(0xFFFFD700)
                : Colors.white.withValues(alpha: 0.25),
          ),
        );
      }),
    );
  }

  Widget _buildPlayerOrMetaRow(Color accent) {
    final hasPlayer = data.playerName.trim().isNotEmpty;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (hasPlayer) ...[
          Icon(Icons.person_rounded, color: accent, size: 15),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              data.playerRank.trim().isNotEmpty
                  ? '${data.playerName} • ${data.playerRank}'
                  : data.playerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Color(0xFFE2E8F0),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ] else
          Flexible(
            child: Text(
              data.secondaryMeta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Color(0xFFCBD5E1),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFooterCta(Color accent) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Expanded(
          child: Text(
            'تحدّني الآن في Google Play ⚔️',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              color: Color(0xFFFFF8E1),
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'أحفاد الصحابة',
            style: TextStyle(
              fontFamily: 'Cairo',
              color: Color(0xFF0D061A),
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}

class _AndalusianFramePainter extends CustomPainter {
  final Color accent;
  const _AndalusianFramePainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final insetRect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final borderPaint = Paint()
      ..color = accent.withValues(alpha: 0.26)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(insetRect, const Radius.circular(18)),
      borderPaint,
    );

    final cornerPaint = Paint()
      ..color = accent.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    const len = 14.0;
    const pad = 12.0;
    // Top-left
    canvas.drawLine(const Offset(pad, pad + len), const Offset(pad, pad), cornerPaint);
    canvas.drawLine(const Offset(pad, pad), const Offset(pad + len, pad), cornerPaint);
    // Top-right
    canvas.drawLine(Offset(size.width - pad - len, pad), Offset(size.width - pad, pad), cornerPaint);
    canvas.drawLine(Offset(size.width - pad, pad), Offset(size.width - pad, pad + len), cornerPaint);
    // Bottom-left
    canvas.drawLine(Offset(pad, size.height - pad - len), Offset(pad, size.height - pad), cornerPaint);
    canvas.drawLine(Offset(pad, size.height - pad), Offset(pad + len, size.height - pad), cornerPaint);
    // Bottom-right
    canvas.drawLine(Offset(size.width - pad - len, size.height - pad), Offset(size.width - pad, size.height - pad), cornerPaint);
    canvas.drawLine(Offset(size.width - pad, size.height - pad - len), Offset(size.width - pad, size.height - pad), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant _AndalusianFramePainter oldDelegate) =>
      oldDelegate.accent != accent;
}

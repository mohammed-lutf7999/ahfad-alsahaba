import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/haptic_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/share_card_data_model.dart';
import '../../data/services/floating_zikr_service.dart';
import 'share_action_bottom_sheet.dart';

/// Displays a serene, non-blocking Royal Andalusian Zikr / Salaf Quote capsule
/// sliding smoothly from the RIGHT edge of the screen inside the app (works on
/// Android & iOS with zero permissions; auto-dismisses after 5.5s).
class InAppZikrCapsule {
  InAppZikrCapsule._();

  static OverlayEntry? _activeEntry;

  static void dismissActive() {
    final entry = _activeEntry;
    _activeEntry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }

  static void show(
    BuildContext context, {
    FloatingZikrEntry? entry,
    Duration holdDuration = const Duration(milliseconds: 5400),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    dismissActive();

    final data = entry ?? FloatingZikrService.instance.nextInAppEntry();
    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (_) => _RightEdgeZikrPill(
        entry: data,
        holdDuration: holdDuration,
        onRemove: () {
          if (_activeEntry == overlayEntry) {
            _activeEntry = null;
          }
          if (overlayEntry.mounted) {
            overlayEntry.remove();
          }
        },
        onTapEntry: () {
          if (!context.mounted) return;
          ShareActionBottomSheet.show(
            context,
            ShareCardData.dailyQuote(data.toQuote()),
          );
        },
      ),
    );
    _activeEntry = overlayEntry;
    overlay.insert(overlayEntry);
  }
}

class _RightEdgeZikrPill extends StatefulWidget {
  final FloatingZikrEntry entry;
  final Duration holdDuration;
  final VoidCallback onRemove;
  final VoidCallback onTapEntry;

  const _RightEdgeZikrPill({
    required this.entry,
    required this.holdDuration,
    required this.onRemove,
    required this.onTapEntry,
  });

  @override
  State<_RightEdgeZikrPill> createState() => _RightEdgeZikrPillState();
}

class _RightEdgeZikrPillState extends State<_RightEdgeZikrPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  Timer? _autoDismissTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 280),
    );
    _slide = Tween<Offset>(
      begin: const Offset(1.05, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward();
    _autoDismissTimer = Timer(widget.holdDuration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    try {
      await _controller.reverse();
    } catch (e) {
      debugPrint('InAppZikrCapsule reverse skipped: $e');
    }
    widget.onRemove();
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final topPadding = MediaQuery.paddingOf(context).top;
    final maxWidth = (MediaQuery.sizeOf(context).width * 0.80).clamp(240.0, 310.0);

    return Positioned(
      top: topPadding + 62,
      right: 0,
      child: SlideTransition(
        position: _slide,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              key: const ValueKey('in_app_zikr_capsule'),
              onHorizontalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) > 120) {
                  unawaited(_dismiss());
                }
              },
              onTap: () {
                unawaited(HapticService.instance.tap());
                unawaited(_dismiss());
                widget.onTapEntry();
              },
              child: Container(
                width: maxWidth,
                padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      customTheme.surfaceCard.withValues(alpha: 0.98),
                      customTheme.deepBackground.withValues(alpha: 0.98),
                    ],
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(22),
                    bottomLeft: Radius.circular(22),
                    topRight: Radius.circular(4),
                    bottomRight: Radius.circular(4),
                  ),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.82),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 16,
                      offset: const Offset(-2, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded, color: accent, size: 15),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.entry.badge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              color: accent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        InkWell(
                          key: const ValueKey('in_app_zikr_close_btn'),
                          onTap: () => unawaited(_dismiss()),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      widget.entry.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Color(0xFFFFF8E1),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '— ${widget.entry.source}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        color: customTheme.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

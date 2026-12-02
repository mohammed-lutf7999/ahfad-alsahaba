import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/haptic_service.dart';
import '../../core/share_service.dart';
import '../../core/sound_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../core/viral_share_helper.dart';
import '../../data/models/share_card_data_model.dart';
import '../../data/services/app_control_service.dart';
import '../../data/services/viral_growth_service.dart';
import 'top_notification.dart';
import 'viral_share_card_render_box.dart';

/// 100%-opaque Royal Modal Bottom Sheet previewing the Andalusian Victory /
/// Wisdom Share Card and letting the player share it as a high-DPI PNG image,
/// quick text, or clipboard copy.
class ShareActionBottomSheet extends StatefulWidget {
  final ShareCardData data;

  const ShareActionBottomSheet({super.key, required this.data});

  static Future<void> show(BuildContext context, ShareCardData data) {
    if (!AppControlService.instance.isFeatureEnabled('viral_share_cards')) {
      TopNotification.showError(
        context,
        'بطاقات المشاركة البصرية متوقفة مؤقتاً من الإدارة 🔒',
      );
      return Future<void>.value();
    }
    unawaited(SoundService().playTap());
    unawaited(HapticService.instance.tap());
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (_) => ShareActionBottomSheet(data: data),
    );
  }

  @override
  State<ShareActionBottomSheet> createState() => _ShareActionBottomSheetState();
}

class _ShareActionBottomSheetState extends State<ShareActionBottomSheet> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  bool _isBusy = false;

  Future<void> _shareAsImage() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      unawaited(HapticService.instance.tap());
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final bytes = await ViralShareHelper.captureBoundaryToPng(
        _cardBoundaryKey,
        devicePixelRatio: dpr,
      );
      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذر تجهيز صورة البطاقة — جارٍ المشاركة كنص',
              style: TextStyle(fontFamily: 'Cairo'),
            ),
          ),
        );
        await ShareService.shareText(widget.data.shareCaption);
      } else {
        await ViralShareHelper.shareCapturedPng(
          bytes,
          caption: widget.data.shareCaption,
        );
      }
      unawaited(ViralGrowthService.instance.recordLocalShareEvent(widget.data.kind));
      unawaited(HapticService.instance.victoryPulse());
    } catch (e) {
      debugPrint('ShareActionBottomSheet image share error: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _shareAsText() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      unawaited(HapticService.instance.tap());
      await ShareService.shareText(widget.data.shareCaption);
      unawaited(ViralGrowthService.instance.recordLocalShareEvent(widget.data.kind));
    } catch (e) {
      debugPrint('ShareActionBottomSheet text share error: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _copyCaption() async {
    unawaited(HapticService.instance.tap());
    await Clipboard.setData(ClipboardData(text: widget.data.shareCaption));
    unawaited(ViralGrowthService.instance.recordLocalShareEvent(widget.data.kind));
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'تم نسخ نص المشاركة بنجاح 📋',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Cairo'),
        ),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: customTheme.surfaceCard.withValues(alpha: 1.0),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            color: customTheme.surfaceCard.withValues(alpha: 1.0),
            border: Border(
              top: BorderSide(color: accent.withValues(alpha: 0.55), width: 1.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'مشاركة البطاقة الملكية',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: accent,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ViralShareCardRenderBox(
                      boundaryKey: _cardBoundaryKey,
                      data: widget.data,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      key: const ValueKey('viral_share_image_btn'),
                      onPressed: _isBusy ? null : _shareAsImage,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: customTheme.onAccent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _isBusy
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: customTheme.onAccent,
                              ),
                            )
                          : const Icon(Icons.share_rounded, size: 20),
                      label: Text(
                        _isBusy
                            ? 'جارٍ تجهيز البطاقة...'
                            : 'مشاركة البطاقة المصوّرة ⚔️',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            key: const ValueKey('viral_share_text_btn'),
                            onPressed: _isBusy ? null : _shareAsText,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              side: BorderSide(
                                color: accent.withValues(alpha: 0.45),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.text_snippet_rounded, size: 17),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'مشاركة كنص',
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            key: const ValueKey('viral_share_copy_btn'),
                            onPressed: _isBusy ? null : _copyCaption,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              side: BorderSide(
                                color: accent.withValues(alpha: 0.45),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 17),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'نسخ النص',
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w700,
                                ),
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
        ),
      ),
    );
  }
}

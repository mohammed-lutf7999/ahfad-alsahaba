import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/app_theme.dart';
import '../../../../core/invite_code_normalizer.dart';
import '../../../../core/theme/app_custom_theme.dart';

/// Shared 6-digit PIN display card for [PrivateRoomLobbyScreen] with Copy & WhatsApp buttons.
class PinCodeDisplayCard extends StatelessWidget {
  const PinCodeDisplayCard({
    super.key,
    required this.formattedCode,
    required this.onCopyCode,
    required this.onShareWhatsApp,
  });

  final String formattedCode;
  final VoidCallback onCopyCode;
  final VoidCallback onShareWhatsApp;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        color: AppTheme.primaryDark.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.accentColor.withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentColor.withValues(alpha: 0.1),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'رمز دخول الغرفة الذهبي',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
              fontFamily: 'Cairo',
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            child: Text(
              formattedCode,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                color: AppTheme.accentColor,
                fontSize: 36,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
                fontFamily: 'Cairo',
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white30),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onCopyCode,
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text(
                    'نسخ الكود',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                    elevation: 3,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onShareWhatsApp,
                  icon: const Icon(Icons.send_rounded, size: 16),
                  label: const Text(
                    'مشاركة واتساب',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Interactive 6-digit PIN input boxes (LTR forced so digits flow 1->6 left-to-right
/// inside Arabic RTL screens, with Arabic-Indic/Persian digit conversion & 360dp safety).
class PinCodeInputBoxes extends StatelessWidget {
  const PinCodeInputBoxes({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback? onSubmitted;

  void _focusAndShowKeyboard() {
    focusNode.requestFocus();
    unawaited(
      SystemChannels.textInput.invokeMethod<void>('TextInput.show').catchError(
        (_) {},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = InviteCodeNormalizer.extractNumericPin(
      controller.text,
      length: 6,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _focusAndShowKeyboard,
      child: SizedBox(
        height: 54,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.0,
                  child: TextField(
                    key: const Key('private_room_pin_hidden_field'),
                    controller: controller,
                    focusNode: focusNode,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    enableSuggestions: false,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      counterText: '',
                    ),
                    inputFormatters: const [
                      NumericPinInputFormatter(maxLength: 6),
                    ],
                    onChanged: onChanged,
                    onSubmitted: (_) => onSubmitted?.call(),
                  ),
                ),
              ),
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                key: const Key('private_room_pin_boxes_row'),
                textDirection: TextDirection.ltr,
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(6, (index) {
                  final digit = index < text.length ? text[index] : '';
                  final isFocused = index == text.length ||
                      (text.length == 6 && index == 5 && focusNode.hasFocus);
                  return Expanded(
                    child: Container(
                      key: Key('private_room_pin_box_$index'),
                      height: 50,
                      margin: EdgeInsets.only(
                        left: index == 3 ? 10 : 3,
                        right: index == 2 ? 10 : 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isFocused
                              ? AppTheme.accentColor
                              : (digit.isNotEmpty
                                  ? AppTheme.accentColor.withValues(alpha: 0.6)
                                  : Colors.white24),
                          width: isFocused ? 2.0 : 1.0,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          digit,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            color: AppTheme.accentColor,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Maintenance / disabled notice card shown when `privateRooms` feature flag is off.
class PrivateRoomDisabledCard extends StatelessWidget {
  const PrivateRoomDisabledCard({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppCustomTheme.of(context).surfaceCard.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppTheme.accentColor.withValues(alpha: 0.55),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.castle_outlined,
                size: 50,
                color: AppTheme.accentColor,
              ),
              const SizedBox(height: 14),
              const Text(
                'غرف التحدي الخاصة مغلقة مؤقتاً',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'هذه الميزة متوقفة مؤقتاً للصيانة والتحديث، ويمكنك التنافس في الأوضاع الأخرى.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: onBack,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: AppTheme.primaryDark,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text(
                    'العودة',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

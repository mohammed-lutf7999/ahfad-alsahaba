import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/theme/app_custom_theme.dart';

class OptionButton extends StatefulWidget {
  final String text;
  final int index;
  final bool isSelected;
  final bool isCorrect;
  final bool isAnswered;
  final VoidCallback onTap;

  const OptionButton({super.key, required this.text, required this.index, required this.isSelected, required this.isCorrect, required this.isAnswered, required this.onTap});

  @override
  State<OptionButton> createState() => _OptionButtonState();
}

class _OptionButtonState extends State<OptionButton> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(duration: const Duration(milliseconds: 100), vsync: this);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.98).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Color _getBackgroundColor(AppCustomTheme customTheme) {
    if (!widget.isAnswered) {
      return widget.isSelected
          ? customTheme.sovereignAccent.withValues(alpha: 0.22)
          : customTheme.surfaceElevated;
    }
    if (widget.isCorrect) return AppTheme.successColor.withValues(alpha: 0.22);
    if (widget.isSelected && !widget.isCorrect) {
      return AppTheme.errorColor.withValues(alpha: 0.22);
    }
    return customTheme.surfaceCard.withValues(alpha: 0.85);
  }

  Color _getBorderColor(AppCustomTheme customTheme) {
    if (!widget.isAnswered) {
      return widget.isSelected
          ? customTheme.sovereignAccent
          : customTheme.borderAccent;
    }
    if (widget.isCorrect) return AppTheme.successColor;
    if (widget.isSelected && !widget.isCorrect) return AppTheme.errorColor;
    return customTheme.borderSubtle;
  }

  IconData? _getIcon() {
    if (!widget.isAnswered) return null;
    if (widget.isCorrect) return Icons.check_rounded;
    if (widget.isSelected && !widget.isCorrect) return Icons.close_rounded;
    return null;
  }

  String _getOptionLetter() {
    switch (widget.index) {
      case 0: return 'أ';
      case 1: return 'ب';
      case 2: return 'ج';
      case 3: return 'د';
      default: return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return GestureDetector(
      onTapDown: widget.isAnswered ? null : (_) => _animationController.forward(),
      onTapUp: widget.isAnswered ? null : (_) { _animationController.reverse(); widget.onTap(); },
      onTapCancel: widget.isAnswered ? null : () => _animationController.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _getBackgroundColor(customTheme),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _getBorderColor(customTheme), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: accent.withAlpha(18),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: widget.isAnswered
                      ? (widget.isCorrect
                          ? const LinearGradient(colors: [AppTheme.successColor, Color(0xFF66BB6A)])
                          : (widget.isSelected
                              ? const LinearGradient(colors: [AppTheme.errorColor, Color(0xFFEF5350)])
                              : null))
                      : (widget.isSelected ? customTheme.buttonGradient : null),
                  color: widget.isAnswered
                      ? (widget.isCorrect || widget.isSelected
                          ? null
                          : Colors.white.withValues(alpha: 0.08))
                      : (widget.isSelected ? null : accent.withAlpha(32)),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: _getIcon() != null
                      ? Icon(_getIcon(), color: Colors.white, size: 20)
                      : Text(
                          _getOptionLetter(),
                          style: TextStyle(
                            color: widget.isSelected
                                ? customTheme.onAccent
                                : accent,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.text,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: widget.isAnswered
                        ? (widget.isCorrect
                            ? const Color(0xFF4ADE80)
                            : (widget.isSelected
                                ? const Color(0xFFF87171)
                                : customTheme.textMuted))
                        : customTheme.textLight,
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

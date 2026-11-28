import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/app_routes.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/local/shared_prefs_service.dart';
import '../../../data/models/player_profile_model.dart';
import '../../widgets/avatar_selector.dart';

class SettingsProfileCard extends StatelessWidget {
  final PlayerProfile profile;
  final VoidCallback onProfileUpdated;

  const SettingsProfileCard({
    super.key,
    required this.profile,
    required this.onProfileUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final playerCode = profile.playerCode.trim().isNotEmpty
        ? profile.playerCode.trim()
        : (SharedPrefsService.getDevicePlayerCode() ?? 'SAH-0000');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            customTheme.surfaceElevated,
            accent.withValues(alpha: 0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: customTheme.borderAccent),
      ),
      child: Column(
        children: [
          Row(
            textDirection: TextDirection.rtl,
            children: [
              ProfileAvatar(avatarIndex: profile.avatarIndex, size: 60),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      profile.name,
                      style: TextStyle(
                        color: accent,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '${profile.totalScore}',
                          style: TextStyle(
                            color: customTheme.textLight.withValues(alpha: 0.8),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.stars_rounded,
                          color: accent,
                          size: 18,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${profile.highScore}',
                          style: TextStyle(
                            color: customTheme.textLight.withValues(alpha: 0.8),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.emoji_events_rounded,
                          color: customTheme.secondaryAccent,
                          size: 18,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: customTheme.deepBackground.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: accent.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                Icon(
                  Icons.badge_outlined,
                  color: accent,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'كود اللاعب:',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: customTheme.textMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SelectableText(
                    playerCode,
                    key: const Key('settings_player_code_text'),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: customTheme.secondaryAccent,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                    maxLines: 1,
                  ),
                ),
                InkWell(
                  key: const Key('settings_copy_player_code_btn'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () async {
                    SoundService().playClick();
                    await Clipboard.setData(ClipboardData(text: playerCode));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تم نسخ كود اللاعب: $playerCode ✅'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'نسخ',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () async {
                    SoundService().playClick();
                    await Navigator.pushNamed(
                      context,
                      AppRoutes.profileSelector,
                    );
                    onProfileUpdated();
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    decoration: BoxDecoration(
                      color: customTheme.deepBackground.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: customTheme.borderSubtle),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.swap_horiz_rounded,
                            color: customTheme.textLight.withValues(alpha: 0.8),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'تبديل السجل',
                            style: TextStyle(
                              color: customTheme.textLight.withValues(alpha: 0.85),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () async {
                    SoundService().playClick();
                    await Navigator.pushNamed(
                      context,
                      AppRoutes.profileSetup,
                      arguments: {'existingProfile': profile},
                    );
                    onProfileUpdated();
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: customTheme.buttonGradient,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.edit_rounded,
                            color: customTheme.onAccent,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'تعديل',
                            style: TextStyle(
                              color: customTheme.onAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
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

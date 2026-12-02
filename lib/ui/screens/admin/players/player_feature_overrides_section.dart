import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../release/release_feature_flags_card.dart';

/// Per-player tri-state feature override matrix (inherit / force-allow / force-deny)
/// with 4 1-tap presets, Core 9 visible directly, and 15 advanced flags in a collapsible accordion.
class PlayerFeatureOverridesSection extends StatelessWidget {
  final Map<String, bool> overrides;
  final void Function(String key, bool? nextState) onOverrideChanged;
  final void Function(Map<String, bool> nextOverrides) onApplyPreset;

  const PlayerFeatureOverridesSection({
    super.key,
    required this.overrides,
    required this.onOverrideChanged,
    required this.onApplyPreset,
  });

  static const Set<String> _coreKeys = {
    'online_multiplayer',
    'private_rooms',
    'diwan_chat',
    'guilds_arenas',
    'guild_chat',
    'friendships',
    'private_chat',
    'private_chat_free_text',
    'conquest_map',
  };

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    final allSpecs = [
      ...ReleaseFeatureFlagsCard.flagSpecs
          .where((s) => s.key != 'live_arena_host_restricted'),
      (
        key: 'bypass_maintenance',
        title: 'تجاوز وضع الصيانة الطارئة (تجريبي VIP) 🛠️',
        subtitle: 'يسمح لهذا اللاعب بالدخول أثناء الصيانة لاختبار المزايا',
      ),
    ];
    final coreSpecs = allSpecs.where((s) => _coreKeys.contains(s.key)).toList();
    final advancedSpecs =
        allSpecs.where((s) => !_coreKeys.contains(s.key)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'قوالب الصلاحيات السريعة (بضغطة واحدة):',
          style: TextStyle(
            fontFamily: 'Cairo',
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _presetChip(
              label: '🎓 معلم ومشرف حلقة',
              color: const Color(0xFF10B981),
              onTap: () => onApplyPreset({
                ...overrides,
                'guilds_arenas': true,
                'guild_chat': true,
                'private_rooms': true,
                'diwan_chat': true,
              }),
            ),
            _presetChip(
              label: '🧪 مختبِر VIP',
              color: accent,
              onTap: () => onApplyPreset({
                ...overrides,
                'bypass_maintenance': true,
                'conquest_map': true,
                'private_chat': true,
                'guild_chat': true,
              }),
            ),
            _presetChip(
              label: '🔇 تقييد اجتماعي',
              color: Colors.redAccent,
              onTap: () => onApplyPreset({
                ...overrides,
                'diwan_chat': false,
                'guild_chat': false,
                'private_chat': false,
                'friendships': false,
              }),
            ),
            _presetChip(
              label: '↺ وراثة للكل',
              color: Colors.white70,
              onTap: () => onApplyPreset(const {}),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'المصفوفة الفردية (تخصيصات نشطة: ${overrides.length}):',
          style: const TextStyle(
            fontFamily: 'Cairo',
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        for (final spec in coreSpecs)
          _buildTriStateRow(context, spec.key, spec.title, accent),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            collapsedIconColor: accent,
            iconColor: accent,
            title: Text(
              'ميزات إضافية متقدمة + تجاوز الصيانة (${advancedSpecs.length})',
              style: TextStyle(
                fontFamily: 'Cairo',
                color: accent,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            children: [
              for (final spec in advancedSpecs)
                _buildTriStateRow(context, spec.key, spec.title, accent),
            ],
          ),
        ),
      ],
    );
  }

  Widget _presetChip({
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ActionChip(
      backgroundColor: color.withValues(alpha: 0.14),
      side: BorderSide(color: color.withValues(alpha: 0.5)),
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
      onPressed: onTap,
    );
  }

  Widget _buildTriStateRow(
    BuildContext context,
    String featureKey,
    String title,
    Color accent,
  ) {
    final current = overrides[featureKey];
    final stateLabel = current == null
        ? 'وراثة'
        : (current ? 'منح ✅' : 'منع 🚫');
    final stateColor = current == null
        ? Colors.white60
        : (current ? const Color(0xFF10B981) : Colors.redAccent);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: current != null
              ? stateColor.withValues(alpha: 0.55)
              : Colors.white12,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            key: Key('tri_state_$featureKey'),
            onTap: () {
              // Cycle: inherit (null) -> force-allow (true) -> force-deny (false) -> inherit (null)
              final next = current == null ? true : (current ? false : null);
              onOverrideChanged(featureKey, next);
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: stateColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: stateColor.withValues(alpha: 0.6)),
              ),
              child: Text(
                stateLabel,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: stateColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

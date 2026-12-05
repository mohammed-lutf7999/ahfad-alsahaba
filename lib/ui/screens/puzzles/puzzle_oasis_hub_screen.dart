import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/puzzle_oasis_models.dart';
import '../../../data/models/puzzle_payload_models.dart';
import '../../../data/services/profile_service.dart';
import '../../../data/services/puzzle_oasis_service.dart';
import '../../widgets/royal_coin_icon.dart';
import 'puzzle_play_screen.dart';
import 'widgets/oasis_hub_cards.dart';

/// Hub screen for «واحة الألغاز والمعرفة» (Plan 22 / M41).
class PuzzleOasisHubScreen extends StatefulWidget {
  const PuzzleOasisHubScreen({super.key});

  @override
  State<PuzzleOasisHubScreen> createState() => _PuzzleOasisHubScreenState();
}

class _PuzzleOasisHubScreenState extends State<PuzzleOasisHubScreen> {
  QuestionType? _selectedFilter;
  bool _loading = true;

  static const _filterModes = <QuestionType>[
    QuestionType.wordWheel,
    QuestionType.miniCrossword,
    QuestionType.letterTiles,
    QuestionType.sequenceOrder,
    QuestionType.matchPairs,
    QuestionType.trueFalseSwipe,
  ];

  @override
  void initState() {
    super.initState();
    PuzzleOasisService.instance.addListener(_onServiceChanged);
    unawaited(_boot());
  }

  Future<void> _boot() async {
    await PuzzleOasisService.instance.init();
    unawaited(PuzzleOasisService.instance.pullAndMergeFromCloud());
    if (mounted) setState(() => _loading = false);
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    PuzzleOasisService.instance.removeListener(_onServiceChanged);
    super.dispose();
  }

  Future<void> _openStage(OasisStage stage, {bool isDaily = false}) async {
    SoundService().playClick();
    unawaited(HapticService.instance.tap());
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PuzzlePlayScreen(
          stage: stage,
          isDailyAttempt: isDaily,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final service = PuzzleOasisService.instance;
    final state = service.state;
    final stages = service.stages;
    final filtered = _selectedFilter == null
        ? stages
        : stages.where((s) => s.primaryMode == _selectedFilter).toList();
    final daily = service.dailyStage;
    final dailyDone = state.isDailyCompletedFor(service.todayUtcDateKey);
    final coins = ProfileService.instance.activeProfile?.coins ?? 0;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.deepBackground,
        body: Container(
          decoration: BoxDecoration(gradient: theme.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                _buildHeader(theme, coins),
                OasisStatsStrip(state: state, totalStages: stages.length),
                _buildFilterChips(theme),
                Expanded(
                  child: _loading
                      ? Center(
                          child: CircularProgressIndicator(
                            color: theme.sovereignAccent,
                          ),
                        )
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: filtered.length + (daily != null ? 1 : 0),
                          itemBuilder: (context, idx) {
                            if (daily != null && idx == 0) {
                              return OasisDailyCard(
                                daily: daily,
                                completed: dailyDone,
                                onTap: () => _openStage(daily, isDaily: true),
                              );
                            }
                            final stage =
                                filtered[daily != null ? idx - 1 : idx];
                            return OasisStageCard(
                              stage: stage,
                              stars: state.starsForStage(stage.id),
                              onTap: () => _openStage(stage),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppCustomTheme theme, int coins) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('oasis_back_btn'),
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            color: theme.sovereignAccent,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'واحة الألغاز والمعرفة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: theme.textLight,
                  ),
                ),
                Text(
                  'إسلاميات • علوم وفضاء • جغرافيا • لغة وذكاء',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    color: theme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: theme.surfaceCard.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.sovereignAccent.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const RoyalCoinIcon(size: 16),
                const SizedBox(width: 5),
                Text(
                  '$coins',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: theme.sovereignAccent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(AppCustomTheme theme) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _buildChip(theme, null, 'الكل'),
          for (final mode in _filterModes)
            _buildChip(theme, mode, mode.arabicLabel),
        ],
      ),
    );
  }

  Widget _buildChip(AppCustomTheme theme, QuestionType? mode, String label) {
    final selected = _selectedFilter == mode;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        key: ValueKey('oasis_filter_${mode?.wireName ?? 'all'}'),
        selected: selected,
        onSelected: (_) {
          SoundService().playClick();
          setState(() => _selectedFilter = mode);
        },
        selectedColor: theme.sovereignAccent,
        backgroundColor: theme.surfaceCard.withValues(alpha: 0.72),
        side: BorderSide(
          color: selected
              ? theme.sovereignAccent
              : theme.sovereignAccent.withValues(alpha: 0.30),
        ),
        label: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? theme.onAccent : theme.textLight,
          ),
        ),
      ),
    );
  }
}

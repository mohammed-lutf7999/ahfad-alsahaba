import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/share_card_data_model.dart';
import '../../../data/services/challenge_game_service.dart';
import '../../../data/services/profile_service.dart';
import '../../widgets/result_card.dart';
import '../../widgets/share_action_bottom_sheet.dart';

/// شاشة نتائج التحدي
class ChallengeResultScreen extends StatefulWidget {
  const ChallengeResultScreen({super.key});

  @override
  State<ChallengeResultScreen> createState() => _ChallengeResultScreenState();
}

class _ChallengeResultScreenState extends State<ChallengeResultScreen>
    with TickerProviderStateMixin {
  late AnimationController _confettiController;
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    _confettiController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    )..repeat();
    
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _scaleAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );
    
    _scaleController.forward();
    final result = ChallengeGameService.instance.result;
    final localPlayer = ChallengeGameService.instance.localPlayer;
    final isWinner = result == null ||
        result.isDraw ||
        localPlayer?.id == result.winnerId;
    if (isWinner) {
      unawaited(SoundService().playVictory());
      unawaited(HapticService.instance.victoryPulse());
    } else {
      unawaited(SoundService().playDefeat());
      unawaited(HapticService.instance.defeatPulse());
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final result = ChallengeGameService.instance.result;
    final localPlayer = ChallengeGameService.instance.localPlayer;
    
    if (result == null || result.players.isEmpty) {
      return Scaffold(
        backgroundColor: customTheme.deepBackground,
        body: SafeArea(
          child: Center(
            child: CircularProgressIndicator(
              color: customTheme.sovereignAccent,
            ),
          ),
        ),
      );
    }
    
    final rankedPlayers = result.rankedPlayers;
    final winner = result.winner;
    final isDraw = result.isDraw;
    final isWinner = !isDraw && localPlayer?.id == result.winnerId;
    final otherPlayers = rankedPlayers.where((p) => p.id != winner.id).toList();
    
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _exitToHome();
      },
      child: Scaffold(
        backgroundColor: customTheme.deepBackground,
        body: Container(
          decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  
                  // Header
                  _buildHeader(isWinner, isDraw, customTheme),
                  
                  const SizedBox(height: 20),
                  
                  // Winner Card (Always top)
                  ScaleTransition(
                    scale: _scaleAnimation,
                    child: ResultCard(
                      player: winner,
                      rank: 1,
                      totalQuestions: result.totalQuestions,
                      isLocalPlayer: localPlayer?.id == winner.id,
                      isWinner: true,
                    ),
                  ),
                  
                  const SizedBox(height: 40),
                  
                  // Other Players (Horizontal List)
                  if (otherPlayers.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        children: [
                          Text(
                            'المنافسون',
                            style: TextStyle(
                              color: customTheme.textLight,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${otherPlayers.length} لاعبين',
                            style: TextStyle(
                              color: customTheme.textMuted,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 274, // Ample headroom for ranked ResultCard on compact/large font views
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        scrollDirection: Axis.horizontal,
                        itemCount: otherPlayers.length,
                        itemBuilder: (context, index) {
                          final player = otherPlayers[index];
                          // Calculate actual rank based on score position
                          final rank = rankedPlayers.indexOf(player) + 1;
                          
                          return ResultCard(
                            player: player,
                            rank: rank,
                            totalQuestions: result.totalQuestions,
                            isLocalPlayer: localPlayer?.id == player.id,
                            isWinner: false,
                          );
                        },
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 30),
                  if (isWinner) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton.icon(
                          key: const ValueKey('challenge_result_share_btn'),
                          onPressed: () {
                            final runnerUp = otherPlayers.isNotEmpty
                                ? otherPlayers.first
                                : null;
                            final prof = ProfileService.instance.activeProfile;
                            ShareActionBottomSheet.show(
                              context,
                              ShareCardData.onlineMatchWin(
                                myScore: winner.score,
                                opponentScore: runnerUp?.score ?? 0,
                                opponentName: runnerUp?.name ?? 'المنافسون',
                                trophyDelta: 0,
                                playerName: prof?.name ?? winner.name,
                                playerRank: prof?.effectiveTitle ?? '',
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: customTheme.sovereignAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            side: BorderSide(
                              color: customTheme.sovereignAccent,
                              width: 1.4,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.share_rounded, size: 19),
                          label: const Text(
                            'شارك انتصارك وتحدَّ أصدقاءك ⚔️',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Exit Button
                  _buildExitButton(customTheme),
                  
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isWinner, bool isDraw, AppCustomTheme customTheme) {
    final title = isDraw
        ? '🤝 تعادل مشرّف!'
        : (isWinner ? '🎉 انتصار ساحق! 🎉' : '🔥 منافسة قوية!');
    final subtitle = isDraw
        ? 'منافسة متكافئة بين الجميع حتى اللحظة الأخيرة'
        : (isWinner
            ? 'لقد تفوقت على الجميع بجدارة'
            : 'حظاً أوفر في المرة القادمة');
    return Column(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: customTheme.textLight,
            fontFamily: 'Cairo',
            shadows: [
              Shadow(color: customTheme.sovereignAccent, blurRadius: 20),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 14,
            color: customTheme.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildExitButton(AppCustomTheme customTheme) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      child: GestureDetector(
        onTap: _exitToHome,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            gradient: customTheme.buttonGradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: customTheme.sovereignAccent.withValues(alpha: 0.4),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.home_rounded, color: customTheme.onAccent),
              const SizedBox(width: 8),
              Text(
                'العودة للرئيسية',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: customTheme.onAccent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exitToHome() async {
    SoundService().playClick();
    await ChallengeGameService.instance.reset();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }
}

import 'dart:async';
import 'dart:math';

import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/services/multiplayer/matchmaking_service.dart';
import 'package:ahfad_alsahaba/data/services/multiplayer/multiplayer_models.dart';
import 'package:ahfad_alsahaba/logic/online_match_controller.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/lobby_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/widgets/online_match_waiting_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

List<Question> _sampleQuestions(int count) {
  return List.generate(
    count,
    (i) => Question(
      id: 'q_$i',
      questionText: 'سؤال اختباري رقم ${i + 1}؟',
      options: const ['خيار أ', 'خيار ب', 'خيار ج', 'خيار د'],
      correctAnswerIndex: 0,
      categoryId: 'quran',
      levelNumber: 1,
      explanation: 'شرح',
    ),
  );
}

Widget _wrapRtl360(Widget home) {
  return MaterialApp(
    theme: ThemeData(extensions: const [AppCustomTheme.andalusianGold]),
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(360, 800)),
        child: child!,
      ),
    ),
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('M37 Matchmaking Anti-Farming Expiry & Periodic 3s Retry', () {
    test('MatchmakingService expires lastOpponentId automatically after 60s', () {
      var fakeNow = DateTime.utc(2026, 12, 4, 12, 0, 0);
      final service = MatchmakingService(
        clientGetter: () => SupabaseClient('https://example.invalid', 'anon'),
        currentUserIdGetter: () => 'user_a',
      )..nowProvider = () => fakeNow;

      service.lastOpponentId = 'user_b';
      expect(service.lastOpponentId, 'user_b');

      fakeNow = fakeNow.add(const Duration(seconds: 59));
      expect(service.lastOpponentId, 'user_b');

      fakeNow = fakeNow.add(const Duration(seconds: 2));
      expect(service.lastOpponentId, isNull);
    });

    testWidgets('LobbyScreen re-queries findMatch every 3s while searching until paired', (tester) async {
      int findCalls = 0;
      await tester.pumpWidget(
        _wrapRtl360(
          LobbyScreen(
            matchFoundStreamOverride: const Stream<Map<String, dynamic>>.empty(),
            findMatchOverride: ({
              required String appVersion,
              int? trophies,
              String? lastOpponentId,
            }) async {
              findCalls++;
              return MatchmakingResult(success: true, isWaiting: true);
            },
          ),
        ),
      );

      // Initial call at t = 0s
      await tester.pump(const Duration(milliseconds: 50));
      expect(findCalls, 1);

      // Periodic retries at t = 3s and t = 6s
      await tester.pump(const Duration(seconds: 3));
      expect(findCalls, 2);

      await tester.pump(const Duration(seconds: 3));
      expect(findCalls, 3);
      expect(find.text('جاري توسيع نطاق الكؤوس للمطابقة...'), findsOneWidget);

      // Unmount cleanly and verify zero leaked timers
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('M37 Match Completion Barrier, Safety Timeout & Fair Bot', () {
    test('MatchCompletionStatus parses server JSON accurately', () {
      final waiting = MatchCompletionStatus.fromJson({
        'both_finished': false,
        'can_force_finish': false,
        'wait_elapsed_seconds': 4,
        'my_score': 85,
        'opponent_score': 72,
        'opponent_question_index': 4,
        'opponent_finished': false,
        'opponent_forfeited': false,
        'match_status': 'matched',
      });
      expect(waiting.canFinishNow, isFalse);
      expect(waiting.opponentScore, 72);
      expect(waiting.opponentQuestionIndex, 4);

      final ready = MatchCompletionStatus.fromJson({
        'both_finished': false,
        'can_force_finish': true,
        'wait_elapsed_seconds': 21,
        'opponent_forfeited': true,
      });
      expect(ready.canFinishNow, isTrue);
      expect(ready.opponentForfeited, isTrue);
    });

    testWidgets('OnlineMatchController waits for opponent before finalizing and resolves once opponent finishes', (tester) async {
      int markCalls = 0;
      int finishCalls = 0;
      OnlineMatchFinishSummary? finalSummary;

      final controller = OnlineMatchController(
        matchId: 'match_barrier_1',
        opponentId: 'opp_1',
        seed: 42,
        questionIds: const ['q_0'],
        enableAudioAndCloudSideEffects: false,
        questionsLoaderOverride: () async => _sampleQuestions(1),
        markFinishedOverride: () async {
          markCalls++;
          if (markCalls == 1) {
            return const MatchCompletionStatus(
              bothFinished: false,
              canForceFinish: false,
              opponentScore: 60,
              opponentQuestionIndex: 3,
            );
          }
          return const MatchCompletionStatus(
            bothFinished: true,
            canForceFinish: true,
            opponentScore: 101,
            opponentQuestionIndex: 5,
            opponentFinished: true,
          );
        },
        finalizeOverride: () async {
          finishCalls++;
          return const OnlineMatchFinishSummary(
            winnerId: 'opp_1',
            isWinner: false,
            isDraw: false,
            myScore: 85,
            opponentScore: 101,
            preSnapshot: null,
            trophiesDelta: -12,
            totalTrophies: 988,
            coinsEarned: 15,
            shieldConsumed: false,
            xpBannerConsumed: false,
          );
        },
        onMatchFinished: (summary) async {
          finalSummary = summary;
        },
      );

      await controller.initialize();
      await controller.submitAnswer(0);

      // Advance 2s for next-question transition -> enters waiting barrier
      await tester.pump(const Duration(seconds: 2));
      expect(markCalls, 1);
      expect(controller.waitingForOpponentToFinish, isTrue);
      expect(controller.opponentScore, 60);
      expect(controller.opponentQuestionIndex, 3);
      expect(finishCalls, 0);

      // Advance 1.6s -> polling detects opponent finished -> settles ONCE
      await tester.pump(const Duration(milliseconds: 1600));
      expect(markCalls, greaterThanOrEqualTo(2));
      expect(controller.waitingForOpponentToFinish, isFalse);
      expect(finishCalls, 1);
      expect(finalSummary?.opponentScore, 101);
      expect(finalSummary?.isWinner, isFalse);

      controller.dispose();
    });

    testWidgets('OnlineMatchController finalizes after safety timeout if opponent disconnects and leaks 0 timers on dispose', (tester) async {
      int finishCalls = 0;

      final controller = OnlineMatchController(
        matchId: 'match_timeout_1',
        opponentId: 'opp_dc',
        seed: 99,
        questionIds: const ['q_0'],
        enableAudioAndCloudSideEffects: false,
        waitOpponentTimeoutSeconds: 3,
        questionsLoaderOverride: () async => _sampleQuestions(1),
        markFinishedOverride: () async => const MatchCompletionStatus(
          bothFinished: false,
          canForceFinish: false,
          opponentScore: 20,
          opponentQuestionIndex: 1,
        ),
        finalizeOverride: () async {
          finishCalls++;
          return const OnlineMatchFinishSummary(
            winnerId: 'me',
            isWinner: true,
            isDraw: false,
            myScore: 25,
            opponentScore: 20,
            preSnapshot: null,
            trophiesDelta: 25,
            totalTrophies: 1025,
            coinsEarned: 20,
            shieldConsumed: false,
            xpBannerConsumed: false,
          );
        },
      );

      await controller.initialize();
      await controller.submitAnswer(0);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.waitingForOpponentToFinish, isTrue);
      expect(finishCalls, 0);

      // Advance 3s safety countdown -> auto-finalizes cleanly
      await tester.pump(const Duration(seconds: 3));
      expect(controller.waitingForOpponentToFinish, isFalse);
      expect(finishCalls, 1);

      controller.dispose();
    });

    testWidgets('OnlineMatchController finishes Ghost immediately (0s wait) and completes remaining Bot questions fairly', (tester) async {
      // 1) Ghost match finishes immediately with 0 wait
      int ghostMarkCalls = 0;
      int ghostFinishCalls = 0;
      final ghostCtrl = OnlineMatchController(
        matchId: 'match_ghost_1',
        opponentId: 'ghost_1',
        seed: 12,
        questionIds: const ['q_0'],
        isGhost: true,
        enableAudioAndCloudSideEffects: false,
        questionsLoaderOverride: () async => _sampleQuestions(1),
        markFinishedOverride: () async {
          ghostMarkCalls++;
          return const MatchCompletionStatus(bothFinished: false, canForceFinish: false);
        },
        onMatchFinished: (_) async => ghostFinishCalls++,
      );
      await ghostCtrl.initialize();
      await ghostCtrl.submitAnswer(0);
      await tester.pump(const Duration(seconds: 2));
      expect(ghostMarkCalls, 0);
      expect(ghostCtrl.waitingForOpponentToFinish, isFalse);
      expect(ghostFinishCalls, 1);
      ghostCtrl.dispose();

      // 2) Bot match simulates remaining unanswered bot questions fairly
      final botCtrl = OnlineMatchController(
        matchId: 'bot_1',
        opponentId: 'bot_opponent',
        seed: 7,
        questionIds: const ['q_0', 'q_1', 'q_2', 'q_3', 'q_4'],
        isBot: true,
        enableAudioAndCloudSideEffects: false,
        random: Random(42),
        questionsLoaderOverride: () async => _sampleQuestions(5),
      );
      await botCtrl.initialize();
      for (int i = 0; i < 5; i++) {
        await botCtrl.submitAnswer(0);
        await tester.pump(const Duration(seconds: 2));
      }
      expect(botCtrl.opponentQuestionIndex, 5);
      expect(botCtrl.opponentScore, greaterThan(0));
      botCtrl.dispose();
    });

    testWidgets('OnlineMatchWaitingOverlay renders cleanly on 360x800dp RTL with zero overflow', (tester) async {
      await tester.pumpWidget(
        _wrapRtl360(
          const Scaffold(
            body: Stack(
              children: [
                OnlineMatchWaitingOverlay(
                  myScore: 85,
                  opponentName: 'محمد عيسى بارجيس',
                  opponentScore: 79,
                  opponentQuestionIndex: 4,
                  totalQuestions: 5,
                  secondsRemaining: 22,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('online_match_waiting_overlay')), findsOneWidget);
      expect(find.text('أحسنت! أنهيت أسئلتك بنجاح 🎯'), findsOneWidget);
      expect(find.text('85'), findsOneWidget);
      expect(find.text('79'), findsOneWidget);
      expect(find.text('حسم تلقائي عادل خلال 22 ثانية'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

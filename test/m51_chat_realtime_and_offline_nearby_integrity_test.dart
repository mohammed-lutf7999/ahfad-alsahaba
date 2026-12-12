import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/challenge_config.dart';
import 'package:ahfad_alsahaba/data/models/challenge_message.dart';
import 'package:ahfad_alsahaba/data/models/multiplayer_player.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/services/chat_service.dart';
import 'package:ahfad_alsahaba/data/services/challenge_game_service.dart';
import 'package:ahfad_alsahaba/data/services/friends_and_dm_service.dart';
import 'package:ahfad_alsahaba/ui/widgets/result_card.dart';

List<Question> _sampleQuestions() => [
      Question(
        id: 'q1',
        categoryId: 'quran',
        levelNumber: 1,
        questionText: 'سؤال تجريبي 1',
        options: ['أ', 'ب', 'ج', 'د'],
        correctAnswerIndex: 0,
      ),
      Question(
        id: 'q2',
        categoryId: 'seerah',
        levelNumber: 2,
        questionText: 'سؤال تجريبي 2',
        options: ['أ', 'ب', 'ج', 'د'],
        correctAnswerIndex: 1,
      ),
      Question(
        id: 'q3',
        categoryId: 'aqeedah',
        levelNumber: 3,
        questionText: 'سؤال تجريبي 3',
        options: ['أ', 'ب', 'ج', 'د'],
        correctAnswerIndex: 2,
      ),
    ];

ChallengeMessage _wireRoundTrip(ChallengeMessage msg) =>
    ChallengeMessage.decode(msg.encode());

Widget _wrap360(Widget child) => MediaQuery(
      data: const MediaQueryData(
        size: Size(360, 800),
        padding: EdgeInsets.only(top: 48, bottom: 48),
      ),
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefsService.init(forceReload: true);
    ChatService.instance.resetForTesting();
    FriendsAndDmService.instance.resetForTesting();
  });

  group('M51 Offline Nearby Challenge Integrity & Accuracy', () {
    test(
      'Host + 2 Clients achieve 100% identical score, correct, wrong & time parity over JSON wire',
      () async {
        final host = ChallengeGameService.createForTesting()
          ..enableAudioSideEffects = false
          ..endGameGraceDuration = Duration.zero;
        final clientA = ChallengeGameService.createForTesting()
          ..enableAudioSideEffects = false;
        final clientB = ChallengeGameService.createForTesting()
          ..enableAudioSideEffects = false;

        final endpoints = <String, ChallengeGameService>{
          'ep_a': clientA,
          'ep_b': clientB,
        };

        host.sendMessageOverride = (ep, msg) async {
          endpoints[ep]?.handleIncomingMessageForTesting(
            'ep_host',
            _wireRoundTrip(msg),
          );
        };
        host.broadcastMessageOverride = (msg) async {
          final decoded = _wireRoundTrip(msg);
          for (final entry in endpoints.entries) {
            entry.value.handleIncomingMessageForTesting('ep_host', decoded);
          }
        };
        clientA.broadcastMessageOverride = (msg) async {
          host.handleIncomingMessageForTesting('ep_a', _wireRoundTrip(msg));
        };
        clientB.broadcastMessageOverride = (msg) async {
          host.handleIncomingMessageForTesting('ep_b', _wireRoundTrip(msg));
        };
        host.questionsLoaderOverride = (_) async => _sampleQuestions();

        final cfg = ChallengeConfig(
          challengeId: 'CH_HOST_1',
          hostName: 'المضيف',
          hostAvatarIndex: '0',
          type: ChallengeType.bruteForce,
          questionCount: 3,
          speedMode: true,
          maxPlayers: 4,
        );

        await host.initAsHost(
          cfg,
          hostPlayerOverride: MultiplayerPlayer(
            id: 'CH_HOST_1',
            name: 'المضيف',
            avatarIndex: 0,
            isHost: true,
            isReady: true,
          ),
          skipNearbyStart: true,
        );
        await clientA.initAsClient(
          clientPlayerOverride: MultiplayerPlayer(
            id: 'LOCAL_A',
            name: 'الضيف أ',
            avatarIndex: 1,
          ),
          skipNearbyStart: true,
        );
        await clientB.initAsClient(
          clientPlayerOverride: MultiplayerPlayer(
            id: 'LOCAL_B',
            name: 'الضيف ب',
            avatarIndex: 2,
          ),
          skipNearbyStart: true,
        );

        host.handleEndpointConnectedForTesting('ep_a', 'الضيف أ');
        host.handleEndpointConnectedForTesting('ep_b', 'الضيف ب');
        expect(host.players.length, equals(3));
        expect(clientA.players.length, equals(3));
        expect(clientB.players.length, equals(3));

        await host.startGame(startDelay: Duration.zero);
        expect(host.state, equals(ChallengeState.inProgress));
        expect(clientA.state, equals(ChallengeState.inProgress));
        expect(clientB.state, equals(ChallengeState.inProgress));

        // Deterministic answer timings:
        // Host: 3/3 correct @ 2000ms each
        // Client A: 2 correct (Q0 @ 1000ms, Q2 @ 3000ms), 1 wrong (Q1 @ 4000ms)
        // Client B: 1 correct (Q0 @ 5000ms), 2 wrong (Q1 timeout -1 @ 15000ms, Q2 @ 6000ms)
        host.questionElapsedMsOverride = () => 2000;
        for (int i = 0; i < 3; i++) {
          await host.submitAnswer(i);
          host.nextQuestion();
        }

        final aAns = [0, 3, 2];
        final aMs = [1000, 4000, 3000];
        for (int i = 0; i < 3; i++) {
          clientA.questionElapsedMsOverride = () => aMs[i];
          await clientA.submitAnswer(aAns[i]);
          clientA.nextQuestion();
        }

        // Duplicate answer submission for Client A Q0 must be ignored by Host
        host.handleIncomingMessageForTesting(
          'ep_a',
          ChallengeMessage.answerSubmitted('LOCAL_A', 0, 0, 1000),
        );

        final bAns = [0, -1, 0];
        final bMs = [5000, 15000, 6000];
        for (int i = 0; i < 3; i++) {
          clientB.questionElapsedMsOverride = () => bMs[i];
          await clientB.submitAnswer(bAns[i]);
          clientB.nextQuestion();
        }

        expect(host.state, equals(ChallengeState.finished));
        expect(clientA.state, equals(ChallengeState.finished));
        expect(clientB.state, equals(ChallengeState.finished));
        expect(host.hasPendingTimers, isFalse);

        // Verify IDENTICAL stats on Host, Client A, and Client B!
        for (final device in [host, clientA, clientB]) {
          final res = device.result!;
          expect(res.winnerId, equals('CH_HOST_1'));
          expect(res.isDraw, isFalse);

          final pHost = res.players.firstWhere((p) => p.id == 'CH_HOST_1');
          final pA = res.players.firstWhere((p) => p.id == 'LOCAL_A');
          final pB = res.players.firstWhere((p) => p.id == 'LOCAL_B');

          expect(pHost.correctAnswers, equals(3));
          expect(pHost.wrongAnswers, equals(0));
          expect(pHost.totalTimeMs, equals(6000));
          expect(pHost.score, equals(540)); // 3 * (100 * 1.8)

          expect(pA.correctAnswers, equals(2));
          expect(pA.wrongAnswers, equals(1));
          expect(pA.totalTimeMs, equals(8000));
          expect(pA.score, equals(360)); // 190 + 170

          expect(pB.correctAnswers, equals(1));
          expect(pB.wrongAnswers, equals(2));
          expect(pB.totalTimeMs, equals(26000));
          expect(pB.score, equals(150)); // 100 * 1.5
        }

        await host.reset(stopNearby: false);
        await clientA.reset(stopNearby: false);
        await clientB.reset(stopNearby: false);
      },
    );

    test(
      'Endpoint disconnect maps endpointId -> playerId, syncs removal & finishes match cleanly',
      () async {
        final host = ChallengeGameService.createForTesting()
          ..enableAudioSideEffects = false
          ..endGameGraceDuration = Duration.zero;
        final clientA = ChallengeGameService.createForTesting()
          ..enableAudioSideEffects = false;
        final clientB = ChallengeGameService.createForTesting()
          ..enableAudioSideEffects = false;

        final endpoints = <String, ChallengeGameService>{
          'ep_a': clientA,
          'ep_b': clientB,
        };
        host.sendMessageOverride = (ep, msg) async {
          endpoints[ep]?.handleIncomingMessageForTesting(
            'ep_host',
            _wireRoundTrip(msg),
          );
        };
        host.broadcastMessageOverride = (msg) async {
          final decoded = _wireRoundTrip(msg);
          for (final entry in endpoints.entries) {
            entry.value.handleIncomingMessageForTesting('ep_host', decoded);
          }
        };
        clientA.broadcastMessageOverride = (msg) async {
          host.handleIncomingMessageForTesting('ep_a', _wireRoundTrip(msg));
        };
        clientB.broadcastMessageOverride = (msg) async {
          host.handleIncomingMessageForTesting('ep_b', _wireRoundTrip(msg));
        };
        host.questionsLoaderOverride = (_) async => _sampleQuestions().take(1).toList();

        await host.initAsHost(
          ChallengeConfig(
            challengeId: 'CH_HOST_2',
            hostName: 'المضيف',
            hostAvatarIndex: '0',
            type: ChallengeType.bruteForce,
            questionCount: 1,
          ),
          hostPlayerOverride: MultiplayerPlayer(
            id: 'CH_HOST_2',
            name: 'المضيف',
            avatarIndex: 0,
            isHost: true,
          ),
          skipNearbyStart: true,
        );
        await clientA.initAsClient(
          clientPlayerOverride: MultiplayerPlayer(
            id: 'LOCAL_A2',
            name: 'أ',
            avatarIndex: 1,
          ),
          skipNearbyStart: true,
        );
        await clientB.initAsClient(
          clientPlayerOverride: MultiplayerPlayer(
            id: 'LOCAL_B2',
            name: 'ب',
            avatarIndex: 2,
          ),
          skipNearbyStart: true,
        );

        host.handleEndpointConnectedForTesting('ep_a', 'أ');
        host.handleEndpointConnectedForTesting('ep_b', 'ب');
        await host.startGame(startDelay: Duration.zero);

        // Host & Client A finish Q0, Client B never answers and disconnects!
        host.questionElapsedMsOverride = () => 1000;
        await host.submitAnswer(0);
        host.nextQuestion();

        clientA.questionElapsedMsOverride = () => 3000;
        await clientA.submitAnswer(0);
        clientA.nextQuestion();
        expect(host.state, equals(ChallengeState.inProgress));

        // Client B drops by endpointId ('ep_b'), NOT 'LOCAL_B2'
        endpoints.remove('ep_b');
        host.handleEndpointDisconnectedForTesting('ep_b');

        expect(host.players.any((p) => p.id == 'LOCAL_B2'), isFalse);
        expect(clientA.players.any((p) => p.id == 'LOCAL_B2'), isFalse);
        expect(host.state, equals(ChallengeState.finished));
        expect(clientA.state, equals(ChallengeState.finished));
        expect(host.hasPendingTimers, isFalse);

        await host.reset(stopNearby: false);
        await clientA.reset(stopNearby: false);
        await clientB.reset(stopNearby: false);
      },
    );

    test(
      'BruteForce offline loader pulls from all 6 real bundled categories',
      () async {
        final svc = ChallengeGameService.createForTesting();
        final qs = await svc.loadRandomOfflineQuestions(600);
        final cats = qs.map((q) => q.categoryId).toSet();
        expect(cats, containsAll(ChallengeGameService.allOfflineCategories));
        expect(qs.length, greaterThanOrEqualTo(600));
      },
    );

    test(
      'Legacy v1.5.1 gameEnd payload without playerStats decodes safely without error',
      () async {
        final client = ChallengeGameService.createForTesting()
          ..enableAudioSideEffects = false;
        client.broadcastMessageOverride = (_) async {};
        await client.initAsClient(
          clientPlayerOverride: MultiplayerPlayer(
            id: 'LOCAL_LEGACY',
            name: 'لاعب',
            avatarIndex: 0,
          ),
          skipNearbyStart: true,
        );
        client.handleIncomingMessageForTesting(
          'ep_host',
          ChallengeMessage.playersSync('CH_OLD', [
            MultiplayerPlayer(
              id: 'CH_OLD',
              name: 'مضيف قديم',
              avatarIndex: 1,
              isHost: true,
            ).toJson(),
          ]),
        );
        client.handleIncomingMessageForTesting(
          'ep_host',
          ChallengeMessage.gameStart(
            'CH_OLD',
            _sampleQuestions().map((q) => q.toJson()).toList(),
          ),
        );

        final legacyEnd = ChallengeMessage(
          type: MessageType.gameEnd,
          senderId: 'CH_OLD',
          data: {
            'finalScores': {'CH_OLD': 420, 'LOCAL_LEGACY': 180},
            'winnerId': 'CH_OLD',
          },
        );
        client.handleIncomingMessageForTesting('ep_host', _wireRoundTrip(legacyEnd));

        expect(client.state, equals(ChallengeState.finished));
        expect(client.result?.winnerId, equals('CH_OLD'));
        expect(
          client.result?.players.firstWhere((p) => p.id == 'CH_OLD').score,
          equals(420),
        );
        await client.reset(stopNearby: false);
      },
    );

    testWidgets(
      'ResultCard renders accurate synced correct/wrong/time stats at 360dp',
      (tester) async {
        final winner = MultiplayerPlayer(
          id: 'CH_HOST_1',
          name: 'الفارس المضيف',
          avatarIndex: 0,
          score: 540,
          correctAnswers: 3,
          wrongAnswers: 2,
          totalTimeMs: 12400,
        );
        await tester.pumpWidget(
          _wrap360(
            ResultCard(
              player: winner,
              rank: 1,
              totalQuestions: 5,
              isWinner: true,
            ),
          ),
        );
        await tester.pump();
        expect(find.text('540 نقطة'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('12.4s'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('M51 Chat Realtime Hardening (Blocked Filter, Admin Delete & Resume)', () {
    test(
      'ChatService filters blocked senders on Realtime & catches up cleanly on resume',
      () async {
        int fetchCalls = 0;
        ChatService.instance.messagesFetcherOverride = ({
          required String channel,
          int limit = 40,
        }) async {
          fetchCalls++;
          return [
            {
              'id': 'm1',
              'user_id': 'u_good',
              'display_name': 'خالد',
              'content': 'السلام عليكم',
              'channel': channel,
              'created_at': DateTime.now().toUtc().toIso8601String(),
            },
            if (fetchCalls >= 2)
              {
                'id': 'm2',
                'user_id': 'u_good',
                'display_name': 'خالد',
                'content': 'رسالة وصلت أثناء الخلفية',
                'channel': channel,
                'created_at': DateTime.now().toUtc().toIso8601String(),
              },
          ];
        };

        await ChatService.instance.openChannel('global');
        ChatService.instance.setBlockedUserIdsForTesting(['u_blocked']);

        // Blocked user live message must be ignored
        final acceptedBlocked = ChatService.instance.handleIncomingRealtimeRecord({
          'id': 'm_bad',
          'user_id': 'u_blocked',
          'display_name': 'محظور',
          'content': 'مزعج',
          'channel': 'global',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        expect(acceptedBlocked, isFalse);
        expect(ChatService.instance.messages.any((m) => m.id == 'm_bad'), isFalse);

        // Allowed user live message appears immediately
        final acceptedGood = ChatService.instance.handleIncomingRealtimeRecord({
          'id': 'm_live',
          'user_id': 'u_friend',
          'display_name': 'سعد',
          'content': 'أهلاً بكم!',
          'channel': 'global',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        expect(acceptedGood, isTrue);
        expect(ChatService.instance.messages.any((m) => m.id == 'm_live'), isTrue);

        // Pause & Resume catches up missed message silently
        await ChatService.instance.pauseRealtime();
        await ChatService.instance.refreshOnResume();
        expect(fetchCalls, equals(2));
        expect(ChatService.instance.messages.any((m) => m.id == 'm2'), isTrue);

        await ChatService.instance.closeChannel();
        expect(ChatService.instance.hasPendingReconnectTimer, isFalse);
      },
    );

    test(
      'FriendsAndDmService delivers live INSERT, removes admin-deleted UPDATE & catches up on resume',
      () async {
        int threadCalls = 0;
        FriendsAndDmService.instance.currentUserIdOverride = 'u_me';
        FriendsAndDmService.instance.isAuthenticatedOverride = true;
        FriendsAndDmService.instance.threadFetcherOverride = (otherId) async {
          threadCalls++;
          return {
            'conversation_key': 'u_me_u_peer',
            'is_friend': true,
            'is_blocked': false,
            'is_frozen': false,
            'can_send_free_text': true,
            'messages': [
              {
                'id': 'pm_1',
                'conversation_key': 'u_me_u_peer',
                'sender_id': 'u_peer',
                'receiver_id': 'u_me',
                'content': 'مرحباً يا أخي',
                'created_at': DateTime.now().toUtc().toIso8601String(),
              },
              if (threadCalls >= 2)
                {
                  'id': 'pm_resume',
                  'conversation_key': 'u_me_u_peer',
                  'sender_id': 'u_peer',
                  'receiver_id': 'u_me',
                  'content': 'رسالة أثناء الخلفية',
                  'created_at': DateTime.now().toUtc().toIso8601String(),
                },
            ],
          };
        };

        await FriendsAndDmService.instance.openConversation('u_peer');
        expect(FriendsAndDmService.instance.activeMessages.length, equals(1));

        // Live INSERT arrives immediately
        FriendsAndDmService.instance.handleIncomingRealtimeRecord({
          'id': 'pm_live',
          'conversation_key': 'u_me_u_peer',
          'sender_id': 'u_peer',
          'receiver_id': 'u_me',
          'content': 'وصول لحظي فوري!',
          'is_deleted_by_admin': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        expect(
          FriendsAndDmService.instance.activeMessages.any((m) => m.id == 'pm_live'),
          isTrue,
        );

        // Live Admin Soft-Delete UPDATE removes message instantly
        FriendsAndDmService.instance.handleIncomingRealtimeRecord(
          {
            'id': 'pm_live',
            'conversation_key': 'u_me_u_peer',
            'sender_id': 'u_peer',
            'receiver_id': 'u_me',
            'content': '[تم حذف الرسالة من الإدارة]',
            'is_deleted_by_admin': true,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          },
          isUpdate: true,
        );
        expect(
          FriendsAndDmService.instance.activeMessages.any((m) => m.id == 'pm_live'),
          isFalse,
        );

        // Pause & Resume catches up missed messages
        await FriendsAndDmService.instance.pauseRealtime();
        await FriendsAndDmService.instance.refreshActiveConversationOnResume();
        expect(threadCalls, equals(2));
        expect(
          FriendsAndDmService.instance.activeMessages.any((m) => m.id == 'pm_resume'),
          isTrue,
        );

        await FriendsAndDmService.instance.closeConversation();
        expect(FriendsAndDmService.instance.hasPendingReconnectTimer, isFalse);
      },
    );
  });
}

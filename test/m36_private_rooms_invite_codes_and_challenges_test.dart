import 'dart:async';

import 'package:ahfad_alsahaba/core/invite_code_normalizer.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/models/app_control_models.dart';
import 'package:ahfad_alsahaba/data/services/app_control_service.dart';
import 'package:ahfad_alsahaba/data/services/live_tournament_service.dart';
import 'package:ahfad_alsahaba/data/services/multiplayer/private_room_service.dart';
import 'package:ahfad_alsahaba/data/services/multiplayer_service.dart';
import 'package:ahfad_alsahaba/ui/screens/live_arena/student_participant_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/challenge_menu_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/private_room_hub_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/private_room_lobby_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/widgets/pin_code_boxes_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  tearDown(() {
    final control = AppControlService.instance;
    control.isAdminNotifier.value = false;
    control.featureFlagsNotifier.value = const AppFeatureFlags();
    control.playerPermissionsNotifier.value = const PlayerPermissions();
    LiveTournamentService.instance.resetForTesting();
  });

  group('M36 InviteCodeNormalizer & Formatter', () {
    test('converts Arabic-Indic & Persian digits and extracts PINs from WhatsApp share text', () {
      expect(
        InviteCodeNormalizer.toWesternDigits('٠١٢٣٤٥٦٧٨٩ - ۰۱۲۳۴۵۶۷۸۹'),
        '0123456789 - 0123456789',
      );
      expect(
        InviteCodeNormalizer.extractNumericPin('٨٤٢ - ١٩٠', length: 6),
        '842190',
      );
      expect(
        InviteCodeNormalizer.extractNumericPin(
          'أتحداك في مسابقة «معركة أحفاد الصحابة» 2026! ⚔️\nكود الغرفة الخاص بي هو: ٨٤٢١٩٠\nافتح التطبيق الآن!',
          length: 6,
        ),
        '842190',
      );
      expect(
        InviteCodeNormalizer.extractNumericPin(
          'انضم للبطولة الآن! رمز الانضمام (PIN): ٥٤٣٢١',
          length: 5,
        ),
        '54321',
      );
      expect(
        InviteCodeNormalizer.normalizePlayerCode('  sah - ١٢٣٤ '),
        'SAH-1234',
      );
    });

    test('NumericPinInputFormatter converts Arabic digits live and extracts pasted invites', () {
      const formatter = NumericPinInputFormatter(maxLength: 6);
      final typed = formatter.formatEditUpdate(
        const TextEditingValue(text: '84'),
        const TextEditingValue(text: '84٢١'),
      );
      expect(typed.text, '8421');

      final pasted = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: 'كود الغرفة الخاص بي هو: ٩٠١ - ٢٣٤ شارك الآن',
        ),
      );
      expect(pasted.text, '901234');
    });
  });

  group('M36 Private Rooms RTL BiDi, Input Order & Arabic Errors', () {
    testWidgets('PinCodeDisplayCard forces LTR inside Arabic RTL so code never reverses', (tester) async {
      await tester.pumpWidget(
        _wrapRtl360(
          Scaffold(
            body: PinCodeDisplayCard(
              formattedCode: '842 - 190',
              onCopyCode: () {},
              onShareWhatsApp: () {},
            ),
          ),
        ),
      );

      final codeText = tester.widget<Text>(find.text('842 - 190'));
      expect(codeText.textDirection, TextDirection.ltr);
    });

    testWidgets('PinCodeInputBoxes lays out boxes 0..5 strictly left-to-right in RTL and accepts Arabic digits', (tester) async {
      final ctrl = TextEditingController();
      final focus = FocusNode();
      addTearDown(() {
        ctrl.dispose();
        focus.dispose();
      });

      await tester.pumpWidget(
        _wrapRtl360(
          Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Padding(
                padding: const EdgeInsets.all(16),
                child: PinCodeInputBoxes(
                  controller: ctrl,
                  focusNode: focus,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          ),
        ),
      );

      final row = tester.widget<Row>(find.byKey(const Key('private_room_pin_boxes_row')));
      expect(row.textDirection, TextDirection.ltr);

      final box0Left = tester.getTopLeft(find.byKey(const Key('private_room_pin_box_0'))).dx;
      final box2Left = tester.getTopLeft(find.byKey(const Key('private_room_pin_box_2'))).dx;
      final box3Left = tester.getTopLeft(find.byKey(const Key('private_room_pin_box_3'))).dx;
      final box5Left = tester.getTopLeft(find.byKey(const Key('private_room_pin_box_5'))).dx;
      expect(box0Left, lessThan(box2Left));
      expect(box2Left, lessThan(box3Left));
      expect(box3Left, lessThan(box5Left));

      await tester.enterText(
        find.byKey(const Key('private_room_pin_hidden_field')),
        '٨٤٢١٩٠',
      );
      await tester.pump();

      expect(ctrl.text, '842190');
      expect(
        find.descendant(
          of: find.byKey(const Key('private_room_pin_box_0')),
          matching: find.text('8'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('private_room_pin_box_5')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('PrivateRoomHubScreen normalizes Arabic PIN on join and respects per-player overrides', (tester) async {
      String? joinedCode;
      await tester.pumpWidget(
        _wrapRtl360(
          PrivateRoomHubScreen(
            initialRoomCode: '٨٤٢ - ١٩٠',
            joinRoomOverride: (code) async {
              joinedCode = code;
              return PrivateRoomResult(error: 'اختبار نجاح التطبيع');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('دخول المعركة الآن ⚔️'));
      await tester.pumpAndSettle();
      expect(joinedCode, '842190');

      // Per-player tri-state override disables private_rooms even when global flag is ON
      AppControlService.instance.featureFlagsNotifier.value =
          const AppFeatureFlags(privateRooms: true);
      AppControlService.instance.playerPermissionsNotifier.value =
          const PlayerPermissions(featureOverrides: {'private_rooms': false});
      await tester.pumpAndSettle();
      expect(find.text('غرف التحدي الخاصة مغلقة مؤقتاً'), findsOneWidget);
    });

    test('PrivateRoomService returns clear Arabic message when unauthenticated', () async {
      final service = PrivateRoomService(
        clientGetter: () => SupabaseClient('https://example.invalid', 'anon'),
        currentUserIdGetter: () => null,
      );
      final createRes = await service.createPrivateRoom();
      final joinRes = await service.joinPrivateRoom('842190');
      expect(createRes.success, isFalse);
      expect(createRes.error, contains('Google'));
      expect(joinRes.success, isFalse);
      expect(joinRes.error, contains('Google'));
    });

    testWidgets('PrivateRoomLobbyScreen detects guest join via Polling fallback when Realtime stream is silent', (tester) async {
      int pollCalls = 0;
      final room = PrivateRoomResult(
        success: true,
        matchId: 'match_poll_1',
        roomCode: '842190',
        expiresAt: DateTime.now().add(const Duration(minutes: 3)),
        seed: 777,
        questionIds: const ['quran:1:0'],
      );

      await tester.pumpWidget(
        _wrapRtl360(
          PrivateRoomLobbyScreen(
            roomResult: room,
            roomStream: const Stream<Map<String, dynamic>>.empty(),
            pollMatchDataOverride: (matchId) async {
              pollCalls++;
              return {
                'id': matchId,
                'status': 'matched',
                'player2_id': 'guest_user_42',
                'seed': 777,
                'question_ids': ['quran:1:0'],
              };
            },
            fetchOpponentOverride: (_) async => {
              'display_name': 'طارق بن زياد',
              'avatar_index': 2,
              'equipped_frame': 'frame_gold',
            },
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 2100));
      await tester.pump();
      expect(pollCalls, greaterThanOrEqualTo(1));
      expect(find.text('طارق بن زياد'), findsOneWidget);
      expect(find.text('⚔️ انضم للنزال!'), findsOneWidget);

      // Unmount cleanly before launch timer fires to verify zero leaked timers
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('M36 Live Arena Arabic PIN & Challenge Menu Parity', () {
    testWidgets('StudentParticipantScreen normalizes Arabic-Indic 5-digit PIN with LTR input', (tester) async {
      String? sentPin;
      LiveTournamentService.instance.isAuthenticatedOverride = true;
      LiveTournamentService.instance.rpcOverride = (rpc, params) async {
        if (rpc == 'join_live_quiz_session') {
          sentPin = params['p_pin_code']?.toString();
          return {
            'session': {
              'id': 'arena_1',
              'pin_code': sentPin ?? '54321',
              'title': 'بطولة اختبارية',
              'category_id': 'quran',
              'host_id': 'host_1',
              'status': 'waiting',
              'current_question_index': 0,
              'question_ids': ['quran:1:0'],
              'participants_count': 1,
            },
            'participants': const [],
          };
        }
        return {};
      };

      await tester.pumpWidget(_wrapRtl360(const StudentParticipantScreen()));
      await tester.pumpAndSettle();

      final inputFinder = find.byKey(const Key('student_arena_pin_input'));
      final tf = tester.widget<TextField>(inputFinder);
      expect(tf.textDirection, TextDirection.ltr);

      await tester.enterText(inputFinder, '٥٤٣٢١');
      await tester.pump();
      await tester.tap(find.byKey(const Key('student_join_arena_btn')));
      await tester.pumpAndSettle();

      expect(sentPin, '54321');
      expect(find.text('بطولة اختبارية'), findsOneWidget);
    });

    testWidgets('ChallengeMenuScreen renders all challenge modes cleanly on 360dp RTL', (tester) async {
      await tester.pumpWidget(_wrapRtl360(const ChallengeMenuScreen()));
      await tester.pumpAndSettle();

      expect(find.text('غرف التحدي الخاصة 🏰'), findsOneWidget);
      expect(find.text('الميدان السريع المباشر ⚔️'), findsOneWidget);
      expect(find.text('تحدي البلوتوث المحلي 📡'), findsOneWidget);
      expect(find.text('التحدي اليومي المتجدد 🌟'), findsOneWidget);
      expect(find.text('ديوان الأحفاد 💬'), findsOneWidget);
      expect(find.text('الكتائب والبطولات الحية 🛡️'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

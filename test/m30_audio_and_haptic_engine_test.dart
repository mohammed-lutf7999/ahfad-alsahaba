import 'dart:io';

import 'package:ahfad_alsahaba/core/app_theme.dart';
import 'package:ahfad_alsahaba/core/haptic_service.dart';
import 'package:ahfad_alsahaba/core/sound_service.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/models/store_item_model.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/widgets/game_match_result_dialog.dart';
import 'package:ahfad_alsahaba/ui/widgets/historical_insight_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SharedPrefsService.init();
    HapticService.instance.resetForTesting();
  });

  tearDown(() {
    HapticService.instance.resetForTesting();
  });

  group('HapticService — Strict Preference Gate & Native Waveform Contract', () {
    test('emits ZERO native or fallback haptic calls when vibration is disabled', () async {
      await SharedPrefsService.setVibrationEnabled(false);
      expect(SharedPrefsService.getVibrationEnabled(), isFalse);

      var nativeCalls = 0;
      var fallbackCalls = 0;
      HapticService.instance.nativeInvokerOverride = (method, args) async {
        nativeCalls++;
        return true;
      };
      HapticService.instance.fallbackInvokerOverride = (pattern) async {
        fallbackCalls++;
      };

      await HapticService.instance.tap();
      await HapticService.instance.correct();
      await HapticService.instance.wrong();
      await HapticService.instance.shieldBreak();
      await HapticService.instance.heartbeat();
      await HapticService.instance.chestOpen();
      await HapticService.instance.victoryPulse();
      await HapticService.instance.defeatPulse();

      expect(nativeCalls, 0);
      expect(fallbackCalls, 0);
      expect(HapticService.instance.dispatchedCount, 0);
      expect(HapticService.instance.dispatchedPatterns, isEmpty);
    });

    test('dispatches valid native Android waveforms for all 8 patterns when enabled', () async {
      await SharedPrefsService.setVibrationEnabled(true);
      expect(SharedPrefsService.getVibrationEnabled(), isTrue);

      final captured = <({String method, Map<String, dynamic>? args})>[];
      var fallbackCalls = 0;
      HapticService.instance.nativeInvokerOverride = (method, args) async {
        captured.add((method: method, args: args));
        return true;
      };
      HapticService.instance.fallbackInvokerOverride = (pattern) async {
        fallbackCalls++;
      };

      await HapticService.instance.tap();
      await HapticService.instance.correct();
      await HapticService.instance.wrong();
      await HapticService.instance.shieldBreak();
      await HapticService.instance.heartbeat();
      await HapticService.instance.chestOpen();
      await HapticService.instance.victoryPulse();
      await HapticService.instance.defeatPulse();

      expect(fallbackCalls, 0);
      expect(captured.length, 8);
      expect(HapticService.instance.dispatchedCount, 8);
      expect(
        HapticService.instance.dispatchedPatterns,
        equals([
          'tap',
          'correct',
          'wrong',
          'shieldBreak',
          'heartbeat',
          'chestOpen',
          'victoryPulse',
          'defeatPulse',
        ]),
      );

      for (final call in captured) {
        expect(call.method, 'vibrate');
        final timings = (call.args?['timings'] as List).cast<int>();
        final amplitudes = (call.args?['amplitudes'] as List).cast<int>();
        expect(timings, isNotEmpty);
        expect(amplitudes.length, timings.length);
        for (final amp in amplitudes) {
          expect(amp, inInclusiveRange(0, 255));
        }
        // Multi-pulse waveforms start with (0ms delay, 0 amplitude) so Android
        // 2-arg and 3-arg VibrationEffect.createWaveform behave identically.
        if (timings.length > 1) {
          expect(timings.first, 0);
          expect(amplitudes.first, 0);
        } else {
          expect(timings.first, greaterThan(0));
          expect(amplitudes.first, greaterThan(0));
        }
      }
    });

    test('falls back safely when native channel throws or returns false', () async {
      await SharedPrefsService.setVibrationEnabled(true);
      final fallbacks = <String>[];
      HapticService.instance.fallbackInvokerOverride = (pattern) async {
        fallbacks.add(pattern);
      };

      HapticService.instance.nativeInvokerOverride = (method, args) async {
        throw PlatformException(code: 'UNAVAILABLE', message: 'No vibrator');
      };
      await HapticService.instance.shieldBreak();

      HapticService.instance.nativeInvokerOverride = (method, args) async => false;
      await HapticService.instance.chestOpen();

      expect(fallbacks, equals(['shieldBreak', 'chestOpen']));
    });

    test('MainActivity.kt & AndroidManifest.xml wire native VibratorManager safely', () {
      final mainActivity = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/MainActivity.kt',
      ).readAsStringSync();
      expect(mainActivity, contains(HapticService.channelName));
      expect(mainActivity, contains('VibratorManager'));
      expect(mainActivity, contains('Build.VERSION_CODES.S'));
      expect(mainActivity, contains('Build.VERSION_CODES.O'));
      expect(mainActivity, contains('VibrationEffect'));
      expect(mainActivity, contains('hasVibrator()'));
      expect(mainActivity, contains('hasAmplitudeControl()'));

      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(manifest, contains('android.permission.VIBRATE'));
    });

    test('no UI or service code bypasses HapticService with direct HapticFeedback calls', () {
      final libDir = Directory('lib');
      final offenders = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized.endsWith('lib/core/haptic_service.dart')) continue;
        if (entity.readAsStringSync().contains('HapticFeedback.')) {
          offenders.add(normalized);
        }
      }
      expect(offenders, isEmpty, reason: 'All haptics must route via HapticService');
    });
  });

  group('Audio Assets — Presence, Pure MP3/WAV Containers & Size Budget', () {
    test('pubspec.yaml bundles assets/audio/ and all 21 SoundService assets exist with valid headers', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('assets/audio/'));
      expect(SoundService.allSoundAssets.length, 21);

      for (final asset in SoundService.allSoundAssets) {
        final file = File('assets/$asset');
        expect(file.existsSync(), isTrue, reason: 'Missing audio asset: assets/$asset');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, greaterThan(500), reason: 'Audio file too small: $asset');

        final headerAscii = String.fromCharCodes(bytes.take(12));
        if (asset.endsWith('.mp3')) {
          expect(
            headerAscii.contains('ftyp'),
            isFalse,
            reason: 'Mislabeled MP4/AAC container found in $asset',
          );
          expect(
            headerAscii.startsWith('RIFF'),
            isFalse,
            reason: 'Mislabeled WAV container found in $asset',
          );
          final isId3 = bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33;
          final isMpegSync = bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0;
          expect(
            isId3 || isMpegSync,
            isTrue,
            reason: 'Invalid MP3 header in $asset',
          );
        } else if (asset.endsWith('.wav')) {
          expect(headerAscii.startsWith('RIFF'), isTrue, reason: 'Invalid WAV RIFF in $asset');
          expect(headerAscii.contains('WAVE'), isTrue, reason: 'Invalid WAV WAVE in $asset');
        }
      }
    });

    test('4 new Conquest natural SFX stay strictly under 80 KB combined', () {
      const newConquestAssets = [
        SoundService.chestOpenSound,
        SoundService.shieldBreakSound,
        SoundService.papyrusFlipSound,
        SoundService.chapterUnlockSound,
      ];
      var totalBytes = 0;
      for (final asset in newConquestAssets) {
        final file = File('assets/$asset');
        expect(file.existsSync(), isTrue);
        totalBytes += file.lengthSync();
      }
      expect(
        totalBytes,
        lessThan(80 * 1024),
        reason: '4 new Conquest SFX totaled ${(totalBytes / 1024).toStringAsFixed(1)} KB (>= 80 KB)',
      );
    });

    test('SoundService.playDefeat honors mute setting and counts cleanly without throwing', () async {
      SoundService().defeatPlayCount = 0;
      await SharedPrefsService.setSoundEnabled(false);
      await SoundService().playDefeat();
      expect(SoundService().defeatPlayCount, 0);

      await SharedPrefsService.setSoundEnabled(true);
      await SoundService().playDefeat();
      expect(SoundService().defeatPlayCount, 1);
    });
  });

  group('Opaque Modal & Force-Dark Protection Across Devices', () {
    test('AppCustomTheme.fromStoreItem forces opaque alpha=1.0 even on translucent CMS hex', () {
      const translucentThemeItem = StoreItemModel(
        id: 'theme_cms_test',
        category: StoreItemCategory.theme,
        title: 'ثيم اختباري',
        description: 'وصف',
        assetKey: 'cms_test',
        icon: Icons.palette_rounded,
        previewColor: Color(0xFFF3C644),
        metadata: {
          'deepBackground': '#40101218',
          'surfaceCard': '#5524143D',
          'sovereignAccent': '#F3C644',
        },
      );
      final parsed = AppCustomTheme.fromStoreItem(translucentThemeItem);
      expect(parsed.deepBackground.a, closeTo(1.0, 0.001));
      expect(parsed.surfaceCard.a, closeTo(1.0, 0.001));
    });

    test('AppTheme dialog & bottomSheet themes disable M3 surfaceTint and set opaque dark barriers', () {
      for (final ct in AppCustomTheme.allThemes) {
        final theme = AppTheme.getThemeFor(ct);
        expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);
        expect(theme.dialogTheme.barrierColor?.a ?? 0, greaterThanOrEqualTo(0.84));
        expect(theme.bottomSheetTheme.surfaceTintColor, Colors.transparent);
        expect(theme.bottomSheetTheme.modalBarrierColor?.a ?? 0, greaterThanOrEqualTo(0.84));
      }
    });

    test('Android API 29+ styles disable OS Force Dark to prevent modal transparency overrides', () {
      for (final path in [
        'android/app/src/main/res/values-v29/styles.xml',
        'android/app/src/main/res/values-v30/styles.xml',
        'android/app/src/main/res/values-v31/styles.xml',
        'android/app/src/main/res/values-night-v31/styles.xml',
      ]) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        final xml = file.readAsStringSync();
        expect(
          xml,
          contains('<item name="android:forceDarkAllowed">false</item>'),
          reason: '$path must disable Android Force Dark',
        );
      }
    });

    testWidgets('HistoricalInsightSheet and GameMatchResultDialog render 100% opaque surfaces', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getThemeFor(AppCustomTheme.andalusianGold),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  ElevatedButton(
                    key: const ValueKey('open_wise_teacher'),
                    onPressed: () => HistoricalInsightSheet.show(
                      context,
                      question: Question(
                        id: 'q_test',
                        categoryId: 'quran',
                        levelNumber: 1,
                        questionText: 'سؤال اختباري؟',
                        options: const ['أ', 'ب', 'ج', 'د'],
                        correctAnswerIndex: 0,
                        explanation: 'شرح تاريخي واضح ومختصر.',
                      ),
                    ),
                    child: const Text('Wise'),
                  ),
                  ElevatedButton(
                    key: const ValueKey('open_match_result'),
                    onPressed: () => GameMatchResultDialog.show(
                      context,
                      isWinner: false,
                      isDraw: false,
                      effectiveDelta: -12,
                      myScore: 40,
                      opponentScore: 80,
                      opponentName: 'فارس',
                      isBot: true,
                      onDismiss: () {},
                    ),
                    child: const Text('Result'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. Wise Teacher BottomSheet
      await tester.tap(find.byKey(const ValueKey('open_wise_teacher')));
      await tester.pumpAndSettle();
      final sheetMaterial = tester.widget<Material>(
        find.descendant(
          of: find.byType(HistoricalInsightSheet),
          matching: find.byType(Material),
        ).first,
      );
      expect(sheetMaterial.color?.a, closeTo(1.0, 0.001));
      expect(sheetMaterial.surfaceTintColor, Colors.transparent);
      await tester.tap(find.text('فهمت، متابعة'));
      await tester.pumpAndSettle();

      // 2. Online Match Result AlertDialog
      await tester.tap(find.byKey(const ValueKey('open_match_result')));
      await tester.pumpAndSettle();
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.backgroundColor?.a, closeTo(1.0, 0.001));
      expect(dialog.surfaceTintColor, Colors.transparent);
    });
  });
}

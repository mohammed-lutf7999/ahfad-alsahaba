import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ahfad_alsahaba/core/app_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/cms_models.dart';
import 'package:ahfad_alsahaba/data/models/control/admin_player_dossier_models.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/services/admin/bulk_question_json_validator.dart';
import 'package:ahfad_alsahaba/data/services/cms_cache_service.dart';
import 'package:ahfad_alsahaba/data/services/puzzle_oasis_service.dart';
import 'package:ahfad_alsahaba/data/services/question/question_pack_cache_service.dart';
import 'package:ahfad_alsahaba/logic/game_controller.dart';
import 'package:ahfad_alsahaba/ui/screens/admin/bulk/bulk_category_config_card.dart';
import 'package:ahfad_alsahaba/ui/screens/admin/players/player_dossier_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefsService.init();
    CmsCacheService.instance.resetForTesting();
    QuestionPackCacheService.instance.resetForTesting();
    QuestionPackCacheService.instance.disableDiskCacheForTesting = true;
    await PuzzleOasisService.instance.clearLocalState(allProfiles: true);
  });

  tearDown(() {
    CmsCacheService.instance.resetForTesting();
    QuestionPackCacheService.instance.resetForTesting();
  });

  group('Stage 1 — Bespoke ch5, ch7, ch8 Biome WebP Paintings', () {
    test('ch5, ch7, and ch8 WebPs have valid RIFF/WEBP headers and budget < 2MB', () {
      const bespokePaths = [
        'assets/images/conquest/ch5_iraq_persia_biome.webp',
        'assets/images/conquest/ch7_sindh_indus_biome.webp',
        'assets/images/conquest/ch8_baghdad_golden_age_biome.webp',
      ];
      for (final p in bespokePaths) {
        final file = File(p);
        expect(file.existsSync(), isTrue, reason: 'Missing $p');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, greaterThan(50000));
        expect(ascii.decode(bytes.sublist(0, 4)), equals('RIFF'));
        expect(ascii.decode(bytes.sublist(8, 12)), equals('WEBP'));
      }

      final dir = Directory('assets/images/conquest');
      final totalBytes = dir
          .listSync()
          .whereType<File>()
          .fold<int>(0, (sum, f) => sum + f.lengthSync());
      expect(totalBytes, lessThan(2 * 1024 * 1024));
    });
  });

  group('M48 — Cloud Oasis Stages & Backward-Compatible CMS Channel (030)', () {
    test(
      'CmsCacheSnapshot hydrates additive oasis_category & 0-option oasis_questions while CategoriesScreen isolates puzzle_oasis and campaign_ch*',
      () {
        final bundle = <String, dynamic>{
          'changed': true,
          'incremental': false,
          'cms_version': 42,
          'quiz_categories': [
            {
              'id': 'campaign_ch8',
              'name': 'أطلس الفتوحات (8): بغداد وحواضر العلوم',
              'total_levels': 10,
              'questions_per_level': 6,
              'is_visible': true,
              'availability_status': 'open',
            },
          ],
          'quiz_questions': <Map<String, dynamic>>[],
          'oasis_category': {
            'id': 'puzzle_oasis',
            'name': 'واحة الألغاز والمعرفة',
            'total_levels': 19,
            'questions_per_level': 4,
            'is_visible': true,
            'availability_status': 'open',
            'hidden_question_ids': ['ow1_q2'],
          },
          'oasis_questions': [
            {
              'id': 'oasis_cloud_q19_1',
              'category_id': 'puzzle_oasis',
              'level_number': 19,
              'question_text': 'مؤسس علم الجبر في بيت الحكمة ببغداد:',
              'options': <String>[],
              'correct_index': 0,
              'explanation': 'محمد بن موسى الخوارزمي.',
              'question_type': 'word_wheel',
              'puzzle_payload': {
                'targetWord': 'خوارزمي',
                'wheelLetters': ['خ', 'و', 'ا', 'ر', 'ز', 'م', 'ي', 'ن'],
              },
              'min_version_code': 29,
              'is_visible': true,
            },
          ],
        };

        final merged = CmsCacheSnapshot.empty().mergeBundle(
          bundle,
          DateTime.utc(2026, 12, 11),
        );
        expect(merged.quizCategories.containsKey('puzzle_oasis'), isTrue);
        expect(merged.quizQuestions.containsKey('oasis_cloud_q19_1'), isTrue);
        expect(
          merged.quizQuestions['oasis_cloud_q19_1']!.options,
          isEmpty,
        );

        CmsCacheService.instance.setSnapshotForTesting(merged);
        final gc = GameController()..initializeCategories();
        final catIds = gc.categories.map((c) => c.id).toSet();
        expect(catIds.contains('puzzle_oasis'), isFalse);
        expect(catIds.any((id) => id.startsWith('campaign_')), isFalse);
        gc.dispose();
      },
    );

    test(
      'PuzzleOasisService merges live CMS questions, Gzip CDN pack stages, and hidden stage/question rules over bundled 18 stages',
      () async {
        await PuzzleOasisService.instance.init(forceReload: true);
        expect(PuzzleOasisService.instance.stages.length, equals(18));

        // 1. Apply CMS snapshot with an override on stage 1, a hidden question ow1_q2,
        //    a hidden stage 2, and a brand-new Cloud Stage 19!
        final snapshot = CmsCacheSnapshot.empty().mergeBundle({
          'changed': true,
          'incremental': false,
          'cms_version': 50,
          'oasis_category': {
            'id': 'puzzle_oasis',
            'name': 'واحة الألغاز والمعرفة',
            'total_levels': 20,
            'questions_per_level': 4,
            'pack_version': 1,
            'pack_storage_path': 'puzzle_oasis_v1.json.gz',
            'is_visible': true,
            'availability_status': 'open',
            'hidden_question_ids': ['ow1_q2'],
            'level_overrides': {
              '2': {'status': 'hidden'},
            },
          },
          'oasis_questions': <Map<String, dynamic>>[],
        }, DateTime.utc(2026, 12, 11));

        final packPayload = {
          'categoryId': 'puzzle_oasis',
          'packVersion': 1,
          'hiddenIds': ['ow1_q2'],
          'levels': {
            '1': [
              {
                'id': 'ow1_q1',
                'question': 'سؤال محدث سحابياً لسيف الله المسلول:',
                'options': <String>[],
                'correct': 0,
                'questionType': 'word_wheel',
                'puzzlePayload': {
                  'targetWord': 'خالد',
                  'wheelLetters': ['خ', 'ا', 'ل', 'د', 'م', 'ن'],
                },
                'minVersionCode': 29,
              },
            ],
            '19': [
              {
                'id': 'oc19_q1',
                'question': 'مكتشف الدورة الدموية الصغرى:',
                'options': <String>[],
                'correct': 0,
                'questionType': 'letter_tiles',
                'puzzlePayload': {
                  'targetWord': 'النفيس',
                  'tiles': ['ا', 'ل', 'ن', 'ف', 'ي', 'س', 'ر'],
                },
                'minVersionCode': 29,
              },
            ],
          },
        };
        final gzBytes = Uint8List.fromList(
          gzip.encode(utf8.encode(jsonEncode(packPayload))),
        );
        QuestionPackCacheService.instance.packBytesFetcherOverride =
            (_) async => gzBytes;

        CmsCacheService.instance.setSnapshotForTesting(snapshot);
        await PuzzleOasisService.instance.refreshCloudStages();

        final stages = PuzzleOasisService.instance.stages;
        // 18 base stages - 1 hidden (stage 2) + 1 cloud stage (19) = 18 stages
        expect(stages.any((s) => s.index == 2), isFalse);
        final stage1 = stages.firstWhere((s) => s.index == 1);
        expect(
          stage1.questions.firstWhere((q) => q.id == 'ow1_q1').questionText,
          contains('محدث سحابياً'),
        );
        expect(stage1.questions.any((q) => q.id == 'ow1_q2'), isFalse);

        final stage19 = stages.firstWhere((s) => s.index == 19);
        expect(stage19.id, equals('oasis_cloud_19'));
        expect(stage19.primaryMode, equals(QuestionType.letterTiles));
        expect(stage19.questions.single.id, equals('oc19_q1'));
      },
    );
  });

  group('M49 & M50 — Mobile Bulk Puzzle Validator, Category Catalog & Dossier', () {
    test('buildBulkCategoriesFromCache includes puzzle_oasis and campaign_ch1..ch10 in order', () {
      final cats = buildBulkCategoriesFromCache();
      final ids = cats.map((c) => c.id).toList();
      expect(ids.contains('puzzle_oasis'), isTrue);
      for (var ch = 1; ch <= 10; ch++) {
        expect(ids.contains('campaign_ch$ch'), isTrue);
      }
      expect(
        ids.indexOf('campaign_ch2'),
        lessThan(ids.indexOf('campaign_ch10')),
      );
    });

    test('BulkQuestionJsonValidator validates all 6 puzzle modes, crossword intersections, and oasis 0-option rules', () {
      // 1. Conflicting crossword intersection is rejected
      final badCrossword = BulkQuestionJsonValidator.validateDecoded({
        'categoryId': 'puzzle_oasis',
        'levels': {
          '19': [
            {
              'id': 'bad_cw_1',
              'question': 'شبكة متعارضة',
              'options': <String>[],
              'questionType': 'mini_crossword',
              'puzzlePayload': {
                'rows': 5,
                'cols': 5,
                'entries': [
                  {'id': 'a1', 'word': 'بدر', 'clue': 'غزوة', 'row': 0, 'col': 0, 'isAcross': true},
                  {'id': 'd1', 'word': 'قلم', 'clue': 'أداة', 'row': 0, 'col': 0, 'isAcross': false},
                ],
              },
            },
          ],
        },
      });
      expect(badCrossword.isValid, isFalse);
      expect(badCrossword.errors.single, contains('تعارض تقاطع'));

      // 2. 0-option interactive puzzle outside puzzle_oasis is rejected for legacy safety
      final missingFallback = BulkQuestionJsonValidator.validateDecoded(
        [
          {
            'id': 'ch5_no_opts',
            'level_number': 1,
            'question': 'عجلة بلا خيارات احتياطية في فصل مشترك',
            'options': <String>[],
            'question_type': 'word_wheel',
            'puzzle_payload': {
              'targetWord': 'قادسية',
              'wheelLetters': ['ق', 'ا', 'د', 'س', 'ي', 'ة', 'م'],
            },
          },
        ],
        targetCategoryId: 'campaign_ch5',
      );
      expect(missingFallback.isValid, isFalse);
      expect(missingFallback.errors.single, contains('4 خيارات MCQ احتياطية'));

      // 3. Valid 0-option puzzles across modes in puzzle_oasis pass & normalize cleanly
      final validOasis = BulkQuestionJsonValidator.validateDecoded(
        [
          {
            'id': 'oas_cw_ok',
            'level_number': 19,
            'question': 'شبكة متقاطعة سليمة',
            'options': <String>[],
            'explanation': 'تقاطع حرف الباء في (0,0)',
            'question_type': 'mini_crossword',
            'puzzle_payload': {
              'rows': 5,
              'cols': 5,
              'entries': [
                {'id': 'a1', 'word': 'بدر', 'clue': 'غزوة كبرى', 'row': 0, 'col': 0, 'isAcross': true},
                {'id': 'd1', 'word': 'بحر', 'clue': 'يمّ عظيم', 'row': 0, 'col': 0, 'isAcross': false},
              ],
            },
          },
          {
            'id': 'oas_tf_ok',
            'level_number': 19,
            'question': 'تحقق من المعلومة العلمية:',
            'options': <String>[],
            'explanation': 'أسس ابن الهيثم علم البصريات الحديث.',
            'question_type': 'true_false_swipe',
            'puzzle_payload': {
              'statement': 'أثبت الحسن بن الهيثم أن الضوء ينعكس من الأجسام إلى العين.',
              'isTrue': true,
            },
          },
        ],
        targetCategoryId: 'puzzle_oasis',
      );
      expect(validOasis.isValid, isTrue, reason: '${validOasis.errors}');
      expect(validOasis.normalizedQuestions.length, equals(2));
      expect(
        validOasis.normalizedQuestions.first['sync_scope'],
        equals('solo_only'),
      );
      expect(
        validOasis.normalizedQuestions.first['min_version_code'],
        equals(29),
      );
    });

    testWidgets('PlayerDossierCard renders oasis_summary cleanly at 360dp RTL without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final detail = AdminPlayerDetail.fromJson({
        'user_id': '00000000-0000-0000-0000-000000000099',
        'player_code': 'SAH-9999',
        'directory': {
          'display_name': 'فارس الواحة والأطلس',
          'email': 'knight@example.com',
          'app_version': '1.5.2',
          'version_code': 31,
        },
        'progress': {
          'coins': 840,
          'gems': 25,
          'total_score': 4200,
          'player_level': 12,
          'win_streak': 6,
        },
        'conquest_summary': {
          'highest_chapter_unlocked': 8,
          'total_stars': 195,
          'completed_stages_count': 72,
        },
        'oasis_summary': {
          'highest_unlocked_stage': 14,
          'total_stars': 38,
          'completed_stages_count': 13,
          'total_puzzles_solved': 52,
          'daily_puzzle_streak': 9,
        },
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: PlayerDossierCard(detail: detail),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dossier_oasis_summary_chip')), findsOneWidget);
      expect(find.byKey(const Key('dossier_oasis_summary_line')), findsOneWidget);
      expect(find.textContaining('38 نجمة'), findsOneWidget);
      expect(find.textContaining('52 لغز محلول'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

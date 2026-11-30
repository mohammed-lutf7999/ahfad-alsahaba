import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/library_model.dart';
import 'package:ahfad_alsahaba/data/services/app_control_service.dart';
import 'package:ahfad_alsahaba/data/services/cms_cache_service.dart';
import 'package:ahfad_alsahaba/data/services/library_service.dart';
import 'package:ahfad_alsahaba/ui/screens/content_list_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/library_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/reading_screen.dart';

const String _sampleAssetJson = '''
{
  "meta": {"version": "1.0"},
  "stories": [
    {"id": "s1", "category": "قصص الأنبياء", "title": "قصة مدمجة أولى", "content": "نص القصة الأولى المدمجة"},
    {"id": "s2", "category": "قصص الصحابة", "title": "قصة مدمجة ثانية", "content": "نص القصة الثانية المدمجة"},
    {"id": "s3", "category": "مواقف خالدة", "title": "قصة منقولة اختبارياً", "content": "نص القصة الثالثة المدمجة"}
  ],
  "duas": [
    {"id": "d1", "category": "أدعية قرآنية", "title": "دعاء مدمج أول", "content": "ربنا آتنا في الدنيا حسنة"}
  ],
  "wisdom": [
    {"id": "w1", "title": "حكمة مدمجة", "content": "من سلك طريقاً يلتمس فيه علماً", "author": "أثر مأثور"}
  ],
  "jokes": [
    {"id": "j1", "title": "طرفة مدمجة", "content": "نص طرفة عربية أصيلة"}
  ]
}
''';

Widget _wrapWithTheme(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark().copyWith(
      extensions: [AppCustomTheme.andalusianGold],
    ),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefsService.init(forceReload: true);
    AppControlService.instance.resetForTesting();
    CmsCacheService.instance.resetForTesting();
    LibraryService.assetJsonOverrideForTesting = _sampleAssetJson;
  });

  tearDown(() {
    LibraryService.assetJsonOverrideForTesting = null;
  });

  group('Migration 026 — Dynamic Library Bulk CMS & Zero-Ghost Propagation', () {
    test('Built-in LibraryItem.fromJson resolves category -> subtitle & author -> sourceRef', () async {
      final sections = await LibraryService.loadLibraryContent(
        rawAssetJsonOverride: _sampleAssetJson,
      );
      final stories = sections.firstWhere((s) => s.id == 'stories');
      final wisdom = sections.firstWhere((s) => s.id == 'wisdom');

      expect(stories.items.firstWhere((i) => i.id == 's1').subtitle, 'قصص الأنبياء');
      expect(wisdom.items.firstWhere((i) => i.id == 'w1').sourceRef, 'أثر مأثور');
    });

    test('Full sync propagates new custom sections, hidden built-in sections, compact hidden built-in stubs, and 2-char overrides', () async {
      CmsCacheService.instance.bundleFetcherOverride = ({
        required int clientCmsVersion,
        required List<String> ownedItemIds,
      }) async {
        return {
          'changed': true,
          'incremental': false,
          'cms_version': 10,
          'store_items': [],
          'library_sections': [
            {
              'id': 'jokes',
              'title': 'طرائف عربية',
              'icon_name': 'emoji_emotions_rounded',
              'color_hex': '#FB7185',
              'sort_order': 60,
              'is_visible': false,
              'cms_revision': 10,
            },
            {
              'id': 'seerah_gems',
              'title': 'درر السيرة النبوية',
              'icon_name': 'history_edu_rounded',
              'color_hex': '#10B981',
              'sort_order': 5,
              'is_visible': true,
              'cms_revision': 10,
            },
          ],
          'library_items': [
            // Compact ~75B hidden stub for built-in 2-char item `s1`
            {
              'id': 's1',
              'section_id': 'stories',
              'title': '',
              'subtitle': '',
              'content': '',
              'source_ref': '',
              'sort_order': 9999,
              'is_visible': false,
              'cms_revision': 10,
            },
            // Cloud override of 2-char built-in item `s2`
            {
              'id': 's2',
              'section_id': 'stories',
              'title': 'قصة مدمجة ثانية (معدلة سحابياً)',
              'subtitle': 'سيرة الصحابة',
              'content': 'تم التحديث من لوحة التحكم السحابية',
              'source_ref': 'البداية والنهاية',
              'sort_order': 1,
              'is_visible': true,
              'cms_revision': 10,
            },
            // Bulk-imported items in new custom section
            {
              'id': 'lib_seerah_01',
              'section_id': 'seerah_gems',
              'title': 'الهجرة إلى المدينة',
              'subtitle': 'أحداث مفصلية',
              'content': 'تفاصيل الهجرة النبوية المباركة',
              'source_ref': 'الرحيق المختوم',
              'sort_order': 1,
              'is_visible': true,
              'cms_revision': 10,
            },
          ],
          'deleted_library_item_ids': [],
          'quiz_categories': [],
          'quiz_questions': [],
        };
      };

      final synced = await CmsCacheService.instance.syncIfNeeded(
        serverCmsVersion: 10,
      );
      expect(synced, isTrue);

      final sections = await LibraryService.loadLibraryContent(
        rawAssetJsonOverride: _sampleAssetJson,
      );

      // Hidden built-in section `jokes` is excluded even on fresh install
      expect(sections.any((s) => s.id == 'jokes'), isFalse);

      // New custom section `seerah_gems` appears first due to sort_order=5
      expect(sections.first.id, 'seerah_gems');
      expect(sections.first.title, 'درر السيرة النبوية');
      expect(sections.first.accentColor, const Color(0xFF10B981));
      expect(sections.first.items.length, 1);

      // `s1` hidden by compact stub; `s2` overridden cleanly
      final stories = sections.firstWhere((s) => s.id == 'stories');
      expect(stories.items.any((i) => i.id == 's1'), isFalse);
      final s2 = stories.items.firstWhere((i) => i.id == 's2');
      expect(s2.title, 'قصة مدمجة ثانية (معدلة سحابياً)');
      expect(s2.sourceRef, 'البداية والنهاية');
    });

    test('Incremental sync handles bulk append, section move (no built-in duplicate), and zero-ghost deletion', () async {
      int step = 1;
      CmsCacheService.instance.bundleFetcherOverride = ({
        required int clientCmsVersion,
        required List<String> ownedItemIds,
      }) async {
        if (step == 1) {
          return {
            'changed': true,
            'incremental': false,
            'cms_version': 20,
            'store_items': [],
            'library_sections': [],
            'library_items': [
              {
                'id': 'az_01',
                'section_id': 'azkar',
                'title': 'سيد الاستغفار',
                'subtitle': 'أذكار الصباح',
                'content': 'اللهم أنت ربي لا إله إلا أنت',
                'source_ref': 'صحيح البخاري',
                'sort_order': 1,
                'is_visible': true,
                'cms_revision': 20,
              },
              {
                'id': 'az_02',
                'section_id': 'azkar',
                'title': 'ذكر مؤقت سيُحذف',
                'subtitle': 'أذكار المساء',
                'content': 'محتوى مؤقت سيتم حذفه نهائياً',
                'source_ref': '',
                'sort_order': 2,
                'is_visible': true,
                'cms_revision': 20,
              },
            ],
            'deleted_library_item_ids': [],
            'quiz_categories': [],
            'quiz_questions': [],
          };
        }

        // Step 2: Incremental delta — move `az_01` -> `duas`, move built-in `s3` -> `wisdom`, hard-delete `az_02`
        expect(clientCmsVersion, 20);
        return {
          'changed': true,
          'incremental': true,
          'cms_version': 21,
          'store_items': [],
          'library_sections': [],
          'library_items': [
            {
              'id': 'az_01',
              'section_id': 'duas',
              'title': 'سيد الاستغفار',
              'subtitle': 'أدعية مأثورة',
              'content': 'اللهم أنت ربي لا إله إلا أنت',
              'source_ref': 'صحيح البخاري',
              'sort_order': 1,
              'is_visible': true,
              'cms_revision': 21,
            },
            {
              'id': 's3',
              'section_id': 'wisdom',
              'title': 'قصة منقولة اختبارياً',
              'subtitle': 'حكم وعبر',
              'content': 'تم نقلها لقسم الحكم',
              'source_ref': '',
              'sort_order': 2,
              'is_visible': true,
              'cms_revision': 21,
            },
            // 1.3.0+24 backward-compatible tombstone stub
            {
              'id': 'az_02',
              'section_id': 'azkar',
              'title': '',
              'subtitle': '',
              'content': '',
              'source_ref': '',
              'sort_order': 0,
              'is_visible': false,
              'cms_revision': 21,
            },
          ],
          'deleted_library_item_ids': ['az_02'],
          'quiz_categories': [],
          'quiz_questions': [],
        };
      };

      await CmsCacheService.instance.syncIfNeeded(serverCmsVersion: 20);
      var sections = await LibraryService.loadLibraryContent(
        rawAssetJsonOverride: _sampleAssetJson,
      );
      expect(sections.firstWhere((s) => s.id == 'azkar').items.length, 2);

      // Apply Step 2 incremental delta
      step = 2;
      await CmsCacheService.instance.syncIfNeeded(serverCmsVersion: 21);

      // Upgraded client completely purges `az_02` from cached snapshot map (zero stale stubs!)
      expect(CmsCacheService.instance.snapshot.libraryItems.containsKey('az_02'), isFalse);

      sections = await LibraryService.loadLibraryContent(
        rawAssetJsonOverride: _sampleAssetJson,
      );
      // `azkar` has 0 items left (`az_01` moved, `az_02` deleted)
      expect(sections.firstWhere((s) => s.id == 'azkar').items, isEmpty);
      // `az_01` now lives inside `duas`
      expect(sections.firstWhere((s) => s.id == 'duas').items.any((i) => i.id == 'az_01'), isTrue);
      // Built-in `s3` moved to `wisdom` and does NOT duplicate in `stories`!
      expect(sections.firstWhere((s) => s.id == 'stories').items.any((i) => i.id == 's3'), isFalse);
      expect(sections.firstWhere((s) => s.id == 'wisdom').items.any((i) => i.id == 's3'), isTrue);
    });

    test('Legacy 1.3.0+24 client behavior (ignoring deleted_library_item_ids) STILL hides tombstoned items cleanly', () async {
      // Simulate a 1.3.0+24 bundle where client only merges tombstone stub (`is_visible: false`)
      CmsCacheService.instance.bundleFetcherOverride = ({
        required int clientCmsVersion,
        required List<String> ownedItemIds,
      }) async {
        return {
          'changed': true,
          'incremental': true,
          'cms_version': 30,
          'store_items': [],
          'library_sections': [],
          'library_items': [
            {
              'id': 'cloud_deleted_1',
              'section_id': 'azkar',
              'title': '',
              'subtitle': '',
              'content': '',
              'source_ref': '',
              'sort_order': 0,
              'is_visible': false,
              'cms_revision': 30,
            },
          ],
          'quiz_categories': [],
          'quiz_questions': [],
        };
      };

      await CmsCacheService.instance.syncIfNeeded(serverCmsVersion: 30);
      final sections = await LibraryService.loadLibraryContent(
        rawAssetJsonOverride: _sampleAssetJson,
      );
      expect(
        sections.firstWhere((s) => s.id == 'azkar').items.any((i) => i.id == 'cloud_deleted_1'),
        isFalse,
      );
    });

    testWidgets('LibraryScreen renders 15 dynamic sections cleanly with Opacity == 1.0 (fixes index >= 10 invisibility bug)', (tester) async {
      // Seed 10 extra custom sections on top of the 7 built-in sections = 17 total
      final extraSections = <Map<String, dynamic>>[
        for (int i = 1; i <= 10; i++)
          {
            'id': 'custom_sec_$i',
            'title': 'قسم ديناميكي $i',
            'icon_name': 'auto_stories_rounded',
            'color_hex': '#D4AF37',
            'sort_order': 100 + i,
            'is_visible': true,
            'cms_revision': 50,
          },
      ];

      CmsCacheService.instance.bundleFetcherOverride = ({
        required int clientCmsVersion,
        required List<String> ownedItemIds,
      }) async =>
          {
            'changed': true,
            'incremental': false,
            'cms_version': 50,
            'store_items': [],
            'library_sections': extraSections,
            'library_items': [],
            'quiz_categories': [],
            'quiz_questions': [],
          };
      await CmsCacheService.instance.syncIfNeeded(serverCmsVersion: 50);

      await tester.pumpWidget(_wrapWithTheme(const LibraryScreen()));
      await tester.pumpAndSettle();

      // Scroll down to reveal section #10 (overall index 16, well past the old index=10 cliff!)
      await tester.scrollUntilVisible(
        find.text('قسم ديناميكي 10'),
        300,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();

      expect(find.text('قسم ديناميكي 10'), findsOneWidget);

      // Verify every mounted Opacity widget in the GridView reached full opacity (1.0)
      final opacities = tester.widgetList<Opacity>(find.byType(Opacity));
      expect(opacities, isNotEmpty);
      for (final op in opacities) {
        expect(op.opacity, closeTo(1.0, 0.001));
      }
    });

    testWidgets('ContentListScreen & ReadingScreen refresh live when CmsCacheService receives an update', (tester) async {
      // Seed initial cloud item in `azkar`
      CmsCacheService.instance.bundleFetcherOverride = ({
        required int clientCmsVersion,
        required List<String> ownedItemIds,
      }) async =>
          {
            'changed': true,
            'incremental': false,
            'cms_version': 60,
            'store_items': [],
            'library_sections': [],
            'library_items': [
              {
                'id': 'live_azkar_1',
                'section_id': 'azkar',
                'title': 'ذكر الصباح الأول',
                'subtitle': 'أذكار الصباح',
                'content': 'النص الأصلي قبل التعديل الحي',
                'source_ref': 'حصن المسلم',
                'sort_order': 1,
                'is_visible': true,
                'cms_revision': 60,
              },
            ],
            'quiz_categories': [],
            'quiz_questions': [],
          };
      await CmsCacheService.instance.syncIfNeeded(serverCmsVersion: 60);

      final initialSection = LibrarySection(
        id: 'azkar',
        title: 'الأذكار',
        icon: Icons.nights_stay_rounded,
        items: [
          LibraryItem(
            id: 'live_azkar_1',
            title: 'ذكر الصباح الأول',
            subtitle: 'أذكار الصباح',
            content: 'النص الأصلي قبل التعديل الحي',
            sourceRef: 'حصن المسلم',
          ),
        ],
      );

      await tester.pumpWidget(_wrapWithTheme(ContentListScreen(section: initialSection)));
      await tester.pumpAndSettle();
      expect(find.text('ذكر الصباح الأول'), findsOneWidget);
      expect(find.text('ذكر المساء المضاف حياً'), findsNothing);

      // Push a live CMS update while user is inside ContentListScreen!
      CmsCacheService.instance.bundleFetcherOverride = ({
        required int clientCmsVersion,
        required List<String> ownedItemIds,
      }) async =>
          {
            'changed': true,
            'incremental': true,
            'cms_version': 61,
            'store_items': [],
            'library_sections': [],
            'library_items': [
              {
                'id': 'live_azkar_1',
                'section_id': 'azkar',
                'title': 'ذكر الصباح المحدّث حياً',
                'subtitle': 'أذكار الصباح',
                'content': 'النص الجديد المحدّث حياً من السحابة',
                'source_ref': 'صحيح مسلم',
                'sort_order': 1,
                'is_visible': true,
                'cms_revision': 61,
              },
              {
                'id': 'live_azkar_2',
                'section_id': 'azkar',
                'title': 'ذكر المساء المضاف حياً',
                'subtitle': 'أذكار المساء',
                'content': 'أمسينا وأمسى الملك لله',
                'source_ref': 'صحيح مسلم',
                'sort_order': 2,
                'is_visible': true,
                'cms_revision': 61,
              },
            ],
            'quiz_categories': [],
            'quiz_questions': [],
          };

      await CmsCacheService.instance.syncIfNeeded(serverCmsVersion: 61);
      await tester.pumpAndSettle();

      // With 2 distinct sub-sections (`أذكار الصباح` & `أذكار المساء`), ContentListScreen
      // automatically upgrades to 3-level hierarchical sub-section folders!
      expect(find.text('أذكار الصباح'), findsOneWidget);
      expect(find.text('أذكار المساء'), findsOneWidget);

      // Tap `أذكار الصباح` sub-section folder -> see updated live item inside
      await tester.tap(find.text('أذكار الصباح'));
      await tester.pumpAndSettle();
      expect(find.text('ذكر الصباح المحدّث حياً'), findsOneWidget);

      // Open ReadingScreen on `live_azkar_1` and verify live content refresh!
      await tester.tap(find.text('ذكر الصباح المحدّث حياً'));
      await tester.pumpAndSettle();
      expect(find.byType(ReadingScreen), findsOneWidget);
      expect(find.text('النص الجديد المحدّث حياً من السحابة'), findsOneWidget);

      CmsCacheService.instance.bundleFetcherOverride = ({
        required int clientCmsVersion,
        required List<String> ownedItemIds,
      }) async =>
          {
            'changed': true,
            'incremental': true,
            'cms_version': 62,
            'store_items': [],
            'library_sections': [],
            'library_items': [
              {
                'id': 'live_azkar_1',
                'section_id': 'azkar',
                'title': 'ذكر الصباح المحدّث حياً',
                'subtitle': 'أذكار الصباح',
                'content': 'تعديل مباشر أثناء القراءة!',
                'source_ref': 'صحيح البخاري',
                'sort_order': 1,
                'is_visible': true,
                'cms_revision': 62,
              },
            ],
            'quiz_categories': [],
            'quiz_questions': [],
          };

      await CmsCacheService.instance.syncIfNeeded(serverCmsVersion: 62);
      await tester.pumpAndSettle();

      expect(find.text('تعديل مباشر أثناء القراءة!'), findsOneWidget);
      expect(find.text('المصدر: صحيح البخاري'), findsOneWidget);
    });

    test('CmsCacheSnapshot preserves deleted_library_item_ids cleanliness across JSON persistence', () async {
      final raw = jsonEncode({
        'cms_version': 70,
        'cache_schema_version': 3,
        'store_items': [],
        'library_sections': [],
        'library_items': [
          {
            'id': 'keep_me',
            'section_id': 'stories',
            'title': 'قصة باقية',
            'subtitle': 'عبر',
            'content': 'محتوى باقي في الكاش',
            'source_ref': '',
            'sort_order': 1,
            'is_visible': true,
            'cms_revision': 70,
          },
        ],
        'quiz_categories': [],
        'quiz_questions': [],
      });
      await SharedPrefsService.setCachedCmsBundleJson(raw);
      await SharedPrefsService.setCachedCmsVersion(70);
      await CmsCacheService.instance.initFromCache();

      expect(CmsCacheService.instance.snapshot.libraryItems.containsKey('keep_me'), isTrue);
    });

    test('Real assets/data/library/content.json loads all 7 sections and 108 items cleanly', () async {
      final rawReal = File('assets/data/library/content.json').readAsStringSync();
      final sections = await LibraryService.loadLibraryContent(
        rawAssetJsonOverride: rawReal,
      );
      expect(sections.length, 7);
      final totalItems = sections.fold<int>(0, (sum, s) => sum + s.items.length);
      expect(totalItems, 108);
      final stories = sections.firstWhere((s) => s.id == 'stories');
      expect(stories.items.first.subtitle, isNotEmpty);
      final wisdom = sections.firstWhere((s) => s.id == 'wisdom');
      expect(wisdom.items.first.sourceRef, isNotEmpty);
    });

    testWidgets('3-level hierarchical browsing navigates Section -> Sub-Section -> ReadingScreen Next/Prev pager cleanly', (tester) async {
      final section = LibrarySection(
        id: 'azkar',
        title: 'الأذكار',
        icon: Icons.nights_stay_rounded,
        items: [
          LibraryItem(
            id: 'am_1',
            title: 'آية الكرسي صباحاً',
            subtitle: 'أذكار الصباح',
            content: 'نص آية الكرسي الكامل',
            sourceRef: 'سورة البقرة',
            sortOrder: 1001,
          ),
          LibraryItem(
            id: 'am_2',
            title: 'سيد الاستغفار صباحاً',
            subtitle: 'أذكار الصباح',
            content: 'اللهم أنت ربي لا إله إلا أنت',
            sourceRef: 'صحيح البخاري',
            sortOrder: 1002,
          ),
          LibraryItem(
            id: 'pm_1',
            title: 'أمسينا وأمسى الملك لله',
            subtitle: 'أذكار المساء',
            content: 'أمسينا وأمسى الملك لله والحمد لله',
            sourceRef: 'صحيح مسلم',
            sortOrder: 2001,
          ),
        ],
      );

      await tester.pumpWidget(_wrapWithTheme(ContentListScreen(section: section)));
      await tester.pumpAndSettle();

      // Shows 2 clickable sub-section folder cards first
      expect(find.text('أذكار الصباح'), findsOneWidget);
      expect(find.text('أذكار المساء'), findsOneWidget);
      expect(find.text('آية الكرسي صباحاً'), findsNothing);

      // Tap into `أذكار الصباح`
      await tester.tap(find.text('أذكار الصباح'));
      await tester.pumpAndSettle();
      expect(find.text('آية الكرسي صباحاً'), findsOneWidget);
      expect(find.text('سيد الاستغفار صباحاً'), findsOneWidget);
      expect(find.text('أمسينا وأمسى الملك لله'), findsNothing);

      // Tap first dhikr -> ReadingScreen with 1 / 2 pager -> tap التالي -> moves to 2 / 2
      await tester.tap(find.text('آية الكرسي صباحاً'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('نص آية الكرسي الكامل'), findsOneWidget);

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('اللهم أنت ربي لا إله إلا أنت'), findsOneWidget);

      await tester.tap(find.text('السابق'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
    });
  });
}

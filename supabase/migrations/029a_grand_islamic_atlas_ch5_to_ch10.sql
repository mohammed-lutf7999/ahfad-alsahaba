-- ==============================================================================
-- 029a: Grand Islamic Atlas Expansion — Chapters 5 to 10 (Plan 23 / v1.5.1+30)
-- ==============================================================================
-- 100% Additive-Only — Zero Signature Changes, Zero Overloads, Zero Downtime.
--
-- Notes on Live 025a / 025b Compatibility:
--   - `public.conquest_campaign_progress` already supports `highest_chapter_unlocked BETWEEN 1 AND 10`.
--   - `public.record_conquest_stage_result` & `public.claim_conquest_chest` already
--     support `p_chapter_id BETWEEN 1 AND 10` (with chests on stages 4, 7, 10) and
--     dynamically unlock `title_conquest_ch{C}_b{5,10}`, `scroll_conquest_ch{C}_b{5,10}`,
--     and `frame_conquest_ch{C}` + mirror items into `public.user_inventory` when
--     present in `public.store_items`.
--
-- Triple-Fortress Protection for Live Older Clients (v1.1.0 – v1.5.0):
--   - `is_visible = FALSE` -> excluded from store listings & rejected by `purchase_store_item`.
--   - `price_coins = 999999` -> prevents `isDefaultFree = true` on incremental CMS syncs.
--   - `min_level = 999` -> prevents level-based auto-ownership on older clients (max level 100).
-- ==============================================================================

INSERT INTO public.store_items (
    id, title, description, category, price_coins, price_gems, min_level,
    asset_key, is_visible, sort_order, metadata
) VALUES
    -- 6 Exclusive Chapter 30/30 Mastery Frames (Chapters 5..10)
    (
        'frame_conquest_ch5',
        'إطار درع القادسية ونخيل الفرات',
        'يُفتح بإكمال 30/30 نجمة في الفصل الخامس (العراق وفارس)',
        'frame', 999999, 0, 999, 'frame_conquest_ch5', FALSE, 144,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل الخامس على خريطة الفتوحات"}'::jsonb
    ),
    (
        'frame_conquest_ch6',
        'إطار قباب سمرقند الفيروزية',
        'يُفتح بإكمال 30/30 نجمة في الفصل السادس (ما وراء النهر وطريق الحرير)',
        'frame', 999999, 0, 999, 'frame_conquest_ch6', FALSE, 145,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل السادس على خريطة الفتوحات"}'::jsonb
    ),
    (
        'frame_conquest_ch7',
        'إطار راية السند الذهبية',
        'يُفتح بإكمال 30/30 نجمة في الفصل السابع (بلاد السند ومشارق الهند)',
        'frame', 999999, 0, 999, 'frame_conquest_ch7', FALSE, 146,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل السابع على خريطة الفتوحات"}'::jsonb
    ),
    (
        'frame_conquest_ch8',
        'إطار إسطرلاب حواضر العلوم',
        'يُفتح بإكمال 30/30 نجمة في الفصل الثامن (بغداد والعصر الذهبي)',
        'frame', 999999, 0, 999, 'frame_conquest_ch8', FALSE, 147,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل الثامن على خريطة الفتوحات"}'::jsonb
    ),
    (
        'frame_conquest_ch9',
        'إطار سيف حطين وقبة الصخرة',
        'يُفتح بإكمال 30/30 نجمة في الفصل التاسع (تحرير القدس وعين جالوت)',
        'frame', 999999, 0, 999, 'frame_conquest_ch9', FALSE, 148,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل التاسع على خريطة الفتوحات"}'::jsonb
    ),
    (
        'frame_conquest_ch10',
        'إطار التاج البحري للقسطنطينية',
        'يُفتح بإكمال 30/30 نجمة في الفصل العاشر (القسطنطينية والآفاق البحرية)',
        'frame', 999999, 0, 999, 'frame_conquest_ch10', FALSE, 149,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل العاشر على خريطة الفتوحات"}'::jsonb
    ),

    -- 12 Exclusive Boss Honor Titles (Chapters 5..10 — Boss 5 & Boss 10)
    (
        'title_conquest_ch5_b5',
        'لقب «أسد كراديس القادسية»',
        'وسام النصر في المعركة الفاصلة (معركة القادسية الكبرى)',
        'title', 999999, 0, 999, 'أسد كراديس القادسية', FALSE, 158,
        '{"source":"conquest_campaign","unlockHint":"انتصر في معركة القادسية (الفصل 5 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch5_b10',
        'لقب «فاتح المدائن ونهاوند»',
        'وسام النصر في المعركة الفاصلة (فتح الفتوح — نهاوند)',
        'title', 999999, 0, 999, 'فاتح المدائن ونهاوند', FALSE, 159,
        '{"source":"conquest_campaign","unlockHint":"انتصر في معركة نهاوند (الفصل 5 — المرحلة 10)"}'::jsonb
    ),
    (
        'title_conquest_ch6_b5',
        'لقب «فارس جيحون وبخارى»',
        'وسام النصر في المعركة الفاصلة (فتح بخارى العظمى)',
        'title', 999999, 0, 999, 'فارس جيحون وبخارى', FALSE, 160,
        '{"source":"conquest_campaign","unlockHint":"انتصر في فتح بخارى (الفصل 6 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch6_b10',
        'لقب «حارس قباب سمرقند والحديث»',
        'وسام النصر في المعركة الفاصلة (سمرقند ومنارة البخاري)',
        'title', 999999, 0, 999, 'حارس قباب سمرقند والحديث', FALSE, 161,
        '{"source":"conquest_campaign","unlockHint":"انتصر في سمرقند ومنارة البخاري (الفصل 6 — المرحلة 10)"}'::jsonb
    ),
    (
        'title_conquest_ch7_b5',
        'لقب «ربّان السند والمنجنيق»',
        'وسام النصر في المعركة الفاصلة (الديبل وعبور نهر مهران)',
        'title', 999999, 0, 999, 'ربّان السند والمنجنيق', FALSE, 162,
        '{"source":"conquest_campaign","unlockHint":"انتصر في الديبل وعبور مهران (الفصل 7 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch7_b10',
        'لقب «حامل راية محمد بن القاسم»',
        'وسام النصر في المعركة الفاصلة (فتح الملتان مدينة الذهب)',
        'title', 999999, 0, 999, 'حامل راية محمد بن القاسم', FALSE, 163,
        '{"source":"conquest_campaign","unlockHint":"انتصر في فتح الملتان (الفصل 7 — المرحلة 10)"}'::jsonb
    ),
    (
        'title_conquest_ch8_b5',
        'لقب «حكيم الإسطرلاب والخوارزميات»',
        'وسام النصر في المعركة الفاصلة (بيت الحكمة والمرصد الفلكي)',
        'title', 999999, 0, 999, 'حكيم الإسطرلاب والخوارزميات', FALSE, 164,
        '{"source":"conquest_campaign","unlockHint":"انتصر في بيت الحكمة والمرصد الفلكي (الفصل 8 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch8_b10',
        'لقب «وارث ابن الهيثم والجزري»',
        'وسام النصر في المعركة الفاصلة (منائر الطب والبصريات والهندسة)',
        'title', 999999, 0, 999, 'وارث ابن الهيثم والجزري', FALSE, 165,
        '{"source":"conquest_campaign","unlockHint":"انتصر في منائر الحضارة والعلوم (الفصل 8 — المرحلة 10)"}'::jsonb
    ),
    (
        'title_conquest_ch9_b5',
        'لقب «ناصر القدس وسيف حطين»',
        'وسام النصر في المعركة الفاصلة (ملحمة حطين وتحرير الأقصى)',
        'title', 999999, 0, 999, 'ناصر القدس وسيف حطين', FALSE, 166,
        '{"source":"conquest_campaign","unlockHint":"انتصر في معركة حطين وتحرير الأقصى (الفصل 9 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch9_b10',
        'لقب «درع الإسلام في عين جالوت»',
        'وسام النصر في المعركة الفاصلة (معركة عين جالوت الفاصلة)',
        'title', 999999, 0, 999, 'درع الإسلام في عين جالوت', FALSE, 167,
        '{"source":"conquest_campaign","unlockHint":"انتصر في معركة عين جالوت (الفصل 9 — المرحلة 10)"}'::jsonb
    ),
    (
        'title_conquest_ch10_b5',
        'لقب «مهندس القرن الذهبي والحصار»',
        'وسام النصر في المعركة الفاصلة (نقل السفن براً إلى القرن الذهبي)',
        'title', 999999, 0, 999, 'مهندس القرن الذهبي والحصار', FALSE, 168,
        '{"source":"conquest_campaign","unlockHint":"انتصر في عبور القرن الذهبي (الفصل 10 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch10_b10',
        'لقب «سلطان الفاتحين وبشارة المصطفى»',
        'وسام النصر الختامي في أطلس الفتوحات (فتح القسطنطينية العظيم)',
        'title', 999999, 0, 999, 'سلطان الفاتحين وبشارة المصطفى', FALSE, 169,
        '{"source":"conquest_campaign","unlockHint":"انتصر في فتح القسطنطينية (الفصل 10 — المرحلة 10)"}'::jsonb
    )
ON CONFLICT (id) DO NOTHING;

-- ==============================================================================
-- Safe Verification Summary Query
-- ==============================================================================
SELECT
    COUNT(*) FILTER (WHERE id LIKE 'frame_conquest_ch%') AS total_conquest_frames,
    COUNT(*) FILTER (WHERE id LIKE 'title_conquest_ch%') AS total_conquest_titles,
    COUNT(*) FILTER (WHERE id LIKE '%conquest%' AND is_visible = FALSE AND price_coins = 999999 AND min_level = 999) AS triple_fortress_protected
FROM public.store_items;

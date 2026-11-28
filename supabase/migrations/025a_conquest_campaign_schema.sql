-- ==============================================================================
-- 025a: Conquest Campaign («خريطة الفتوحات 2.5D») Schema & Hardened RLS
-- ==============================================================================
-- LOCAL MIGRATION (Gate 2) — Do NOT apply live until Gate 4 approval.
-- Strict Security Rules:
--   - SELECT-only RLS policy for authenticated users (own row).
--   - ZERO direct client INSERT / UPDATE / DELETE policies!
--   - All writes go exclusively through Idempotent SECURITY DEFINER RPCs in 025b.
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.conquest_campaign_progress (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    highest_chapter_unlocked INTEGER NOT NULL DEFAULT 1
        CHECK (highest_chapter_unlocked BETWEEN 1 AND 10),
    stage_stars JSONB NOT NULL DEFAULT '{}'::jsonb,       -- e.g. {"ch1_s1": 3, "ch1_s2": 2}
    stage_best_scores JSONB NOT NULL DEFAULT '{}'::jsonb, -- e.g. {"ch1_s1": 600}
    claimed_chests TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    unlocked_titles TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    unlocked_frames TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    unlocked_scrolls TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    processed_event_ids TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    total_campaign_stars INTEGER NOT NULL DEFAULT 0 CHECK (total_campaign_stars >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_conquest_campaign_total_stars
    ON public.conquest_campaign_progress (total_campaign_stars DESC);

ALTER TABLE public.conquest_campaign_progress ENABLE ROW LEVEL SECURITY;

-- Drop any overly permissive write policies if recreated
DROP POLICY IF EXISTS "Users can update their own conquest progress" ON public.conquest_campaign_progress;
DROP POLICY IF EXISTS "Users can modify their own conquest progress" ON public.conquest_campaign_progress;
DROP POLICY IF EXISTS "Users can read own conquest progress" ON public.conquest_campaign_progress;

-- SELECT-only policy: authenticated players can read their own progress row;
-- all mutations MUST execute through validated SECURITY DEFINER RPCs (025b).
CREATE POLICY "Users can read own conquest progress"
    ON public.conquest_campaign_progress
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

-- ==============================================================================
-- Seed 12 Conquest Campaign Exclusive Rewards in `public.store_items`
-- ==============================================================================
-- Required so:
--   1. `user_inventory(item_id)` FK (`009`) accepts unlocked Conquest frames/titles.
--   2. `trg_sync_user_progress_level` & `trg_sync_leaderboard_glory` (`009`)
--      preserve equipped Conquest honor titles on `user_progress` & `leaderboard`.
--
-- Triple-Fortress Protection for Live Play Store Clients (1.1.0 / 1.2.0 / 1.2.1):
--   - `is_visible = FALSE` -> excluded from full `get_cms_bundle` / `get_cms_bundle_v2`
--     AND rejected server-side by `purchase_store_item`.
--   - `price_coins = 999999` -> prevents `isDefaultFree = true` on older clients
--     during incremental CMS syncs (`coins == 0 && gems == 0`).
--   - `min_level = 999` -> prevents level-based auto-ownership of Conquest frames
--     on older clients (max player level is 100).
-- ==============================================================================
INSERT INTO public.store_items (
    id, title, description, category, price_coins, price_gems, min_level,
    asset_key, is_visible, sort_order, metadata
) VALUES
    -- 4 Exclusive Chapter 30/30 Mastery Frames
    (
        'frame_conquest_ch1',
        'إطار راية الحجاز الذهبي',
        'يُفتح بإكمال 30/30 نجمة في الفصل الأول (الحجاز)',
        'frame', 999999, 0, 999, 'frame_conquest_ch1', FALSE, 140,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل الأول على خريطة الفتوحات"}'::jsonb
    ),
    (
        'frame_conquest_ch2',
        'إطار زيتون الشام والقدس',
        'يُفتح بإكمال 30/30 نجمة في الفصل الثاني (الشام والعراق)',
        'frame', 999999, 0, 999, 'frame_conquest_ch2', FALSE, 141,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل الثاني على خريطة الفتوحات"}'::jsonb
    ),
    (
        'frame_conquest_ch3',
        'إطار منارة الفسطاط والقيروان',
        'يُفتح بإكمال 30/30 نجمة في الفصل الثالث (مصر والمغرب)',
        'frame', 999999, 0, 999, 'frame_conquest_ch3', FALSE, 142,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل الثالث على خريطة الفتوحات"}'::jsonb
    ),
    (
        'frame_conquest_ch4',
        'إطار قصر قرطبة الأندلسي',
        'يُفتح بإكمال 30/30 نجمة في الفصل الرابع (الأندلس)',
        'frame', 999999, 0, 999, 'frame_conquest_ch4', FALSE, 143,
        '{"source":"conquest_campaign","unlockHint":"اجمع 30/30 نجمة في الفصل الرابع على خريطة الفتوحات"}'::jsonb
    ),
    -- 8 Exclusive Boss Honor Titles
    (
        'title_conquest_ch1_b5',
        'لقب «فارس يوم الفرقان»',
        'وسام النصر في المعركة الفاصلة (غزوة بدر الكبرى)',
        'title', 999999, 0, 999, 'فارس يوم الفرقان', FALSE, 150,
        '{"source":"conquest_campaign","unlockHint":"انتصر في معركة بدر الكبرى (الفصل 1 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch1_b10',
        'لقب «حامل راية الفتح الأعظم»',
        'وسام النصر في المعركة الفاصلة (فتح مكة المكرمة)',
        'title', 999999, 0, 999, 'حامل راية الفتح الأعظم', FALSE, 151,
        '{"source":"conquest_campaign","unlockHint":"انتصر في الفتح الأعظم لمكة (الفصل 1 — المرحلة 10)"}'::jsonb
    ),
    (
        'title_conquest_ch2_b5',
        'لقب «بطل كراديس اليرموك»',
        'وسام النصر في المعركة الفاصلة (معركة اليرموك)',
        'title', 999999, 0, 999, 'بطل كراديس اليرموك', FALSE, 152,
        '{"source":"conquest_campaign","unlockHint":"انتصر في معركة اليرموك (الفصل 2 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch2_b10',
        'لقب «حارس العهدة العمرية»',
        'وسام النصر في المعركة الفاصلة (فتح بيت المقدس)',
        'title', 999999, 0, 999, 'حارس العهدة العمرية', FALSE, 153,
        '{"source":"conquest_campaign","unlockHint":"انتصر في فتح بيت المقدس (الفصل 2 — المرحلة 10)"}'::jsonb
    ),
    (
        'title_conquest_ch3_b5',
        'لقب «باني الفسطاط وفاتح النيل»',
        'وسام النصر في المعركة الفاصلة (فتح الإسكندرية)',
        'title', 999999, 0, 999, 'باني الفسطاط وفاتح النيل', FALSE, 154,
        '{"source":"conquest_campaign","unlockHint":"انتصر في فتح الإسكندرية (الفصل 3 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch3_b10',
        'لقب «فارس القيروان والأطلسي»',
        'وسام النصر في المعركة الفاصلة (طنجة نحو المضيق)',
        'title', 999999, 0, 999, 'فارس القيروان والأطلسي', FALSE, 155,
        '{"source":"conquest_campaign","unlockHint":"انتصر في طنجة نحو المضيق (الفصل 3 — المرحلة 10)"}'::jsonb
    ),
    (
        'title_conquest_ch4_b5',
        'لقب «فاتح المضيق والأندلس»',
        'وسام النصر في المعركة الفاصلة (استكمال فتح الأندلس)',
        'title', 999999, 0, 999, 'فاتح المضيق والأندلس', FALSE, 156,
        '{"source":"conquest_campaign","unlockHint":"انتصر في استكمال فتح الأندلس (الفصل 4 — المرحلة 5)"}'::jsonb
    ),
    (
        'title_conquest_ch4_b10',
        'لقب «سلطان منارة قرطبة»',
        'وسام النصر الختامي في تاج الحضارة الأندلسية',
        'title', 999999, 0, 999, 'سلطان منارة قرطبة', FALSE, 157,
        '{"source":"conquest_campaign","unlockHint":"انتصر في تاج الحضارة الأندلسية (الفصل 4 — المرحلة 10)"}'::jsonb
    )
ON CONFLICT (id) DO NOTHING;

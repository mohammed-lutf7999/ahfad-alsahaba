-- ============================================================================
-- AUTO-GENERATED CANONICAL SCHEMA REFERENCE — DO NOT EDIT MANUALLY!
-- Domain: 02_glory_and_knights_store.sql (منظومة المجد الـ 100، متجر الفرسان، والمقتنيات)
-- Source: supabase/migrations/001..034 (42 migrations)
-- Generator: python tools/export_supabase_schema.py
-- Summary: 4 tables | 9 RLS policies | 2 indexes | 3 triggers | 11 functions
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. TABLES & COLUMN/CONSTRAINT EVOLUTION
-- ----------------------------------------------------------------------------

-- Table: public.store_items (origin: 009_glory_and_store.sql)
CREATE TABLE IF NOT EXISTS public.store_items (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    category TEXT NOT NULL CHECK (category IN ('theme', 'frame', 'title', 'powerup')),
    price_coins INT DEFAULT 0,
    price_gems INT DEFAULT 0,
    min_level INT DEFAULT 1,
    asset_key TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
-- Effective ALTERs for public.store_items:
--   [009_glory_and_store.sql]
ALTER TABLE public.store_items ENABLE ROW LEVEL SECURITY;
--   [016_dynamic_cms_store_and_hardening.sql]
ALTER TABLE public.store_items
    ADD COLUMN IF NOT EXISTS is_visible BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS sort_order INTEGER NOT NULL DEFAULT 100,
    ADD COLUMN IF NOT EXISTS metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS cms_revision BIGINT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

-- Table: public.user_inventory (origin: 009_glory_and_store.sql)
CREATE TABLE IF NOT EXISTS public.user_inventory (
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    item_id TEXT REFERENCES public.store_items(id) ON DELETE CASCADE,
    purchased_at TIMESTAMPTZ DEFAULT NOW(),
    PRIMARY KEY (user_id, item_id)
);
-- Effective ALTERs for public.user_inventory:
--   [009_glory_and_store.sql]
ALTER TABLE public.user_inventory ENABLE ROW LEVEL SECURITY;

-- Table: public.conquest_campaign_progress (origin: 025a_conquest_campaign_schema.sql)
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
-- Effective ALTERs for public.conquest_campaign_progress:
--   [025a_conquest_campaign_schema.sql]
ALTER TABLE public.conquest_campaign_progress ENABLE ROW LEVEL SECURITY;

-- Table: public.puzzle_oasis_progress (origin: 028a_multi_mode_puzzles_and_oasis.sql)
CREATE TABLE IF NOT EXISTS public.puzzle_oasis_progress (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    highest_unlocked_stage INTEGER NOT NULL DEFAULT 1 CHECK (highest_unlocked_stage >= 1),
    completed_stages JSONB NOT NULL DEFAULT '{}'::jsonb,
    total_puzzles_solved INTEGER NOT NULL DEFAULT 0 CHECK (total_puzzles_solved >= 0),
    daily_puzzle_streak INTEGER NOT NULL DEFAULT 0 CHECK (daily_puzzle_streak >= 0),
    last_daily_puzzle_date DATE,
    total_stars INTEGER NOT NULL DEFAULT 0 CHECK (total_stars >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- Effective ALTERs for public.puzzle_oasis_progress:
--   [028a_multi_mode_puzzles_and_oasis.sql]
ALTER TABLE public.puzzle_oasis_progress ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 2. ACTIVE RLS POLICIES
-- ----------------------------------------------------------------------------

-- Policy: "Visible or owned read store_items" ON public.store_items (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Visible or owned read store_items"
    ON public.store_items
    USING (
        is_visible = TRUE
        OR (SELECT public.check_is_admin())
        OR (
            (SELECT auth.uid()) IS NOT NULL
            AND EXISTS (
                SELECT 1
                FROM public.user_inventory ui
                WHERE ui.user_id = (SELECT auth.uid())
                  AND ui.item_id = store_items.id
            )
        )
    );

-- Policy: "Owner delete user_inventory" ON public.user_inventory (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Owner delete user_inventory"
    ON public.user_inventory
    USING ((SELECT auth.uid()) = user_id);

-- Policy: "Owner insert user_inventory" ON public.user_inventory (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Owner insert user_inventory"
    ON public.user_inventory
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- Policy: "Owner read user_inventory" ON public.user_inventory (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Owner read user_inventory"
    ON public.user_inventory
    USING ((SELECT auth.uid()) = user_id);

-- Policy: "Users can read own conquest progress" ON public.conquest_campaign_progress (latest: 025a_conquest_campaign_schema.sql)
CREATE POLICY "Users can read own conquest progress"
    ON public.conquest_campaign_progress
    FOR SELECT
    TO authenticated
    USING ((SELECT auth.uid()) = user_id);

-- Policy: "Users and admins select puzzle oasis progress" ON public.puzzle_oasis_progress (latest: 028a_multi_mode_puzzles_and_oasis.sql)
CREATE POLICY "Users and admins select puzzle oasis progress"
    ON public.puzzle_oasis_progress
    FOR SELECT
    TO authenticated
    USING (
        (SELECT auth.uid()) = user_id
        OR (SELECT public.check_is_admin())
    );

-- Policy: "Users delete own puzzle oasis progress" ON public.puzzle_oasis_progress (latest: 028a_multi_mode_puzzles_and_oasis.sql)
CREATE POLICY "Users delete own puzzle oasis progress"
    ON public.puzzle_oasis_progress
    FOR DELETE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id);

-- Policy: "Users insert own puzzle oasis progress" ON public.puzzle_oasis_progress (latest: 028a_multi_mode_puzzles_and_oasis.sql)
CREATE POLICY "Users insert own puzzle oasis progress"
    ON public.puzzle_oasis_progress
    FOR INSERT
    TO authenticated
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- Policy: "Users update own puzzle oasis progress" ON public.puzzle_oasis_progress (latest: 028a_multi_mode_puzzles_and_oasis.sql)
CREATE POLICY "Users update own puzzle oasis progress"
    ON public.puzzle_oasis_progress
    FOR UPDATE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- ----------------------------------------------------------------------------
-- 3. ACTIVE INDEXES
-- ----------------------------------------------------------------------------

-- Index: idx_store_items_visible_sort ON public.store_items (origin: 016_dynamic_cms_store_and_hardening.sql)
CREATE INDEX IF NOT EXISTS idx_store_items_visible_sort
    ON public.store_items (is_visible, category, sort_order, min_level, id);

-- Index: idx_conquest_campaign_total_stars ON public.conquest_campaign_progress (origin: 025a_conquest_campaign_schema.sql)
CREATE INDEX IF NOT EXISTS idx_conquest_campaign_total_stars
    ON public.conquest_campaign_progress (total_campaign_stars DESC);

-- ----------------------------------------------------------------------------
-- 4. ACTIVE TRIGGERS
-- ----------------------------------------------------------------------------

-- Trigger: trg_guard_store_item_delete ON public.store_items (latest: 016_dynamic_cms_store_and_hardening.sql)
CREATE TRIGGER trg_guard_store_item_delete
BEFORE DELETE ON public.store_items
FOR EACH ROW
EXECUTE FUNCTION public.trg_fn_guard_store_item_delete();

-- Trigger: trg_store_items_cms_rev ON public.store_items (latest: 016_dynamic_cms_store_and_hardening.sql)
CREATE TRIGGER trg_store_items_cms_rev
BEFORE INSERT OR UPDATE ON public.store_items
FOR EACH ROW EXECUTE FUNCTION public.trg_fn_cms_auto_revision();

-- Trigger: trg_a_guard_user_inventory_insert ON public.user_inventory (latest: 033_anti_tamper_economic_guards_and_rpcs.sql)
CREATE TRIGGER trg_a_guard_user_inventory_insert
            BEFORE INSERT ON public.user_inventory
            FOR EACH ROW
            EXECUTE FUNCTION public.trg_fn_guard_user_inventory_insert();

-- ----------------------------------------------------------------------------
-- 5. LATEST EFFECTIVE FUNCTIONS & RPCs
-- ----------------------------------------------------------------------------

-- Function: public.calculate_level_and_title | latest: 009_glory_and_store.sql | redefinitions: 1 | security_definer: False | search_path: True
CREATE OR REPLACE FUNCTION public.calculate_level_and_title(p_total_score INT)
RETURNS TABLE (
    out_level INT,
    out_title TEXT,
    out_cur_xp INT,
    out_next_xp INT,
    out_progress_percent FLOAT
)
LANGUAGE plpgsql
IMMUTABLE
AS $$
#variable_conflict use_column
DECLARE
    v_lvl INT := 1;
    v_prev_xp INT := 0;
    v_target_xp INT := 250;
    v_title TEXT := 'طالب علم';
BEGIN
    WHILE COALESCE(p_total_score, 0) >= v_target_xp AND v_lvl < 100 LOOP
        v_lvl := v_lvl + 1;
        v_prev_xp := v_target_xp;
        v_target_xp := FLOOR(100.0 * POWER(v_lvl, 1.6) + 150.0 * v_lvl)::INT;
    END LOOP;

    IF v_lvl >= 90 THEN v_title := 'نخبة الأحفاد 👑';
    ELSIF v_lvl >= 80 THEN v_title := 'أسد الملاحم';
    ELSIF v_lvl >= 70 THEN v_title := 'أمير الفتح';
    ELSIF v_lvl >= 60 THEN v_title := 'وزير الديوان';
    ELSIF v_lvl >= 50 THEN v_title := 'حكيم السيرة';
    ELSIF v_lvl >= 40 THEN v_title := 'قائد الكتيبة';
    ELSIF v_lvl >= 30 THEN v_title := 'فارس المعرفة';
    ELSIF v_lvl >= 20 THEN v_title := 'محدث الميدان';
    ELSIF v_lvl >= 10 THEN v_title := 'راوي الأثر';
    ELSE v_title := 'طالب علم';
    END IF;

    RETURN QUERY SELECT
        v_lvl,
        v_title,
        GREATEST(0, COALESCE(p_total_score, 0) - v_prev_xp),
        GREATEST(1, v_target_xp - v_prev_xp),
        LEAST(1.0, GREATEST(0.0, (COALESCE(p_total_score, 0) - v_prev_xp)::FLOAT / GREATEST(1, v_target_xp - v_prev_xp)::FLOAT));
END;
$$;
-- Effective ALTER FUNCTION notes for public.calculate_level_and_title:
--   [032_advisors_rls_initplan_and_search_path_fix.sql] ALTER FUNCTION public.calculate_level_and_title(INTEGER) SET search_path = public, auth;
-- Effective permission history for public.calculate_level_and_title:
--   [009_glory_and_store.sql] GRANT EXECUTE ON FUNCTION public.calculate_level_and_title(INT) TO anon, authenticated, service_role;

-- Function: public.claim_conquest_chest | latest: 025b_conquest_campaign_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.claim_conquest_chest(
    p_chapter_id INTEGER,
    p_stage_number INTEGER
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_row public.conquest_campaign_progress%ROWTYPE;
    v_stage_key TEXT;
    v_chest_key TEXT;
    v_coins INTEGER := 0;
    v_new_coins INTEGER := 0;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_chapter_id IS NULL OR p_chapter_id < 1 OR p_chapter_id > 10 THEN
        RAISE EXCEPTION 'Invalid chapter_id: %', p_chapter_id;
    END IF;

    IF p_stage_number NOT IN (4, 7, 10) THEN
        RAISE EXCEPTION 'No conquest chest exists on stage % (valid: 4, 7, 10)', p_stage_number;
    END IF;

    INSERT INTO public.conquest_campaign_progress (user_id)
    VALUES (v_uid)
    ON CONFLICT (user_id) DO NOTHING;

    SELECT p.* INTO v_row
    FROM public.conquest_campaign_progress p
    WHERE p.user_id = v_uid
    FOR UPDATE;

    v_stage_key := 'ch' || p_chapter_id::TEXT || '_s' || p_stage_number::TEXT;
    v_chest_key := 'chest_' || v_stage_key;

    IF COALESCE((v_row.stage_stars ->> v_stage_key)::INTEGER, 0) < 1 THEN
        RAISE EXCEPTION 'Chest % is locked: complete stage % in chapter % first',
            v_chest_key, p_stage_number, p_chapter_id;
    END IF;

    IF v_chest_key = ANY(v_row.claimed_chests) THEN
        SELECT COALESCE(up.coins, 0) INTO v_new_coins
        FROM public.user_progress up
        WHERE up.user_id = v_uid;

        RETURN jsonb_build_object(
            'ok', TRUE,
            'already_claimed', TRUE,
            'chest_key', v_chest_key,
            'coins_awarded', 0,
            'new_coins', COALESCE(v_new_coins, 0)
        );
    END IF;

    v_coins := CASE p_stage_number
        WHEN 4 THEN 250
        WHEN 7 THEN 350
        WHEN 10 THEN 500
        ELSE 0
    END;

    UPDATE public.conquest_campaign_progress p
    SET claimed_chests = array_append(p.claimed_chests, v_chest_key),
        updated_at = NOW()
    WHERE p.user_id = v_uid;

    INSERT INTO public.user_progress (user_id)
    VALUES (v_uid)
    ON CONFLICT (user_id) DO NOTHING;

    IF v_coins > 0 THEN
        UPDATE public.user_progress up
        SET coins = COALESCE(up.coins, 0) + v_coins,
            updated_at = NOW()
        WHERE up.user_id = v_uid
        RETURNING up.coins INTO v_new_coins;
    END IF;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'already_claimed', FALSE,
        'chest_key', v_chest_key,
        'coins_awarded', v_coins,
        'new_coins', COALESCE(v_new_coins, 0)
    );
END;
$$;
-- Effective permission history for public.claim_conquest_chest:
--   [025b_conquest_campaign_rpcs.sql] REVOKE ALL ON FUNCTION public.claim_conquest_chest(INTEGER, INTEGER) FROM PUBLIC, anon;
--   [025b_conquest_campaign_rpcs.sql] GRANT EXECUTE ON FUNCTION public.claim_conquest_chest(INTEGER, INTEGER) TO authenticated, service_role;

-- Function: public.delete_own_conquest_progress | latest: 025b_conquest_campaign_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.delete_own_conquest_progress()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_deleted INTEGER := 0;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    DELETE FROM public.conquest_campaign_progress p
    WHERE p.user_id = v_uid;
    GET DIAGNOSTICS v_deleted = ROW_COUNT;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'deleted_rows', v_deleted
    );
END;
$$;
-- Effective permission history for public.delete_own_conquest_progress:
--   [025b_conquest_campaign_rpcs.sql] REVOKE ALL ON FUNCTION public.delete_own_conquest_progress() FROM PUBLIC, anon;
--   [025b_conquest_campaign_rpcs.sql] GRANT EXECUTE ON FUNCTION public.delete_own_conquest_progress() TO authenticated, service_role;

-- Function: public.delete_own_puzzle_oasis_progress | latest: 028a_multi_mode_puzzles_and_oasis.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.delete_own_puzzle_oasis_progress()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    DELETE FROM public.puzzle_oasis_progress p
    WHERE p.user_id = v_uid;

    RETURN TRUE;
END;
$$;
-- Effective permission history for public.delete_own_puzzle_oasis_progress:
--   [028a_multi_mode_puzzles_and_oasis.sql] REVOKE ALL ON FUNCTION public.delete_own_puzzle_oasis_progress() FROM PUBLIC, anon;
--   [028a_multi_mode_puzzles_and_oasis.sql] GRANT EXECUTE ON FUNCTION public.delete_own_puzzle_oasis_progress() TO authenticated, service_role;

-- Function: public.get_conquest_progress | latest: 025b_conquest_campaign_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.get_conquest_progress()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_row public.conquest_campaign_progress%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    SELECT p.* INTO v_row
    FROM public.conquest_campaign_progress p
    WHERE p.user_id = v_uid;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'highest_chapter_unlocked', 1,
            'stage_stars', '{}'::jsonb,
            'stage_best_scores', '{}'::jsonb,
            'claimed_chests', '[]'::jsonb,
            'unlocked_titles', '[]'::jsonb,
            'unlocked_frames', '[]'::jsonb,
            'unlocked_scrolls', '[]'::jsonb,
            'total_campaign_stars', 0
        );
    END IF;

    RETURN jsonb_build_object(
        'highest_chapter_unlocked', v_row.highest_chapter_unlocked,
        'stage_stars', v_row.stage_stars,
        'stage_best_scores', v_row.stage_best_scores,
        'claimed_chests', to_jsonb(v_row.claimed_chests),
        'unlocked_titles', to_jsonb(v_row.unlocked_titles),
        'unlocked_frames', to_jsonb(v_row.unlocked_frames),
        'unlocked_scrolls', to_jsonb(v_row.unlocked_scrolls),
        'total_campaign_stars', v_row.total_campaign_stars,
        'updated_at', v_row.updated_at
    );
END;
$$;
-- Effective permission history for public.get_conquest_progress:
--   [025b_conquest_campaign_rpcs.sql] REVOKE ALL ON FUNCTION public.get_conquest_progress() FROM PUBLIC, anon;
--   [025b_conquest_campaign_rpcs.sql] GRANT EXECUTE ON FUNCTION public.get_conquest_progress() TO authenticated, service_role;

-- Function: public.get_my_puzzle_oasis_progress | latest: 028a_multi_mode_puzzles_and_oasis.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.get_my_puzzle_oasis_progress()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_row public.puzzle_oasis_progress%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    SELECT p.* INTO v_row
    FROM public.puzzle_oasis_progress p
    WHERE p.user_id = v_uid;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'user_id', v_uid,
            'highest_unlocked_stage', 1,
            'completed_stages', '{}'::jsonb,
            'total_puzzles_solved', 0,
            'daily_puzzle_streak', 0,
            'last_daily_puzzle_date', NULL,
            'total_stars', 0
        );
    END IF;

    RETURN to_jsonb(v_row);
END;
$$;
-- Effective permission history for public.get_my_puzzle_oasis_progress:
--   [028a_multi_mode_puzzles_and_oasis.sql] REVOKE ALL ON FUNCTION public.get_my_puzzle_oasis_progress() FROM PUBLIC, anon;
--   [028a_multi_mode_puzzles_and_oasis.sql] GRANT EXECUTE ON FUNCTION public.get_my_puzzle_oasis_progress() TO authenticated, service_role;

-- Function: public.purchase_store_item | latest: 016_dynamic_cms_store_and_hardening.sql | redefinitions: 2 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.purchase_store_item(p_user_id UUID, p_item_id TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_item RECORD;
    v_user RECORD;
BEGIN
    IF v_uid IS NULL OR p_user_id IS NULL OR v_uid <> p_user_id THEN
        RETURN jsonb_build_object('success', false, 'error', 'غير مصرح بإتمام الشراء إلا لصاحب الحساب');
    END IF;

    SELECT * INTO v_item
    FROM public.store_items s
    WHERE s.id = p_item_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'العنصر غير موجود في المتجر');
    END IF;

    IF NOT COALESCE(v_item.is_visible, TRUE) THEN
        RETURN jsonb_build_object('success', false, 'error', 'هذا العنصر مخفي حالياً عن الشراء');
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.user_inventory ui
        WHERE ui.user_id = v_uid AND ui.item_id = p_item_id
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'تمتلك هذا العنصر مسبقاً');
    END IF;

    SELECT up.coins, up.gems, up.player_level
    INTO v_user
    FROM public.user_progress up
    WHERE up.user_id = v_uid
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'لم يتم العثور على ملف تقدم اللاعب');
    END IF;

    IF COALESCE(v_user.player_level, 1) < COALESCE(v_item.min_level, 1) THEN
        RETURN jsonb_build_object('success', false, 'error', 'مستواك الحالي أقل من المستوى المطلوب');
    END IF;

    IF COALESCE(v_user.coins, 0) < COALESCE(v_item.price_coins, 0)
       OR COALESCE(v_user.gems, 0) < COALESCE(v_item.price_gems, 0) THEN
        RETURN jsonb_build_object('success', false, 'error', 'رصيد الدنانير أو الياقوت غير كافٍ');
    END IF;

    UPDATE public.user_progress up
    SET coins = COALESCE(up.coins, 0) - COALESCE(v_item.price_coins, 0),
        gems = COALESCE(up.gems, 0) - COALESCE(v_item.price_gems, 0),
        updated_at = NOW()
    WHERE up.user_id = v_uid;

    INSERT INTO public.user_inventory (user_id, item_id)
    VALUES (v_uid, p_item_id);

    RETURN jsonb_build_object(
        'success', true,
        'remaining_coins', COALESCE(v_user.coins, 0) - COALESCE(v_item.price_coins, 0),
        'remaining_gems', COALESCE(v_user.gems, 0) - COALESCE(v_item.price_gems, 0)
    );
END;
$$;
-- Effective permission history for public.purchase_store_item:
--   [009_glory_and_store.sql] GRANT EXECUTE ON FUNCTION public.purchase_store_item(UUID, TEXT) TO authenticated, service_role;
--   [016_dynamic_cms_store_and_hardening.sql] REVOKE ALL ON FUNCTION public.purchase_store_item(UUID, TEXT) FROM PUBLIC;
--   [016_dynamic_cms_store_and_hardening.sql] GRANT EXECUTE ON FUNCTION public.purchase_store_item(UUID, TEXT) TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.purchase_store_item(uuid, text) FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.purchase_store_item(uuid, text) TO authenticated, service_role;

-- Function: public.record_conquest_stage_result | latest: 025b_conquest_campaign_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.record_conquest_stage_result(
    p_chapter_id INTEGER,
    p_stage_number INTEGER,
    p_stars INTEGER,
    p_score INTEGER,
    p_client_event_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_event_id TEXT := BTRIM(COALESCE(p_client_event_id, ''));
    v_row public.conquest_campaign_progress%ROWTYPE;
    v_stage_key TEXT;
    v_prev_stage_key TEXT;
    v_prev_boss_key TEXT;
    v_level_overrides JSONB := '{}'::jsonb;
    v_prev_idx INTEGER;
    v_prev_status TEXT;
    v_prev_chapter_stars INTEGER := 0;
    v_curr_chapter_stars INTEGER := 0;
    v_old_stars INTEGER := 0;
    v_new_stars INTEGER := 0;
    v_old_score INTEGER := 0;
    v_new_score INTEGER := 0;
    v_score_delta INTEGER := 0;
    v_coins_awarded INTEGER := 0;
    v_new_coins INTEGER := 0;
    v_new_title TEXT := NULL;
    v_new_scroll TEXT := NULL;
    v_new_frame TEXT := NULL;
    v_highest_ch INTEGER := 1;
    v_total_stars INTEGER := 0;
    v_new_events TEXT[];
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_chapter_id IS NULL OR p_chapter_id < 1 OR p_chapter_id > 10 THEN
        RAISE EXCEPTION 'Invalid chapter_id: % (must be 1..10)', p_chapter_id;
    END IF;

    IF p_stage_number IS NULL OR p_stage_number < 1 OR p_stage_number > 10 THEN
        RAISE EXCEPTION 'Invalid stage_number: % (must be 1..10)', p_stage_number;
    END IF;

    IF p_stars IS NULL OR p_stars < 0 OR p_stars > 3 THEN
        RAISE EXCEPTION 'Invalid stars: % (must be 0..3)', p_stars;
    END IF;

    IF p_score IS NULL OR p_score < 0 OR p_score > 10000 THEN
        RAISE EXCEPTION 'Invalid score: % (must be 0..10000)', p_score;
    END IF;

    IF v_event_id = '' OR length(v_event_id) > 120 THEN
        RAISE EXCEPTION 'Valid p_client_event_id is required for idempotency';
    END IF;

    -- Ensure row exists and lock FOR UPDATE to serialize concurrent submissions
    INSERT INTO public.conquest_campaign_progress (user_id)
    VALUES (v_uid)
    ON CONFLICT (user_id) DO NOTHING;

    SELECT p.* INTO v_row
    FROM public.conquest_campaign_progress p
    WHERE p.user_id = v_uid
    FOR UPDATE;

    -- Idempotent replay protection
    IF v_event_id = ANY(v_row.processed_event_ids) THEN
        SELECT COALESCE(up.coins, 0) INTO v_new_coins
        FROM public.user_progress up
        WHERE up.user_id = v_uid;

        RETURN jsonb_build_object(
            'ok', TRUE,
            'idempotent_replay', TRUE,
            'coins_awarded', 0,
            'new_coins', COALESCE(v_new_coins, 0),
            'highest_chapter_unlocked', v_row.highest_chapter_unlocked,
            'total_campaign_stars', v_row.total_campaign_stars,
            'stage_stars', v_row.stage_stars
        );
    END IF;

    -- Strict Chapter Gate: Chapter C > 1 requires Boss 10 (>= 1 star) + >= 18/30 stars in C-1
    IF p_chapter_id > 1 THEN
        v_prev_boss_key := 'ch' || (p_chapter_id - 1)::TEXT || '_s10';
        SELECT COALESCE(SUM(
            COALESCE((v_row.stage_stars ->> ('ch' || (p_chapter_id - 1)::TEXT || '_s' || s::TEXT))::INTEGER, 0)
        ), 0)
        INTO v_prev_chapter_stars
        FROM generate_series(1, 10) AS s;

        IF COALESCE((v_row.stage_stars ->> v_prev_boss_key)::INTEGER, 0) < 1
           OR v_prev_chapter_stars < 18 THEN
            RAISE EXCEPTION 'Chapter % is locked: requires Boss 10 completion and >= 18 stars in chapter %',
                p_chapter_id, (p_chapter_id - 1);
        END IF;
    END IF;

    -- Strict Sequential Stage Gate: Stage N > 1 requires previous non-hidden Stage (>= 1 star)
    -- Automatically honors 024 CMS hidden level_overrides so players never hit a dead end.
    IF p_stage_number > 1 THEN
        SELECT COALESCE(qc.level_overrides, '{}'::jsonb)
        INTO v_level_overrides
        FROM public.quiz_categories qc
        WHERE qc.id = 'campaign_ch' || p_chapter_id::TEXT;

        FOR v_prev_idx IN REVERSE (p_stage_number - 1)..1 LOOP
            v_prev_status := COALESCE(v_level_overrides -> v_prev_idx::TEXT ->> 'status', 'open');
            IF v_prev_status = 'hidden' THEN
                CONTINUE;
            END IF;
            v_prev_stage_key := 'ch' || p_chapter_id::TEXT || '_s' || v_prev_idx::TEXT;
            IF COALESCE((v_row.stage_stars ->> v_prev_stage_key)::INTEGER, 0) < 1 THEN
                RAISE EXCEPTION 'Stage % in chapter % is locked: complete stage % first',
                    p_stage_number, p_chapter_id, v_prev_idx;
            END IF;
            EXIT;
        END LOOP;
    END IF;

    v_stage_key := 'ch' || p_chapter_id::TEXT || '_s' || p_stage_number::TEXT;
    v_old_stars := COALESCE((v_row.stage_stars ->> v_stage_key)::INTEGER, 0);
    v_new_stars := GREATEST(v_old_stars, p_stars);
    v_old_score := COALESCE((v_row.stage_best_scores ->> v_stage_key)::INTEGER, 0);
    v_new_score := GREATEST(v_old_score, p_score);
    v_score_delta := GREATEST(0, v_new_score - v_old_score);

    -- Fair Anti-Inflation Economy (100% unified with ConquestCampaignService):
    --  * First pass (>=1 star):
    --      - Normal stages (1..4, 6..9): 1★=50, 2★=75, 3★=100
    --      - Boss stages (5, 10):        1★=80, 2★=110, 3★=150
    --  * Upgrading an already cleared stage (1★/2★ -> 3★) once only: +30 coins
    --  * Replaying an already 3★ stage: 0 coins
    IF v_old_stars = 0 AND v_new_stars >= 1 THEN
        IF p_stage_number IN (5, 10) THEN
            v_coins_awarded := CASE v_new_stars
                WHEN 3 THEN 150
                WHEN 2 THEN 110
                ELSE 80
            END;
        ELSE
            v_coins_awarded := CASE v_new_stars
                WHEN 3 THEN 100
                WHEN 2 THEN 75
                ELSE 50
            END;
        END IF;
    ELSIF v_old_stars >= 1 AND v_old_stars < 3 AND v_new_stars = 3 THEN
        v_coins_awarded := 30;
    END IF;

    IF v_new_stars > 0 THEN
        v_row.stage_stars := jsonb_set(v_row.stage_stars, ARRAY[v_stage_key], to_jsonb(v_new_stars), TRUE);
    END IF;
    IF v_new_score > 0 THEN
        v_row.stage_best_scores := jsonb_set(v_row.stage_best_scores, ARRAY[v_stage_key], to_jsonb(v_new_score), TRUE);
    END IF;

    -- Exclusive Boss 5 & Boss 10 historical title + conquest scroll (Set Union)
    IF v_new_stars >= 1 AND p_stage_number IN (5, 10) THEN
        v_new_title := 'title_conquest_ch' || p_chapter_id::TEXT || '_b' || p_stage_number::TEXT;
        v_new_scroll := 'scroll_conquest_ch' || p_chapter_id::TEXT || '_b' || p_stage_number::TEXT;
        IF NOT (v_new_title = ANY(v_row.unlocked_titles)) THEN
            v_row.unlocked_titles := array_append(v_row.unlocked_titles, v_new_title);
        END IF;
        IF NOT (v_new_scroll = ANY(v_row.unlocked_scrolls)) THEN
            v_row.unlocked_scrolls := array_append(v_row.unlocked_scrolls, v_new_scroll);
        END IF;
    END IF;

    -- Recalculate current chapter stars & total stars
    SELECT COALESCE(SUM(
        COALESCE((v_row.stage_stars ->> ('ch' || p_chapter_id::TEXT || '_s' || s::TEXT))::INTEGER, 0)
    ), 0)
    INTO v_curr_chapter_stars
    FROM generate_series(1, 10) AS s;

    -- Chapter 30/30 mastery exclusive architectural frame
    IF v_curr_chapter_stars >= 30 THEN
        v_new_frame := 'frame_conquest_ch' || p_chapter_id::TEXT;
        IF NOT (v_new_frame = ANY(v_row.unlocked_frames)) THEN
            v_row.unlocked_frames := array_append(v_row.unlocked_frames, v_new_frame);
        END IF;
    END IF;

    -- Unlock next chapter if Boss 10 is passed AND >= 18/30 chapter stars
    v_highest_ch := v_row.highest_chapter_unlocked;
    IF COALESCE((v_row.stage_stars ->> ('ch' || p_chapter_id::TEXT || '_s10'))::INTEGER, 0) >= 1
       AND v_curr_chapter_stars >= 18 THEN
        v_highest_ch := GREATEST(v_highest_ch, LEAST(10, p_chapter_id + 1));
    END IF;

    SELECT COALESCE(SUM((val)::INTEGER), 0)
    INTO v_total_stars
    FROM jsonb_each_text(v_row.stage_stars) AS kv(k, val);

    -- Keep bounded rolling window of last 200 idempotency keys
    v_new_events := array_append(v_row.processed_event_ids, v_event_id);
    IF array_length(v_new_events, 1) > 200 THEN
        v_new_events := v_new_events[(array_length(v_new_events, 1) - 199):array_length(v_new_events, 1)];
    END IF;

    UPDATE public.conquest_campaign_progress p
    SET highest_chapter_unlocked = v_highest_ch,
        stage_stars = v_row.stage_stars,
        stage_best_scores = v_row.stage_best_scores,
        unlocked_titles = v_row.unlocked_titles,
        unlocked_frames = v_row.unlocked_frames,
        unlocked_scrolls = v_row.unlocked_scrolls,
        processed_event_ids = v_new_events,
        total_campaign_stars = v_total_stars,
        updated_at = NOW()
    WHERE p.user_id = v_uid;

    -- Ensure user_progress row exists so brand-new players never drop first conquest coins
    INSERT INTO public.user_progress (user_id)
    VALUES (v_uid)
    ON CONFLICT (user_id) DO NOTHING;

    IF v_coins_awarded > 0 THEN
        UPDATE public.user_progress up
        SET coins = COALESCE(up.coins, 0) + v_coins_awarded,
            updated_at = NOW()
        WHERE up.user_id = v_uid
        RETURNING up.coins INTO v_new_coins;
    ELSE
        SELECT COALESCE(up.coins, 0) INTO v_new_coins
        FROM public.user_progress up
        WHERE up.user_id = v_uid;
    END IF;

    -- Safely mirror unlocked conquest items into user_inventory if present in store_items
    IF v_new_title IS NOT NULL AND EXISTS (SELECT 1 FROM public.store_items si WHERE si.id = v_new_title) THEN
        INSERT INTO public.user_inventory (user_id, item_id)
        VALUES (v_uid, v_new_title)
        ON CONFLICT (user_id, item_id) DO NOTHING;
    END IF;

    IF v_new_frame IS NOT NULL AND EXISTS (SELECT 1 FROM public.store_items si WHERE si.id = v_new_frame) THEN
        INSERT INTO public.user_inventory (user_id, item_id)
        VALUES (v_uid, v_new_frame)
        ON CONFLICT (user_id, item_id) DO NOTHING;
    END IF;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'idempotent_replay', FALSE,
        'chapter_id', p_chapter_id,
        'stage_number', p_stage_number,
        'stars', v_new_stars,
        'score_delta', v_score_delta,
        'coins_awarded', v_coins_awarded,
        'new_coins', COALESCE(v_new_coins, 0),
        'unlocked_title', v_new_title,
        'unlocked_scroll', v_new_scroll,
        'unlocked_frame', v_new_frame,
        'chapter_stars', v_curr_chapter_stars,
        'highest_chapter_unlocked', v_highest_ch,
        'total_campaign_stars', v_total_stars
    );
END;
$$;
-- Effective permission history for public.record_conquest_stage_result:
--   [025b_conquest_campaign_rpcs.sql] REVOKE ALL ON FUNCTION public.record_conquest_stage_result(INTEGER, INTEGER, INTEGER, INTEGER, TEXT) FROM PUBLIC, anon;
--   [025b_conquest_campaign_rpcs.sql] GRANT EXECUTE ON FUNCTION public.record_conquest_stage_result(INTEGER, INTEGER, INTEGER, INTEGER, TEXT) TO authenticated, service_role;

-- Function: public.sync_puzzle_oasis_progress | latest: 028a_multi_mode_puzzles_and_oasis.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.sync_puzzle_oasis_progress(
    p_highest_unlocked_stage INTEGER DEFAULT 1,
    p_completed_stages JSONB DEFAULT '{}'::jsonb,
    p_total_puzzles_solved INTEGER DEFAULT 0,
    p_daily_puzzle_streak INTEGER DEFAULT 0,
    p_last_daily_puzzle_date DATE DEFAULT NULL,
    p_total_stars INTEGER DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_stage INTEGER := GREATEST(1, LEAST(500, COALESCE(p_highest_unlocked_stage, 1)));
    v_solved INTEGER := GREATEST(0, COALESCE(p_total_puzzles_solved, 0));
    v_streak INTEGER := GREATEST(0, COALESCE(p_daily_puzzle_streak, 0));
    v_incoming JSONB := CASE
        WHEN p_completed_stages IS NOT NULL AND jsonb_typeof(p_completed_stages) = 'object'
            THEN p_completed_stages
        ELSE '{}'::jsonb
    END;
    v_existing public.puzzle_oasis_progress%ROWTYPE;
    v_merged_stages JSONB := '{}'::jsonb;
    v_computed_stars INTEGER := 0;
    v_next_streak INTEGER := 0;
    v_next_daily_date DATE := NULL;
    v_row public.puzzle_oasis_progress%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Cap JSON payload size defensively (< 32 KB)
    IF octet_length(v_incoming::text) > 32768 THEN
        RAISE EXCEPTION 'Completed stages payload exceeds maximum size';
    END IF;

    -- Atomic first-sync initialization eliminates 23505 duplicate key race under concurrent syncs
    INSERT INTO public.puzzle_oasis_progress (user_id)
    VALUES (v_uid)
    ON CONFLICT (user_id) DO NOTHING;

    SELECT p.* INTO v_existing
    FROM public.puzzle_oasis_progress p
    WHERE p.user_id = v_uid
    FOR UPDATE;

    -- Merge stage map clamping every stage's stars strictly to 0..3 and taking MIN positive best_ms
    SELECT COALESCE(
        jsonb_object_agg(
            k,
            jsonb_build_object(
                'stars', LEAST(
                    3,
                    GREATEST(
                        0,
                        LEAST(3, GREATEST(0, COALESCE((v_existing.completed_stages -> k ->> 'stars')::INTEGER, 0))),
                        LEAST(3, GREATEST(0, COALESCE((v_incoming -> k ->> 'stars')::INTEGER, 0)))
                    )
                ),
                'best_ms', CASE
                    WHEN LEAST(
                        COALESCE(NULLIF(GREATEST(0, COALESCE((v_existing.completed_stages -> k ->> 'best_ms')::INTEGER, 0)), 0), 2147483647),
                        COALESCE(NULLIF(GREATEST(0, COALESCE((v_incoming -> k ->> 'best_ms')::INTEGER, 0)), 0), 2147483647)
                    ) >= 2147483647 THEN 0
                    ELSE LEAST(
                        COALESCE(NULLIF(GREATEST(0, COALESCE((v_existing.completed_stages -> k ->> 'best_ms')::INTEGER, 0)), 0), 2147483647),
                        COALESCE(NULLIF(GREATEST(0, COALESCE((v_incoming -> k ->> 'best_ms')::INTEGER, 0)), 0), 2147483647)
                    )
                END
            )
        ),
        '{}'::jsonb
    )
    INTO v_merged_stages
    FROM (
        SELECT key AS k FROM jsonb_object_keys(v_existing.completed_stages) AS key
        UNION
        SELECT key AS k FROM jsonb_object_keys(v_incoming) AS key
    ) all_keys;

    -- Recompute total_stars directly from v_merged_stages so multi-device merges never drift
    SELECT COALESCE(SUM(LEAST(3, GREATEST(0, COALESCE((stage_val ->> 'stars')::INTEGER, 0)))), 0)
    INTO v_computed_stars
    FROM jsonb_each(v_merged_stages) AS stage_entry(stage_key, stage_val);

    -- Date-aware daily_puzzle_streak merge (allows streak reset on a newer date after missed days)
    IF p_last_daily_puzzle_date IS NOT NULL
       AND (v_existing.last_daily_puzzle_date IS NULL OR p_last_daily_puzzle_date > v_existing.last_daily_puzzle_date) THEN
        v_next_daily_date := p_last_daily_puzzle_date;
        v_next_streak := v_streak;
    ELSIF p_last_daily_puzzle_date IS NOT NULL
       AND v_existing.last_daily_puzzle_date IS NOT NULL
       AND p_last_daily_puzzle_date = v_existing.last_daily_puzzle_date THEN
        v_next_daily_date := v_existing.last_daily_puzzle_date;
        v_next_streak := GREATEST(v_existing.daily_puzzle_streak, v_streak);
    ELSE
        v_next_daily_date := v_existing.last_daily_puzzle_date;
        v_next_streak := v_existing.daily_puzzle_streak;
    END IF;

    UPDATE public.puzzle_oasis_progress p
    SET highest_unlocked_stage = GREATEST(p.highest_unlocked_stage, v_stage),
        completed_stages = v_merged_stages,
        total_puzzles_solved = GREATEST(p.total_puzzles_solved, v_solved),
        daily_puzzle_streak = v_next_streak,
        last_daily_puzzle_date = v_next_daily_date,
        total_stars = v_computed_stars,
        updated_at = NOW()
    WHERE p.user_id = v_uid
    RETURNING * INTO v_row;

    RETURN to_jsonb(v_row);
END;
$$;
-- Effective permission history for public.sync_puzzle_oasis_progress:
--   [028a_multi_mode_puzzles_and_oasis.sql] REVOKE ALL ON FUNCTION public.sync_puzzle_oasis_progress(INTEGER, JSONB, INTEGER, INTEGER, DATE, INTEGER) FROM PUBLIC, anon;
--   [028a_multi_mode_puzzles_and_oasis.sql] GRANT EXECUTE ON FUNCTION public.sync_puzzle_oasis_progress(INTEGER, JSONB, INTEGER, INTEGER, DATE, INTEGER) TO authenticated, service_role;

-- Function: public.trg_fn_guard_store_item_delete | latest: 016_dynamic_cms_store_and_hardening.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.trg_fn_guard_store_item_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM public.user_inventory ui
        WHERE ui.item_id = OLD.id
    ) THEN
        RAISE EXCEPTION 'Cannot delete store item (%) because players own it; set is_visible = FALSE instead', OLD.id;
    END IF;
    RETURN OLD;
END;
$$;
-- Effective permission history for public.trg_fn_guard_store_item_delete:
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.trg_fn_guard_store_item_delete() FROM PUBLIC, anon, authenticated;

-- Function: public.trg_fn_guard_user_inventory_insert | latest: 033_anti_tamper_economic_guards_and_rpcs.sql | redefinitions: 1 | security_definer: False | search_path: True
CREATE OR REPLACE FUNCTION public.trg_fn_guard_user_inventory_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public, auth
AS $$
#variable_conflict use_column
BEGIN
    IF current_user IN ('postgres', 'supabase_admin', 'service_role') THEN
        RETURN NEW;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.user_inventory ui
        WHERE ui.user_id = NEW.user_id
          AND ui.item_id = NEW.item_id
    ) THEN
        RETURN NEW;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.store_items si
        WHERE si.id = NEW.item_id
          AND si.is_visible = TRUE
          AND COALESCE(si.price_coins, 0) = 0
          AND COALESCE(si.price_gems, 0) = 0
    ) THEN
        RETURN NEW;
    END IF;

    RAISE EXCEPTION 'Direct insertion of paid or locked store item (%) is forbidden; use purchase_store_item RPC',
        NEW.item_id
        USING ERRCODE = '42501';
END;
$$;
-- Effective permission history for public.trg_fn_guard_user_inventory_insert:
--   [033_anti_tamper_economic_guards_and_rpcs.sql] REVOKE ALL ON FUNCTION public.trg_fn_guard_user_inventory_insert() FROM PUBLIC;
--   [033_anti_tamper_economic_guards_and_rpcs.sql] GRANT EXECUTE ON FUNCTION public.trg_fn_guard_user_inventory_insert() TO authenticated, service_role;

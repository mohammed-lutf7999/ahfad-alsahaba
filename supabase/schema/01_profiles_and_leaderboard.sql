-- ============================================================================
-- AUTO-GENERATED CANONICAL SCHEMA REFERENCE — DO NOT EDIT MANUALLY!
-- Domain: 01_profiles_and_leaderboard.sql (ملفات اللاعبين، لوحة الشرف، ودليل اللاعبين)
-- Source: supabase/migrations/001..034 (42 migrations)
-- Generator: python tools/export_supabase_schema.py
-- Summary: 3 tables | 8 RLS policies | 9 indexes | 4 triggers | 8 functions
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. TABLES & COLUMN/CONSTRAINT EVOLUTION
-- ----------------------------------------------------------------------------

-- Table: public.leaderboard (origin: 001_create_leaderboard.sql)
CREATE TABLE IF NOT EXISTS public.leaderboard (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE UNIQUE,
    display_name TEXT NOT NULL DEFAULT 'لاعب',
    email TEXT,
    avatar_url TEXT,
    score INTEGER NOT NULL DEFAULT 0,
    country_code TEXT DEFAULT 'XX',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
-- Effective ALTERs for public.leaderboard:
--   [001_create_leaderboard.sql]
ALTER TABLE public.leaderboard ENABLE ROW LEVEL SECURITY;
--   [008_multiplayer_rock_solid_fix.sql]
ALTER TABLE public.leaderboard ADD COLUMN IF NOT EXISTS trophies INTEGER DEFAULT 1000;
--   [008_multiplayer_rock_solid_fix.sql]
ALTER TABLE public.leaderboard ADD COLUMN IF NOT EXISTS wins_count INTEGER DEFAULT 0;
--   [008_multiplayer_rock_solid_fix.sql]
ALTER TABLE public.leaderboard ADD COLUMN IF NOT EXISTS matches_count INTEGER DEFAULT 0;
--   [009_glory_and_store.sql]
ALTER TABLE public.leaderboard
ADD COLUMN IF NOT EXISTS player_level INT DEFAULT 1,
ADD COLUMN IF NOT EXISTS player_title TEXT DEFAULT 'طالب علم',
ADD COLUMN IF NOT EXISTS arena_id INT DEFAULT 2,
ADD COLUMN IF NOT EXISTS arena_name TEXT DEFAULT 'ميدان بدر الكبرى',
ADD COLUMN IF NOT EXISTS equipped_frame TEXT DEFAULT 'frame_wood';

-- Table: public.user_progress (origin: 002_create_user_progress.sql)
CREATE TABLE IF NOT EXISTS public.user_progress (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE UNIQUE,
    display_name TEXT NOT NULL DEFAULT 'لاعب',
    avatar_index INTEGER DEFAULT 0,
    total_score INTEGER NOT NULL DEFAULT 0,
    high_score INTEGER NOT NULL DEFAULT 0,
    category_progress JSONB DEFAULT '{}'::jsonb,
    level_stars JSONB DEFAULT '{}'::jsonb,
    level_scores JSONB DEFAULT '{}'::jsonb,
    achievement_progress JSONB DEFAULT '{}'::jsonb,
    current_streak INTEGER DEFAULT 0,
    total_days_played INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
-- Effective ALTERs for public.user_progress:
--   [002_create_user_progress.sql]
ALTER TABLE public.user_progress ENABLE ROW LEVEL SECURITY;
--   [009_glory_and_store.sql]
ALTER TABLE public.user_progress
ADD COLUMN IF NOT EXISTS player_level INT DEFAULT 1,
ADD COLUMN IF NOT EXISTS player_title TEXT DEFAULT 'طالب علم',
ADD COLUMN IF NOT EXISTS current_level_xp INT DEFAULT 0,
ADD COLUMN IF NOT EXISTS next_level_xp INT DEFAULT 250,
ADD COLUMN IF NOT EXISTS coins INT DEFAULT 100,
ADD COLUMN IF NOT EXISTS gems INT DEFAULT 10,
ADD COLUMN IF NOT EXISTS win_streak INT DEFAULT 0,
ADD COLUMN IF NOT EXISTS equipped_theme TEXT DEFAULT 'andalusian_gold',
ADD COLUMN IF NOT EXISTS equipped_frame TEXT DEFAULT 'frame_wood';
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.user_progress
    ADD COLUMN IF NOT EXISTS daily_habit_summary JSONB NOT NULL DEFAULT '{}'::jsonb;

-- Table: public.player_directory (origin: 015_app_control_and_messages.sql)
CREATE TABLE IF NOT EXISTS public.player_directory (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
    player_code TEXT NOT NULL UNIQUE CHECK (player_code ~ '^SAH-[A-Z0-9]{4,8}$' AND LENGTH(player_code) BETWEEN 8 AND 12),
    display_name TEXT NOT NULL DEFAULT 'لاعب',
    email TEXT,
    trophies INTEGER NOT NULL DEFAULT 1000,
    player_level INTEGER NOT NULL DEFAULT 1,
    total_score INTEGER NOT NULL DEFAULT 0,
    platform TEXT NOT NULL DEFAULT 'android',
    app_version TEXT NOT NULL DEFAULT '1.0.17',
    version_code INTEGER NOT NULL DEFAULT 18,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- Effective ALTERs for public.player_directory:
--   [015_app_control_and_messages.sql]
ALTER TABLE public.player_directory ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 2. ACTIVE RLS POLICIES
-- ----------------------------------------------------------------------------

-- Policy: "Anyone can view leaderboard" ON public.leaderboard (latest: 001_create_leaderboard.sql)
CREATE POLICY "Anyone can view leaderboard" ON public.leaderboard
    FOR SELECT USING (true);

-- Policy: "Users can delete own score" ON public.leaderboard (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Users can delete own score"
    ON public.leaderboard
    USING ((SELECT auth.uid()) = user_id);

-- Policy: "Users can insert own score" ON public.leaderboard (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Users can insert own score"
    ON public.leaderboard
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- Policy: "Users can update own score" ON public.leaderboard (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Users can update own score"
    ON public.leaderboard
    USING ((SELECT auth.uid()) = user_id);

-- Policy: "Anyone can view user progress" ON public.user_progress (latest: 006_add_seed_column.sql)
CREATE POLICY "Anyone can view user progress" ON public.user_progress FOR SELECT USING (true);

-- Policy: "Users can delete own progress" ON public.user_progress (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Users can delete own progress"
    ON public.user_progress
    USING ((SELECT auth.uid()) = user_id);

-- Policy: "Users can insert own progress" ON public.user_progress (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Users can insert own progress"
    ON public.user_progress
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- Policy: "Users can update own progress" ON public.user_progress (latest: 032_advisors_rls_initplan_and_search_path_fix.sql)
ALTER POLICY "Users can update own progress"
    ON public.user_progress
    USING ((SELECT auth.uid()) = user_id);

-- ----------------------------------------------------------------------------
-- 3. ACTIVE INDEXES
-- ----------------------------------------------------------------------------

-- Index: idx_leaderboard_arena_id ON public.leaderboard (origin: 009_glory_and_store.sql)
CREATE INDEX IF NOT EXISTS idx_leaderboard_arena_id ON public.leaderboard(arena_id DESC, trophies DESC);

-- Index: idx_leaderboard_player_level ON public.leaderboard (origin: 009_glory_and_store.sql)
CREATE INDEX IF NOT EXISTS idx_leaderboard_player_level ON public.leaderboard(player_level DESC);

-- Index: idx_leaderboard_score ON public.leaderboard (origin: 001_create_leaderboard.sql)
CREATE INDEX IF NOT EXISTS idx_leaderboard_score ON public.leaderboard(score DESC);

-- Index: idx_leaderboard_trophies ON public.leaderboard (origin: 008_multiplayer_rock_solid_fix.sql)
CREATE INDEX IF NOT EXISTS idx_leaderboard_trophies ON public.leaderboard(trophies DESC);

-- Index: idx_leaderboard_user_id ON public.leaderboard (origin: 001_create_leaderboard.sql)
CREATE INDEX IF NOT EXISTS idx_leaderboard_user_id ON public.leaderboard(user_id);

-- Index: idx_user_progress_user_id ON public.user_progress (origin: 002_create_user_progress.sql)
CREATE INDEX IF NOT EXISTS idx_user_progress_user_id ON public.user_progress(user_id);

-- Index: idx_player_directory_email_lower ON public.player_directory (origin: 015_app_control_and_messages.sql)
CREATE INDEX IF NOT EXISTS idx_player_directory_email_lower
    ON public.player_directory (LOWER(email))
    WHERE email IS NOT NULL;

-- Index: idx_player_directory_last_seen ON public.player_directory (origin: 015_app_control_and_messages.sql)
CREATE INDEX IF NOT EXISTS idx_player_directory_last_seen
    ON public.player_directory (last_seen_at DESC);

-- Index: idx_player_directory_name_lower ON public.player_directory (origin: 015_app_control_and_messages.sql)
CREATE INDEX IF NOT EXISTS idx_player_directory_name_lower
    ON public.player_directory (LOWER(display_name));

-- ----------------------------------------------------------------------------
-- 4. ACTIVE TRIGGERS
-- ----------------------------------------------------------------------------

-- Trigger: trg_a_guard_leaderboard_write ON public.leaderboard (latest: 033_anti_tamper_economic_guards_and_rpcs.sql)
CREATE TRIGGER trg_a_guard_leaderboard_write
            BEFORE INSERT OR UPDATE ON public.leaderboard
            FOR EACH ROW
            EXECUTE FUNCTION public.trg_fn_guard_leaderboard_write();

-- Trigger: trg_sync_leaderboard_glory ON public.leaderboard (latest: 009_glory_and_store.sql)
CREATE TRIGGER trg_sync_leaderboard_glory
BEFORE INSERT OR UPDATE OF score, trophies, player_title ON public.leaderboard
FOR EACH ROW
EXECUTE FUNCTION public.trg_fn_sync_leaderboard_glory();

-- Trigger: trg_a_guard_user_progress_write ON public.user_progress (latest: 033_anti_tamper_economic_guards_and_rpcs.sql)
CREATE TRIGGER trg_a_guard_user_progress_write
            BEFORE INSERT OR UPDATE ON public.user_progress
            FOR EACH ROW
            EXECUTE FUNCTION public.trg_fn_guard_user_progress_write();

-- Trigger: trg_sync_user_progress_level ON public.user_progress (latest: 009_glory_and_store.sql)
CREATE TRIGGER trg_sync_user_progress_level
BEFORE INSERT OR UPDATE OF total_score, player_title ON public.user_progress
FOR EACH ROW
EXECUTE FUNCTION public.trg_fn_sync_user_progress_level();

-- ----------------------------------------------------------------------------
-- 5. LATEST EFFECTIVE FUNCTIONS & RPCs
-- ----------------------------------------------------------------------------

-- Function: public.sync_daily_habit_summary | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.sync_daily_habit_summary(p_summary JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_streak INTEGER := 0;
    v_best_streak INTEGER := 0;
    v_total_days INTEGER := 0;
    v_weekly_chests INTEGER := 0;
    v_last_date TEXT := '';
    v_clean JSONB;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Unauthorized: authentication required';
    END IF;

    IF p_summary IS NULL OR jsonb_typeof(p_summary) <> 'object' THEN
        RAISE EXCEPTION 'Invalid summary payload';
    END IF;

    v_streak := LEAST(GREATEST(COALESCE((p_summary->>'streak')::integer, 0), 0), 3650);
    v_best_streak := LEAST(GREATEST(COALESCE((p_summary->>'best_streak')::integer, v_streak), v_streak), 3650);
    v_total_days := LEAST(GREATEST(COALESCE((p_summary->>'total_days')::integer, 0), 0), 3650);
    v_weekly_chests := LEAST(GREATEST(COALESCE((p_summary->>'weekly_chests')::integer, 0), 0), 1000);
    v_last_date := BTRIM(COALESCE(p_summary->>'last_date', ''));

    IF v_last_date <> '' AND v_last_date !~ '^\d{4}-\d{2}-\d{2}$' THEN
        v_last_date := '';
    END IF;

    v_clean := jsonb_build_object(
        'streak', v_streak,
        'best_streak', v_best_streak,
        'total_days', v_total_days,
        'weekly_chests', v_weekly_chests,
        'last_date', v_last_date
    );

    IF octet_length(v_clean::text) > 512 THEN
        RAISE EXCEPTION 'Summary payload exceeds 512-byte limit';
    END IF;

    UPDATE public.user_progress up
    SET daily_habit_summary = v_clean,
        updated_at = NOW()
    WHERE up.user_id = v_uid;

    RETURN jsonb_build_object('ok', TRUE, 'daily_habit_summary', v_clean);
END;
$$;
-- Effective permission history for public.sync_daily_habit_summary:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.sync_daily_habit_summary(JSONB) FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.sync_daily_habit_summary(JSONB) TO authenticated, service_role;

-- Function: public.sync_leaderboard_score_v2 | latest: 034_sync_solo_progress_and_leaderboard_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.sync_leaderboard_score_v2(
    p_score INTEGER DEFAULT 0,
    p_display_name TEXT DEFAULT NULL,
    p_country_code TEXT DEFAULT NULL,
    p_equipped_frame TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_email TEXT;
    v_avatar_url TEXT;
    v_lb public.leaderboard%ROWTYPE;
    v_has_lb BOOLEAN := FALSE;
    v_up_score INTEGER := 0;
    v_base_score INTEGER := 0;
    v_new_score INTEGER := 0;
    v_new_trophies INTEGER := 1000;
    v_calc RECORD;
    v_safe_name TEXT;
    v_safe_country TEXT;
    v_req_frame TEXT;
    v_safe_frame TEXT;
    v_frame_allowed BOOLEAN := FALSE;
    v_res_lb RECORD;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
    END IF;

    SELECT
        u.email,
        NULLIF(BTRIM(COALESCE(u.raw_user_meta_data->>'avatar_url', '')), '')
    INTO v_email, v_avatar_url
    FROM auth.users u
    WHERE u.id = v_uid;

    SELECT lb.* INTO v_lb
    FROM public.leaderboard lb
    WHERE lb.user_id = v_uid
    FOR UPDATE;
    v_has_lb := FOUND;

    SELECT COALESCE(up.total_score, 0) INTO v_up_score
    FROM public.user_progress up
    WHERE up.user_id = v_uid;

    IF v_has_lb THEN
        v_base_score := GREATEST(COALESCE(v_lb.score, 0), COALESCE(v_up_score, 0));
        v_new_score := GREATEST(
            v_base_score,
            LEAST(GREATEST(COALESCE(p_score, 0), 0), v_base_score + 5000)
        );
        v_new_trophies := GREATEST(800, COALESCE(v_lb.trophies, 1000));
    ELSE
        v_new_score := LEAST(
            GREATEST(COALESCE(p_score, 0), COALESCE(v_up_score, 0), 0),
            GREATEST(50000, COALESCE(v_up_score, 0) + 5000)
        );
        v_new_trophies := 1000;
    END IF;

    SELECT * INTO v_calc FROM public.calculate_level_and_title(v_new_score);

    v_safe_name := LEFT(
        COALESCE(
            NULLIF(BTRIM(COALESCE(p_display_name, '')), ''),
            NULLIF(BTRIM(COALESCE(v_lb.display_name, '')), ''),
            'لاعب'
        ),
        40
    );
    v_safe_country := UPPER(LEFT(
        COALESCE(
            NULLIF(BTRIM(COALESCE(p_country_code, '')), ''),
            NULLIF(BTRIM(COALESCE(v_lb.country_code, '')), ''),
            'YE'
        ),
        4
    ));

    v_req_frame := NULLIF(BTRIM(COALESCE(p_equipped_frame, '')), '');
    IF v_req_frame IS NOT NULL THEN
        v_frame_allowed := (
            v_req_frame = 'frame_wood'
            OR (v_req_frame = 'frame_copper'   AND v_calc.out_level >= 10)
            OR (v_req_frame = 'frame_bronze'   AND v_calc.out_level >= 20)
            OR (v_req_frame = 'frame_silver'   AND v_calc.out_level >= 30)
            OR (v_req_frame = 'frame_gold'     AND v_calc.out_level >= 40)
            OR (v_req_frame = 'frame_emerald'  AND v_calc.out_level >= 50)
            OR (v_req_frame = 'frame_ruby'     AND v_calc.out_level >= 60)
            OR (v_req_frame = 'frame_sapphire' AND v_calc.out_level >= 70)
            OR (v_req_frame = 'frame_platinum' AND v_calc.out_level >= 80)
            OR (v_req_frame = 'frame_diamond'  AND v_calc.out_level >= 90)
            OR EXISTS (
                SELECT 1
                FROM public.user_inventory ui
                JOIN public.store_items si ON si.id = ui.item_id
                WHERE ui.user_id = v_uid
                  AND si.category = 'frame'
                  AND (si.asset_key = v_req_frame OR si.id = v_req_frame)
            )
        );
    END IF;
    v_safe_frame := CASE
        WHEN v_frame_allowed THEN v_req_frame
        ELSE COALESCE(v_lb.equipped_frame, 'frame_wood')
    END;

    INSERT INTO public.leaderboard (
        user_id,
        display_name,
        email,
        avatar_url,
        score,
        country_code,
        trophies,
        player_level,
        player_title,
        equipped_frame,
        updated_at
    )
    VALUES (
        v_uid,
        v_safe_name,
        v_email,
        v_avatar_url,
        v_new_score,
        v_safe_country,
        v_new_trophies,
        v_calc.out_level,
        COALESCE(v_lb.player_title, v_calc.out_title),
        v_safe_frame,
        NOW()
    )
    ON CONFLICT (user_id) DO UPDATE SET
        display_name = EXCLUDED.display_name,
        email = COALESCE(EXCLUDED.email, public.leaderboard.email),
        avatar_url = COALESCE(EXCLUDED.avatar_url, public.leaderboard.avatar_url),
        score = GREATEST(public.leaderboard.score, EXCLUDED.score),
        country_code = COALESCE(NULLIF(EXCLUDED.country_code, 'XX'), public.leaderboard.country_code),
        trophies = GREATEST(800, COALESCE(public.leaderboard.trophies, 1000)),
        player_level = EXCLUDED.player_level,
        equipped_frame = EXCLUDED.equipped_frame,
        updated_at = NOW()
    RETURNING
        score,
        trophies,
        player_level,
        player_title,
        arena_id,
        arena_name,
        equipped_frame
    INTO v_res_lb;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'score', v_res_lb.score,
        'trophies', v_res_lb.trophies,
        'player_level', v_res_lb.player_level,
        'player_title', v_res_lb.player_title,
        'arena_id', v_res_lb.arena_id,
        'arena_name', v_res_lb.arena_name,
        'equipped_frame', v_res_lb.equipped_frame
    );
END;
$$;
-- Effective permission history for public.sync_leaderboard_score_v2:
--   [034_sync_solo_progress_and_leaderboard_rpcs.sql] REVOKE ALL ON FUNCTION public.sync_leaderboard_score_v2( INTEGER, TEXT, TEXT, TEXT ) FROM PUBLIC, anon;
--   [034_sync_solo_progress_and_leaderboard_rpcs.sql] GRANT EXECUTE ON FUNCTION public.sync_leaderboard_score_v2( INTEGER, TEXT, TEXT, TEXT ) TO authenticated, service_role;

-- Function: public.sync_player_directory | latest: 015_app_control_and_messages.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.sync_player_directory(
    p_player_code TEXT,
    p_display_name TEXT DEFAULT 'لاعب',
    p_trophies INTEGER DEFAULT 1000,
    p_player_level INTEGER DEFAULT 1,
    p_total_score INTEGER DEFAULT 0,
    p_platform TEXT DEFAULT 'android',
    p_app_version TEXT DEFAULT '1.0.17',
    p_version_code INTEGER DEFAULT 18
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_code TEXT := UPPER(BTRIM(COALESCE(p_player_code, '')));
    v_uid UUID := auth.uid();
    v_email TEXT := NULL;
    v_name TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_display_name), ''), 'لاعب'), 60);
    v_platform TEXT := LEFT(COALESCE(NULLIF(LOWER(BTRIM(p_platform)), ''), 'android'), 20);
    v_app_ver TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_app_version), ''), '1.0.17'), 30);
    v_trophies INTEGER := GREATEST(0, COALESCE(p_trophies, 1000));
    v_level INTEGER := GREATEST(1, LEAST(100, COALESCE(p_player_level, 1)));
    v_score INTEGER := GREATEST(0, COALESCE(p_total_score, 0));
    v_ver_code INTEGER := GREATEST(1, COALESCE(p_version_code, 18));
    v_existing_uid_row RECORD;
    v_existing_code_row RECORD;
BEGIN
    IF v_code = '' OR LENGTH(v_code) NOT BETWEEN 8 AND 12 OR v_code !~ '^SAH-[A-Z0-9]{4,8}$' THEN
        RETURN jsonb_build_object(
            'ok', FALSE,
            'error', 'Invalid player_code format (expected SAH-XXXX)'
        );
    END IF;

    IF v_uid IS NOT NULL THEN
        SELECT u.email
        INTO v_email
        FROM auth.users u
        WHERE u.id = v_uid
        LIMIT 1;

        SELECT pd.id, pd.player_code
        INTO v_existing_uid_row
        FROM public.player_directory pd
        WHERE pd.user_id = v_uid
        LIMIT 1;

        SELECT pd.id, pd.user_id
        INTO v_existing_code_row
        FROM public.player_directory pd
        WHERE pd.player_code = v_code
        LIMIT 1;

        IF v_existing_uid_row.id IS NOT NULL THEN
            -- Prevent collision if code belongs to a different authenticated user
            IF v_existing_code_row.id IS NOT NULL
               AND v_existing_code_row.id <> v_existing_uid_row.id
               AND v_existing_code_row.user_id IS NULL THEN
                DELETE FROM public.player_directory pd
                WHERE pd.id = v_existing_code_row.id
                  AND pd.user_id IS NULL;
                v_existing_code_row.id := NULL;
            END IF;

            UPDATE public.player_directory pd
            SET player_code = CASE
                    WHEN v_existing_code_row.id IS NULL OR v_existing_code_row.id = v_existing_uid_row.id THEN v_code
                    ELSE pd.player_code
                END,
                display_name = v_name,
                email = COALESCE(v_email, pd.email),
                trophies = v_trophies,
                player_level = v_level,
                total_score = v_score,
                platform = v_platform,
                app_version = v_app_ver,
                version_code = v_ver_code,
                last_seen_at = NOW(),
                updated_at = NOW()
            WHERE pd.id = v_existing_uid_row.id
            RETURNING pd.player_code INTO v_code;
        ELSIF v_existing_code_row.id IS NOT NULL AND v_existing_code_row.user_id IS NULL THEN
            -- Claim previously-guest device record on first Google sign-in
            UPDATE public.player_directory pd
            SET user_id = v_uid,
                display_name = v_name,
                email = v_email,
                trophies = v_trophies,
                player_level = v_level,
                total_score = v_score,
                platform = v_platform,
                app_version = v_app_ver,
                version_code = v_ver_code,
                last_seen_at = NOW(),
                updated_at = NOW()
            WHERE pd.id = v_existing_code_row.id;
        ELSIF v_existing_code_row.id IS NOT NULL AND v_existing_code_row.user_id <> v_uid THEN
            RETURN jsonb_build_object(
                'ok', FALSE,
                'error', 'Player code already claimed by another account'
            );
        ELSE
            INSERT INTO public.player_directory (
                user_id, player_code, display_name, email, trophies, player_level,
                total_score, platform, app_version, version_code, last_seen_at, updated_at
            )
            VALUES (
                v_uid, v_code, v_name, v_email, v_trophies, v_level,
                v_score, v_platform, v_app_ver, v_ver_code, NOW(), NOW()
            );
        END IF;
    ELSE
        -- Guest user flow: never overwrite a row already bound to an authenticated user
        SELECT pd.id, pd.user_id
        INTO v_existing_code_row
        FROM public.player_directory pd
        WHERE pd.player_code = v_code
        LIMIT 1;

        IF v_existing_code_row.id IS NOT NULL THEN
            IF v_existing_code_row.user_id IS NOT NULL THEN
                RETURN jsonb_build_object(
                    'ok', FALSE,
                    'error', 'Player code belongs to an authenticated account'
                );
            END IF;

            UPDATE public.player_directory pd
            SET display_name = v_name,
                trophies = v_trophies,
                player_level = v_level,
                total_score = v_score,
                platform = v_platform,
                app_version = v_app_ver,
                version_code = v_ver_code,
                last_seen_at = NOW(),
                updated_at = NOW()
            WHERE pd.id = v_existing_code_row.id;
        ELSE
            INSERT INTO public.player_directory (
                user_id, player_code, display_name, trophies, player_level,
                total_score, platform, app_version, version_code, last_seen_at, updated_at
            )
            VALUES (
                NULL, v_code, v_name, v_trophies, v_level,
                v_score, v_platform, v_app_ver, v_ver_code, NOW(), NOW()
            );
        END IF;
    END IF;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'player_code', v_code,
        'is_authenticated', (v_uid IS NOT NULL)
    );
END;
$$;
-- Effective permission history for public.sync_player_directory:
--   [015_app_control_and_messages.sql] REVOKE ALL ON FUNCTION public.sync_player_directory(TEXT, TEXT, INTEGER, INTEGER, INTEGER, TEXT, TEXT, INTEGER) FROM PUBLIC;
--   [015_app_control_and_messages.sql] GRANT EXECUTE ON FUNCTION public.sync_player_directory(TEXT, TEXT, INTEGER, INTEGER, INTEGER, TEXT, TEXT, INTEGER) TO anon, authenticated, service_role;

-- Function: public.sync_solo_progress_v2 | latest: 034_sync_solo_progress_and_leaderboard_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.sync_solo_progress_v2(
    p_display_name TEXT DEFAULT NULL,
    p_avatar_index INTEGER DEFAULT 0,
    p_total_score INTEGER DEFAULT 0,
    p_high_score INTEGER DEFAULT 0,
    p_category_progress JSONB DEFAULT '{}'::jsonb,
    p_level_stars JSONB DEFAULT '{}'::jsonb,
    p_level_scores JSONB DEFAULT '{}'::jsonb,
    p_achievement_progress JSONB DEFAULT '{}'::jsonb,
    p_current_streak INTEGER DEFAULT 0,
    p_total_days_played INTEGER DEFAULT 0,
    p_coins INTEGER DEFAULT NULL,
    p_win_streak INTEGER DEFAULT NULL,
    p_equipped_theme TEXT DEFAULT NULL,
    p_equipped_frame TEXT DEFAULT NULL,
    p_player_title TEXT DEFAULT NULL,
    p_country_code TEXT DEFAULT NULL,
    p_sync_starters BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_email TEXT;
    v_avatar_url TEXT;
    v_up public.user_progress%ROWTYPE;
    v_has_up BOOLEAN := FALSE;
    v_lb public.leaderboard%ROWTYPE;
    v_has_lb BOOLEAN := FALSE;

    v_base_score INTEGER := 0;
    v_base_high INTEGER := 0;
    v_new_total_score INTEGER := 0;
    v_new_high_score INTEGER := 0;
    v_new_coins INTEGER := 100;
    v_new_gems INTEGER := 10;
    v_new_win_streak INTEGER := 0;
    v_new_trophies INTEGER := 1000;

    v_calc RECORD;
    v_safe_name TEXT;
    v_safe_avatar_index INTEGER;
    v_safe_streak INTEGER;
    v_safe_days INTEGER;
    v_safe_country TEXT;
    v_safe_cat JSONB;
    v_safe_stars JSONB;
    v_safe_lscores JSONB;
    v_safe_ach JSONB;

    v_req_theme TEXT;
    v_safe_theme TEXT;
    v_req_frame TEXT;
    v_safe_frame TEXT;
    v_frame_allowed BOOLEAN := FALSE;
    v_req_title TEXT;
    v_safe_title TEXT;

    v_res_up RECORD;
    v_res_lb RECORD;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
    END IF;

    -- Pull authoritative email & avatar_url directly from auth.users
    SELECT
        u.email,
        NULLIF(BTRIM(COALESCE(u.raw_user_meta_data->>'avatar_url', '')), '')
    INTO v_email, v_avatar_url
    FROM auth.users u
    WHERE u.id = v_uid;

    -- Lock existing progress & leaderboard rows in deterministic order to avoid deadlocks
    SELECT up.* INTO v_up
    FROM public.user_progress up
    WHERE up.user_id = v_uid
    FOR UPDATE;
    v_has_up := FOUND;

    SELECT lb.* INTO v_lb
    FROM public.leaderboard lb
    WHERE lb.user_id = v_uid
    FOR UPDATE;
    v_has_lb := FOUND;

    -- Optionally hydrate free starter items without requiring direct REST INSERT
    IF COALESCE(p_sync_starters, FALSE) THEN
        INSERT INTO public.user_inventory (user_id, item_id)
        SELECT v_uid, si.id
        FROM public.store_items si
        WHERE si.id IN ('theme_andalusian_gold', 'item_frame_wood')
          AND si.is_visible = TRUE
          AND COALESCE(si.price_coins, 0) = 0
          AND COALESCE(si.price_gems, 0) = 0
        ON CONFLICT (user_id, item_id) DO NOTHING;
    END IF;

    -- Reconcile monotonic scores with server-side anti-tamper delta caps
    IF v_has_up OR v_has_lb THEN
        v_base_score := GREATEST(
            COALESCE(v_up.total_score, 0),
            COALESCE(v_lb.score, 0)
        );
        v_base_high := GREATEST(
            COALESCE(v_up.high_score, 0),
            v_base_score
        );

        v_new_total_score := GREATEST(
            v_base_score,
            LEAST(GREATEST(COALESCE(p_total_score, 0), 0), v_base_score + 5000)
        );
        v_new_high_score := GREATEST(
            v_base_high,
            v_new_total_score,
            LEAST(GREATEST(COALESCE(p_high_score, 0), 0), v_base_high + 5000)
        );
    ELSE
        -- First cloud sync (supports offline-before-login guest migration per AGENTS.md Rule #3)
        v_new_total_score := LEAST(GREATEST(COALESCE(p_total_score, 0), 0), 50000);
        v_new_high_score := GREATEST(
            v_new_total_score,
            LEAST(GREATEST(COALESCE(p_high_score, 0), 0), 50000)
        );
    END IF;

    -- Bounded coins, locked gems, non-inflating win_streak, locked trophies
    IF v_has_up THEN
        v_new_coins := GREATEST(
            0,
            LEAST(
                COALESCE(p_coins, COALESCE(v_up.coins, 100)),
                COALESCE(v_up.coins, 100) + 2500
            )
        );
        v_new_gems := COALESCE(v_up.gems, 10);
        v_new_win_streak := LEAST(
            GREATEST(COALESCE(p_win_streak, COALESCE(v_up.win_streak, 0)), 0),
            COALESCE(v_up.win_streak, 0)
        );
    ELSE
        v_new_coins := LEAST(GREATEST(COALESCE(p_coins, 100), 0), 5000);
        v_new_gems := 10;
        v_new_win_streak := 0;
    END IF;

    IF v_has_lb THEN
        v_new_trophies := GREATEST(800, COALESCE(v_lb.trophies, 1000));
    ELSE
        v_new_trophies := 1000;
    END IF;

    -- Compute authoritative level & rank title
    SELECT * INTO v_calc FROM public.calculate_level_and_title(v_new_total_score);

    -- Sanitize profile metadata & progress JSONB maps
    v_safe_name := LEFT(
        COALESCE(
            NULLIF(BTRIM(COALESCE(p_display_name, '')), ''),
            NULLIF(BTRIM(COALESCE(v_up.display_name, '')), ''),
            NULLIF(BTRIM(COALESCE(v_lb.display_name, '')), ''),
            'لاعب'
        ),
        40
    );
    v_safe_avatar_index := LEAST(GREATEST(COALESCE(p_avatar_index, COALESCE(v_up.avatar_index, 0)), 0), 50);
    v_safe_streak := LEAST(GREATEST(COALESCE(p_current_streak, COALESCE(v_up.current_streak, 0)), 0), 3650);
    v_safe_days := GREATEST(
        COALESCE(v_up.total_days_played, 0),
        LEAST(GREATEST(COALESCE(p_total_days_played, 0), 0), 3650)
    );
    v_safe_country := UPPER(LEFT(
        COALESCE(
            NULLIF(BTRIM(COALESCE(p_country_code, '')), ''),
            NULLIF(BTRIM(COALESCE(v_lb.country_code, '')), ''),
            'YE'
        ),
        4
    ));

    v_safe_cat := CASE
        WHEN p_category_progress IS NOT NULL AND jsonb_typeof(p_category_progress) = 'object'
            THEN p_category_progress
        ELSE COALESCE(v_up.category_progress, '{}'::jsonb)
    END;
    v_safe_stars := CASE
        WHEN p_level_stars IS NOT NULL AND jsonb_typeof(p_level_stars) = 'object'
            THEN p_level_stars
        ELSE COALESCE(v_up.level_stars, '{}'::jsonb)
    END;
    v_safe_lscores := CASE
        WHEN p_level_scores IS NOT NULL AND jsonb_typeof(p_level_scores) = 'object'
            THEN p_level_scores
        ELSE COALESCE(v_up.level_scores, '{}'::jsonb)
    END;
    v_safe_ach := CASE
        WHEN p_achievement_progress IS NOT NULL AND jsonb_typeof(p_achievement_progress) = 'object'
            THEN p_achievement_progress
        ELSE COALESCE(v_up.achievement_progress, '{}'::jsonb)
    END;

    -- Validate equipped theme ownership
    v_req_theme := NULLIF(BTRIM(COALESCE(p_equipped_theme, '')), '');
    IF v_req_theme IS NULL THEN
        v_safe_theme := COALESCE(v_up.equipped_theme, 'andalusian_gold');
    ELSIF v_req_theme = 'andalusian_gold' OR EXISTS (
        SELECT 1
        FROM public.user_inventory ui
        JOIN public.store_items si ON si.id = ui.item_id
        WHERE ui.user_id = v_uid
          AND si.category = 'theme'
          AND (si.asset_key = v_req_theme OR si.id = v_req_theme)
    ) THEN
        v_safe_theme := v_req_theme;
    ELSE
        v_safe_theme := COALESCE(v_up.equipped_theme, 'andalusian_gold');
    END IF;

    -- Validate equipped frame against level-unlocked tiers OR user_inventory ownership
    v_req_frame := NULLIF(BTRIM(COALESCE(p_equipped_frame, '')), '');
    IF v_req_frame IS NOT NULL THEN
        v_frame_allowed := (
            v_req_frame = 'frame_wood'
            OR (v_req_frame = 'frame_copper'   AND v_calc.out_level >= 10)
            OR (v_req_frame = 'frame_bronze'   AND v_calc.out_level >= 20)
            OR (v_req_frame = 'frame_silver'   AND v_calc.out_level >= 30)
            OR (v_req_frame = 'frame_gold'     AND v_calc.out_level >= 40)
            OR (v_req_frame = 'frame_emerald'  AND v_calc.out_level >= 50)
            OR (v_req_frame = 'frame_ruby'     AND v_calc.out_level >= 60)
            OR (v_req_frame = 'frame_sapphire' AND v_calc.out_level >= 70)
            OR (v_req_frame = 'frame_platinum' AND v_calc.out_level >= 80)
            OR (v_req_frame = 'frame_diamond'  AND v_calc.out_level >= 90)
            OR EXISTS (
                SELECT 1
                FROM public.user_inventory ui
                JOIN public.store_items si ON si.id = ui.item_id
                WHERE ui.user_id = v_uid
                  AND si.category = 'frame'
                  AND (si.asset_key = v_req_frame OR si.id = v_req_frame)
            )
        );
    END IF;
    IF v_frame_allowed THEN
        v_safe_frame := v_req_frame;
    ELSE
        v_safe_frame := COALESCE(v_up.equipped_frame, v_lb.equipped_frame, 'frame_wood');
    END IF;

    -- Validate honor title ownership; otherwise assign computed rank title
    v_req_title := NULLIF(BTRIM(COALESCE(p_player_title, '')), '');
    IF v_req_title IS NOT NULL AND EXISTS (
        SELECT 1
        FROM public.user_inventory ui
        JOIN public.store_items si ON si.id = ui.item_id
        WHERE ui.user_id = v_uid
          AND si.category = 'title'
          AND si.asset_key = v_req_title
    ) THEN
        v_safe_title := v_req_title;
    ELSE
        v_safe_title := v_calc.out_title;
    END IF;

    -- Upsert public.user_progress atomically
    INSERT INTO public.user_progress (
        user_id,
        display_name,
        avatar_index,
        total_score,
        high_score,
        category_progress,
        level_stars,
        level_scores,
        achievement_progress,
        current_streak,
        total_days_played,
        player_level,
        player_title,
        current_level_xp,
        next_level_xp,
        coins,
        gems,
        win_streak,
        equipped_theme,
        equipped_frame,
        updated_at
    )
    VALUES (
        v_uid,
        v_safe_name,
        v_safe_avatar_index,
        v_new_total_score,
        v_new_high_score,
        v_safe_cat,
        v_safe_stars,
        v_safe_lscores,
        v_safe_ach,
        v_safe_streak,
        v_safe_days,
        v_calc.out_level,
        v_safe_title,
        v_calc.out_cur_xp,
        v_calc.out_next_xp,
        v_new_coins,
        v_new_gems,
        v_new_win_streak,
        v_safe_theme,
        v_safe_frame,
        NOW()
    )
    ON CONFLICT (user_id) DO UPDATE SET
        display_name = EXCLUDED.display_name,
        avatar_index = EXCLUDED.avatar_index,
        total_score = EXCLUDED.total_score,
        high_score = EXCLUDED.high_score,
        category_progress = EXCLUDED.category_progress,
        level_stars = EXCLUDED.level_stars,
        level_scores = EXCLUDED.level_scores,
        achievement_progress = EXCLUDED.achievement_progress,
        current_streak = EXCLUDED.current_streak,
        total_days_played = EXCLUDED.total_days_played,
        player_level = EXCLUDED.player_level,
        player_title = EXCLUDED.player_title,
        current_level_xp = EXCLUDED.current_level_xp,
        next_level_xp = EXCLUDED.next_level_xp,
        coins = EXCLUDED.coins,
        gems = EXCLUDED.gems,
        win_streak = EXCLUDED.win_streak,
        equipped_theme = EXCLUDED.equipped_theme,
        equipped_frame = EXCLUDED.equipped_frame,
        updated_at = NOW()
    RETURNING
        total_score,
        high_score,
        coins,
        gems,
        win_streak,
        player_level,
        player_title,
        equipped_theme,
        equipped_frame
    INTO v_res_up;

    -- Upsert public.leaderboard atomically (trigger derives arena_id & arena_name)
    INSERT INTO public.leaderboard (
        user_id,
        display_name,
        email,
        avatar_url,
        score,
        country_code,
        trophies,
        player_level,
        player_title,
        equipped_frame,
        updated_at
    )
    VALUES (
        v_uid,
        v_safe_name,
        v_email,
        v_avatar_url,
        v_res_up.total_score,
        v_safe_country,
        v_new_trophies,
        v_res_up.player_level,
        v_res_up.player_title,
        v_res_up.equipped_frame,
        NOW()
    )
    ON CONFLICT (user_id) DO UPDATE SET
        display_name = EXCLUDED.display_name,
        email = COALESCE(EXCLUDED.email, public.leaderboard.email),
        avatar_url = COALESCE(EXCLUDED.avatar_url, public.leaderboard.avatar_url),
        score = GREATEST(public.leaderboard.score, EXCLUDED.score),
        country_code = COALESCE(NULLIF(public.leaderboard.country_code, 'XX'), EXCLUDED.country_code),
        trophies = GREATEST(800, COALESCE(public.leaderboard.trophies, 1000)),
        player_level = EXCLUDED.player_level,
        player_title = EXCLUDED.player_title,
        equipped_frame = EXCLUDED.equipped_frame,
        updated_at = NOW()
    RETURNING
        score,
        trophies,
        player_level,
        player_title,
        arena_id,
        arena_name,
        equipped_frame
    INTO v_res_lb;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'total_score', v_res_up.total_score,
        'high_score', v_res_up.high_score,
        'coins', v_res_up.coins,
        'gems', v_res_up.gems,
        'win_streak', v_res_up.win_streak,
        'trophies', v_res_lb.trophies,
        'player_level', v_res_up.player_level,
        'player_title', v_res_up.player_title,
        'arena_id', v_res_lb.arena_id,
        'arena_name', v_res_lb.arena_name,
        'equipped_theme', v_res_up.equipped_theme,
        'equipped_frame', v_res_up.equipped_frame
    );
END;
$$;
-- Effective permission history for public.sync_solo_progress_v2:
--   [034_sync_solo_progress_and_leaderboard_rpcs.sql] REVOKE ALL ON FUNCTION public.sync_solo_progress_v2( TEXT, INTEGER, INTEGER, INTEGER, JSONB, JSONB, JSONB, JSONB, INTEGER, INTEGER, INTEGER, INTEGER, TEXT, TEXT, TEXT, TEXT, BOOLEAN ) FROM PUBLIC, anon;
--   [034_sync_solo_progress_and_leaderboard_rpcs.sql] GRANT EXECUTE ON FUNCTION public.sync_solo_progress_v2( TEXT, INTEGER, INTEGER, INTEGER, JSONB, JSONB, JSONB, JSONB, INTEGER, INTEGER, INTEGER, INTEGER, TEXT, TEXT, TEXT, TEXT, BOOLEAN ) TO authenticated, service_role;

-- Function: public.trg_fn_guard_leaderboard_write | latest: 033_anti_tamper_economic_guards_and_rpcs.sql | redefinitions: 1 | security_definer: False | search_path: True
CREATE OR REPLACE FUNCTION public.trg_fn_guard_leaderboard_write()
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

    IF TG_OP = 'INSERT' THEN
        NEW.trophies := 1000;
        NEW.score := LEAST(GREATEST(COALESCE(NEW.score, 0), 0), 50000);
        RETURN NEW;
    END IF;

    NEW.trophies := COALESCE(OLD.trophies, 1000);
    NEW.score := GREATEST(
        COALESCE(OLD.score, 0),
        LEAST(COALESCE(NEW.score, COALESCE(OLD.score, 0)), COALESCE(OLD.score, 0) + 5000)
    );
    RETURN NEW;
END;
$$;
-- Effective permission history for public.trg_fn_guard_leaderboard_write:
--   [033_anti_tamper_economic_guards_and_rpcs.sql] REVOKE ALL ON FUNCTION public.trg_fn_guard_leaderboard_write() FROM PUBLIC;
--   [033_anti_tamper_economic_guards_and_rpcs.sql] GRANT EXECUTE ON FUNCTION public.trg_fn_guard_leaderboard_write() TO authenticated, service_role;

-- Function: public.trg_fn_guard_user_progress_write | latest: 033_anti_tamper_economic_guards_and_rpcs.sql | redefinitions: 1 | security_definer: False | search_path: True
CREATE OR REPLACE FUNCTION public.trg_fn_guard_user_progress_write()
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

    IF TG_OP = 'INSERT' THEN
        NEW.gems := 10;
        NEW.win_streak := 0;
        NEW.coins := LEAST(GREATEST(COALESCE(NEW.coins, 100), 0), 5000);
        NEW.total_score := LEAST(GREATEST(COALESCE(NEW.total_score, 0), 0), 50000);
        NEW.high_score := LEAST(GREATEST(COALESCE(NEW.high_score, 0), 0), 50000);
        RETURN NEW;
    END IF;

    NEW.gems := COALESCE(OLD.gems, 10);
    NEW.win_streak := LEAST(
        GREATEST(COALESCE(NEW.win_streak, COALESCE(OLD.win_streak, 0)), 0),
        COALESCE(OLD.win_streak, 0)
    );
    NEW.coins := GREATEST(
        0,
        LEAST(COALESCE(NEW.coins, COALESCE(OLD.coins, 100)), COALESCE(OLD.coins, 100) + 2500)
    );
    NEW.total_score := GREATEST(
        COALESCE(OLD.total_score, 0),
        LEAST(COALESCE(NEW.total_score, COALESCE(OLD.total_score, 0)), COALESCE(OLD.total_score, 0) + 5000)
    );
    NEW.high_score := GREATEST(
        COALESCE(OLD.high_score, 0),
        LEAST(COALESCE(NEW.high_score, COALESCE(OLD.high_score, 0)), COALESCE(OLD.high_score, 0) + 5000)
    );

    RETURN NEW;
END;
$$;
-- Effective permission history for public.trg_fn_guard_user_progress_write:
--   [033_anti_tamper_economic_guards_and_rpcs.sql] REVOKE ALL ON FUNCTION public.trg_fn_guard_user_progress_write() FROM PUBLIC;
--   [033_anti_tamper_economic_guards_and_rpcs.sql] GRANT EXECUTE ON FUNCTION public.trg_fn_guard_user_progress_write() TO authenticated, service_role;

-- Function: public.trg_fn_sync_leaderboard_glory | latest: 016_dynamic_cms_store_and_hardening.sql | redefinitions: 2 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.trg_fn_sync_leaderboard_glory()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_calc RECORD;
BEGIN
    NEW.trophies := GREATEST(800, COALESCE(NEW.trophies, 1000));

    SELECT * INTO v_calc FROM public.calculate_level_and_title(NEW.score);
    NEW.player_level := v_calc.out_level;
    IF NEW.player_title IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.store_items s
        WHERE s.category = 'title' AND s.asset_key = NEW.player_title
    ) THEN
        NEW.player_title := v_calc.out_title;
    END IF;

    IF NEW.trophies >= 1850 THEN
        NEW.arena_id := 6; NEW.arena_name := 'ميدان الفتوحات العظمى';
    ELSIF NEW.trophies >= 1600 THEN
        NEW.arena_id := 5; NEW.arena_name := 'ميدان عمورية';
    ELSIF NEW.trophies >= 1400 THEN
        NEW.arena_id := 4; NEW.arena_name := 'ميدان القادسية';
    ELSIF NEW.trophies >= 1200 THEN
        NEW.arena_id := 3; NEW.arena_name := 'ميدان اليرموك';
    ELSIF NEW.trophies >= 1000 THEN
        NEW.arena_id := 2; NEW.arena_name := 'ميدان بدر الكبرى';
    ELSE
        NEW.arena_id := 1; NEW.arena_name := 'ميدان يثرب';
    END IF;

    RETURN NEW;
END;
$$;
-- Effective permission history for public.trg_fn_sync_leaderboard_glory:
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.trg_fn_sync_leaderboard_glory() FROM PUBLIC, anon, authenticated;

-- Function: public.trg_fn_sync_user_progress_level | latest: 016_dynamic_cms_store_and_hardening.sql | redefinitions: 2 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.trg_fn_sync_user_progress_level()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_calc RECORD;
    v_old_lvl INT := COALESCE(OLD.player_level, 1);
    v_lvl_step INT;
    v_coins_bonus INT := 0;
BEGIN
    SELECT * INTO v_calc FROM public.calculate_level_and_title(NEW.total_score);
    NEW.player_level := v_calc.out_level;
    IF NEW.player_title IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.store_items s
        WHERE s.category = 'title' AND s.asset_key = NEW.player_title
    ) THEN
        NEW.player_title := v_calc.out_title;
    END IF;
    NEW.current_level_xp := v_calc.out_cur_xp;
    NEW.next_level_xp := v_calc.out_next_xp;

    IF v_calc.out_level > v_old_lvl THEN
        FOR v_lvl_step IN (v_old_lvl + 1)..v_calc.out_level LOOP
            v_coins_bonus := v_coins_bonus + (v_lvl_step * 50);
        END LOOP;
        NEW.coins := COALESCE(NEW.coins, 100) + v_coins_bonus;
    END IF;

    RETURN NEW;
END;
$$;
-- Effective permission history for public.trg_fn_sync_user_progress_level:
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.trg_fn_sync_user_progress_level() FROM PUBLIC, anon, authenticated;

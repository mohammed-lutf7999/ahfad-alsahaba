-- ============================================================================
-- Migration 028a: Multi-Mode Puzzle Engine & Islamic Word Oasis (Plan 22 / M39)
-- ============================================================================
-- 100% Additive-Only & Backward-Compatible with v1.3.1+25 .. v1.4.2+28:
--   1. Extends `public.quiz_questions` with `question_type`, `puzzle_payload`,
--      and `min_version_code` (all safe defaults -> zero impact on older clients).
--   2. Creates compact 1-row-per-player `public.puzzle_oasis_progress` with
--      strict RLS (`(SELECT auth.uid()) = user_id`) and monotonic GREATEST sync.
--   3. Upgrades `admin_upsert_quiz_question` cleanly (0 Overloads) to support
--      multi-mode puzzles while remaining 100% compatible with 10-arg callers.
--   4. Adds sovereign feature flags `puzzle_oasis` & `multi_mode_puzzles` and
--      syncs `latest_version_name = '1.4.2'` on live `app_release_config`.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Extend public.quiz_questions (100% Additive-Only)
-- ----------------------------------------------------------------------------
ALTER TABLE public.quiz_questions
    ADD COLUMN IF NOT EXISTS question_type TEXT NOT NULL DEFAULT 'mcq',
    ADD COLUMN IF NOT EXISTS puzzle_payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS min_version_code INTEGER NOT NULL DEFAULT 1;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'quiz_questions_question_type_check'
          AND conrelid = 'public.quiz_questions'::regclass
    ) THEN
        ALTER TABLE public.quiz_questions
            ADD CONSTRAINT quiz_questions_question_type_check
            CHECK (question_type IN (
                'mcq',
                'word_wheel',
                'mini_crossword',
                'letter_tiles',
                'sequence_order',
                'match_pairs',
                'true_false_swipe'
            ));
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'quiz_questions_min_version_code_check'
          AND conrelid = 'public.quiz_questions'::regclass
    ) THEN
        ALTER TABLE public.quiz_questions
            ADD CONSTRAINT quiz_questions_min_version_code_check
            CHECK (min_version_code >= 1);
    END IF;
END $$;

-- Require 4 non-empty MCQ fallback options for ALL categories except isolated `puzzle_oasis`
-- (protects legacy v1.3.1–v1.4.2 clients and `multi_mode_puzzles = false` from RangeError)
ALTER TABLE public.quiz_questions
    DROP CONSTRAINT IF EXISTS quiz_questions_options_check;

ALTER TABLE public.quiz_questions
    ADD CONSTRAINT quiz_questions_options_check
    CHECK (
        jsonb_typeof(options) = 'array'
        AND (
            (question_type = 'mcq' AND jsonb_array_length(options) = 4)
            OR (question_type <> 'mcq' AND category_id <> 'puzzle_oasis' AND jsonb_array_length(options) = 4)
            OR (question_type <> 'mcq' AND category_id = 'puzzle_oasis' AND jsonb_array_length(options) IN (0, 2, 4))
        )
    );

CREATE INDEX IF NOT EXISTS idx_quiz_questions_non_mcq_type
    ON public.quiz_questions (category_id, question_type)
    WHERE question_type <> 'mcq';

-- ----------------------------------------------------------------------------
-- 2. Compact 1-Row-Per-Player Table: public.puzzle_oasis_progress
-- ----------------------------------------------------------------------------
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

ALTER TABLE public.puzzle_oasis_progress ENABLE ROW LEVEL SECURITY;

-- Single unified SELECT policy for `authenticated` (prevents `multiple_permissive_policies`
-- and wraps both auth.uid() and check_is_admin() in SELECT InitPlan subqueries)
DROP POLICY IF EXISTS "Users select own puzzle oasis progress" ON public.puzzle_oasis_progress;
DROP POLICY IF EXISTS "Admins read puzzle oasis progress" ON public.puzzle_oasis_progress;
DROP POLICY IF EXISTS "Users and admins select puzzle oasis progress" ON public.puzzle_oasis_progress;
CREATE POLICY "Users and admins select puzzle oasis progress"
    ON public.puzzle_oasis_progress
    FOR SELECT
    TO authenticated
    USING (
        (SELECT auth.uid()) = user_id
        OR (SELECT public.check_is_admin())
    );

DROP POLICY IF EXISTS "Users insert own puzzle oasis progress" ON public.puzzle_oasis_progress;
CREATE POLICY "Users insert own puzzle oasis progress"
    ON public.puzzle_oasis_progress
    FOR INSERT
    TO authenticated
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users update own puzzle oasis progress" ON public.puzzle_oasis_progress;
CREATE POLICY "Users update own puzzle oasis progress"
    ON public.puzzle_oasis_progress
    FOR UPDATE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users delete own puzzle oasis progress" ON public.puzzle_oasis_progress;
CREATE POLICY "Users delete own puzzle oasis progress"
    ON public.puzzle_oasis_progress
    FOR DELETE
    TO authenticated
    USING ((SELECT auth.uid()) = user_id);

-- ----------------------------------------------------------------------------
-- 3. Monotonic GREATEST Sync, Fetch & Account-Deletion RPCs (Zero Data Loss)
-- ----------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.sync_puzzle_oasis_progress(INTEGER, JSONB, INTEGER, INTEGER, DATE, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_puzzle_oasis_progress(INTEGER, JSONB, INTEGER, INTEGER, DATE, INTEGER) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.get_my_puzzle_oasis_progress() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_puzzle_oasis_progress() TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.delete_own_puzzle_oasis_progress() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_own_puzzle_oasis_progress() TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 4. Upgrade admin_upsert_quiz_question (0 Overloads, 100% Legacy Compatible)
-- ----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.admin_upsert_quiz_question(
    TEXT, TEXT, INTEGER, TEXT, JSONB, INTEGER, TEXT, TEXT, INTEGER, BOOLEAN
);

CREATE OR REPLACE FUNCTION public.admin_upsert_quiz_question(
    p_id TEXT DEFAULT NULL,
    p_category_id TEXT DEFAULT 'quran',
    p_level_number INTEGER DEFAULT 1,
    p_question_text TEXT DEFAULT '',
    p_options JSONB DEFAULT '[]'::jsonb,
    p_correct_index INTEGER DEFAULT 0,
    p_explanation TEXT DEFAULT '',
    p_sync_scope TEXT DEFAULT 'solo_only',
    p_sort_order INTEGER DEFAULT 100,
    p_is_visible BOOLEAN DEFAULT TRUE,
    p_question_type TEXT DEFAULT 'mcq',
    p_puzzle_payload JSONB DEFAULT '{}'::jsonb,
    p_min_version_code INTEGER DEFAULT 1
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_id TEXT := NULLIF(BTRIM(COALESCE(p_id, '')), '');
    v_cat TEXT := LOWER(BTRIM(COALESCE(p_category_id, '')));
    v_level INTEGER := GREATEST(1, LEAST(100, COALESCE(p_level_number, 1)));
    v_qtext TEXT := BTRIM(COALESCE(p_question_text, ''));
    v_correct INTEGER := COALESCE(p_correct_index, 0);
    v_exp TEXT := BTRIM(COALESCE(p_explanation, ''));
    v_scope TEXT := LOWER(BTRIM(COALESCE(p_sync_scope, 'solo_only')));
    v_sort INTEGER := COALESCE(p_sort_order, 100);
    v_visible BOOLEAN := COALESCE(p_is_visible, TRUE);
    v_qtype TEXT := LOWER(BTRIM(COALESCE(p_question_type, 'mcq')));
    v_payload JSONB := CASE
        WHEN p_puzzle_payload IS NOT NULL AND jsonb_typeof(p_puzzle_payload) = 'object'
            THEN p_puzzle_payload
        ELSE '{}'::jsonb
    END;
    v_min_ver INTEGER := GREATEST(1, COALESCE(p_min_version_code, 1));
    v_options JSONB := COALESCE(p_options, '[]'::jsonb);
    v_cat_max_levels INTEGER;
    v_new_cms BIGINT;
    v_row RECORD;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_id IS NULL THEN
        v_id := 'cq_' || REPLACE(gen_random_uuid()::text, '-', '');
    ELSIF v_id !~ '^[a-zA-Z0-9_-]{3,80}$' THEN
        RAISE EXCEPTION 'Invalid question id';
    END IF;

    IF LENGTH(v_qtext) < 3 THEN
        RAISE EXCEPTION 'Question text is too short';
    END IF;

    IF v_qtype NOT IN (
        'mcq', 'word_wheel', 'mini_crossword', 'letter_tiles',
        'sequence_order', 'match_pairs', 'true_false_swipe'
    ) THEN
        RAISE EXCEPTION 'Unsupported question_type: %', v_qtype;
    END IF;

    IF v_qtype = 'mcq' THEN
        IF v_options IS NULL OR jsonb_typeof(v_options) <> 'array' OR jsonb_array_length(v_options) <> 4 THEN
            RAISE EXCEPTION 'MCQ question must provide exactly 4 options';
        END IF;

        IF EXISTS (
            SELECT 1 FROM jsonb_array_elements_text(v_options) AS opt(val)
            WHERE LENGTH(BTRIM(COALESCE(opt.val, ''))) = 0
        ) THEN
            RAISE EXCEPTION 'All 4 options must be non-empty';
        END IF;

        IF v_correct NOT BETWEEN 0 AND 3 THEN
            RAISE EXCEPTION 'correct_index must be between 0 and 3';
        END IF;
    ELSE
        -- Interactive puzzle modes: require non-empty puzzle_payload and solo_only scope
        IF v_payload = '{}'::jsonb THEN
            RAISE EXCEPTION 'Interactive puzzle (%) requires non-empty puzzle_payload', v_qtype;
        END IF;
        v_scope := 'solo_only';
        IF v_cat <> 'puzzle_oasis' THEN
            -- Require 4 non-empty MCQ fallback options so legacy v1.3.1–v1.4.2 clients
            -- and `multi_mode_puzzles = false` never hit RangeError
            IF v_options IS NULL OR jsonb_typeof(v_options) <> 'array' OR jsonb_array_length(v_options) <> 4 THEN
                RAISE EXCEPTION 'Interactive question in category (%) must provide 4 non-empty fallback MCQ options', v_cat;
            END IF;
            IF EXISTS (
                SELECT 1 FROM jsonb_array_elements_text(v_options) AS opt(val)
                WHERE LENGTH(BTRIM(COALESCE(opt.val, ''))) = 0
            ) THEN
                RAISE EXCEPTION 'All 4 fallback options must be non-empty for interactive question in category (%)', v_cat;
            END IF;
            IF v_correct NOT BETWEEN 0 AND 3 THEN
                RAISE EXCEPTION 'correct_index must be between 0 and 3';
            END IF;
        ELSE
            IF v_options IS NULL OR jsonb_typeof(v_options) <> 'array'
               OR jsonb_array_length(v_options) NOT IN (0, 2, 4) THEN
                RAISE EXCEPTION 'Interactive question in puzzle_oasis must have 0, 2, or 4 options';
            END IF;
            IF jsonb_array_length(v_options) = 0 THEN
                v_correct := 0;
            ELSIF v_correct < 0 OR v_correct >= jsonb_array_length(v_options) THEN
                RAISE EXCEPTION 'correct_index (%) out of bounds for options length (%)', v_correct, jsonb_array_length(v_options);
            END IF;
        END IF;
        v_min_ver := GREATEST(29, v_min_ver);
    END IF;

    IF v_scope NOT IN ('solo_only', 'all_with_fallback') THEN
        v_scope := 'solo_only';
    END IF;

    SELECT qc.total_levels INTO v_cat_max_levels
    FROM public.quiz_categories qc
    WHERE qc.id = v_cat;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Quiz category (%) does not exist', v_cat;
    END IF;

    v_new_cms := public._bump_cms_version('android', v_uid);

    IF v_level > v_cat_max_levels THEN
        UPDATE public.quiz_categories qc
        SET total_levels = v_level,
            cms_revision = v_new_cms,
            updated_at = NOW()
        WHERE qc.id = v_cat;
    END IF;

    INSERT INTO public.quiz_questions (
        id, category_id, level_number, question_text, options, correct_index,
        explanation, sync_scope, sort_order, is_visible,
        question_type, puzzle_payload, min_version_code,
        cms_revision, updated_at
    )
    VALUES (
        v_id, v_cat, v_level, v_qtext, v_options, v_correct,
        v_exp, v_scope, v_sort, v_visible,
        v_qtype, v_payload, v_min_ver,
        v_new_cms, NOW()
    )
    ON CONFLICT (id) DO UPDATE
    SET category_id = EXCLUDED.category_id,
        level_number = EXCLUDED.level_number,
        question_text = EXCLUDED.question_text,
        options = EXCLUDED.options,
        correct_index = EXCLUDED.correct_index,
        explanation = EXCLUDED.explanation,
        sync_scope = EXCLUDED.sync_scope,
        sort_order = EXCLUDED.sort_order,
        is_visible = EXCLUDED.is_visible,
        question_type = EXCLUDED.question_type,
        puzzle_payload = EXCLUDED.puzzle_payload,
        min_version_code = EXCLUDED.min_version_code,
        cms_revision = v_new_cms,
        updated_at = NOW()
    RETURNING * INTO v_row;

    PERFORM public._write_admin_audit_log(
        'upsert_quiz_question', 'quiz_question', v_id, 'إدارة سؤال/لغز مسابقة',
        jsonb_build_object(
            'category_id', v_cat,
            'level_number', v_level,
            'question_type', v_qtype,
            'is_visible', v_visible,
            'cms_revision', v_new_cms
        )
    );

    RETURN to_jsonb(v_row) || jsonb_build_object('cms_version', v_new_cms);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_upsert_quiz_question(
    TEXT, TEXT, INTEGER, TEXT, JSONB, INTEGER, TEXT, TEXT, INTEGER, BOOLEAN, TEXT, JSONB, INTEGER
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_quiz_question(
    TEXT, TEXT, INTEGER, TEXT, JSONB, INTEGER, TEXT, TEXT, INTEGER, BOOLEAN, TEXT, JSONB, INTEGER
) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 4b. Upgrade Bulk JSON Import & Gzip Pack Export RPCs (0 Overloads)
--     Preserves question_type, puzzle_payload, and min_version_code end-to-end
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_bulk_upsert_quiz_questions(
    p_category_id TEXT,
    p_questions JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_cat TEXT := LOWER(BTRIM(COALESCE(p_category_id, '')));
    v_count INTEGER;
    v_item JSONB;
    v_id TEXT;
    v_existing_cat TEXT;
    v_lvl INTEGER;
    v_qtext TEXT;
    v_opts JSONB;
    v_opt_idx INTEGER;
    v_correct INTEGER;
    v_expl TEXT;
    v_scope TEXT;
    v_sort INTEGER;
    v_vis BOOLEAN;
    v_qtype TEXT;
    v_payload JSONB;
    v_min_ver INTEGER;
    v_upserted INTEGER := 0;
    v_max_level INTEGER := 1;
    v_new_cms BIGINT;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.quiz_categories qc WHERE qc.id = v_cat) THEN
        RAISE EXCEPTION 'Quiz category does not exist: %', v_cat;
    END IF;

    IF p_questions IS NULL OR jsonb_typeof(p_questions) <> 'array' THEN
        RAISE EXCEPTION 'p_questions must be a JSON array';
    END IF;

    v_count := jsonb_array_length(p_questions);
    IF v_count < 1 OR v_count > 500 THEN
        RAISE EXCEPTION 'Batch size must be between 1 and 500 questions (got %)', v_count;
    END IF;

    v_new_cms := public._bump_cms_version('android', v_uid);

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_questions)
    LOOP
        v_id := BTRIM(COALESCE(v_item->>'id', ''));
        IF v_id = '' OR v_id !~ '^[a-zA-Z0-9_-]{3,80}$' THEN
            RAISE EXCEPTION 'Invalid question id in batch: %', v_id;
        END IF;

        SELECT qq.category_id
        INTO v_existing_cat
        FROM public.quiz_questions qq
        WHERE qq.id = v_id;

        IF v_existing_cat IS NOT NULL AND v_existing_cat <> v_cat THEN
            RAISE EXCEPTION 'Cross-category ID collision: question "%" already belongs to category "%" (cannot import into "%")', v_id, v_existing_cat, v_cat;
        END IF;

        v_lvl := GREATEST(1, LEAST(100, COALESCE((v_item->>'level_number')::INTEGER, 1)));
        v_qtext := BTRIM(COALESCE(v_item->>'question_text', ''));
        IF char_length(v_qtext) < 3 THEN
            RAISE EXCEPTION 'Question text too short for id: %', v_id;
        END IF;

        v_qtype := LOWER(BTRIM(COALESCE(v_item->>'question_type', v_item->>'questionType', 'mcq')));
        IF v_qtype NOT IN (
            'mcq', 'word_wheel', 'mini_crossword', 'letter_tiles',
            'sequence_order', 'match_pairs', 'true_false_swipe'
        ) THEN
            RAISE EXCEPTION 'Invalid question_type (%) for question %', v_qtype, v_id;
        END IF;

        v_payload := COALESCE(v_item->'puzzle_payload', v_item->'puzzlePayload', '{}'::jsonb);
        IF jsonb_typeof(v_payload) <> 'object' THEN
            v_payload := '{}'::jsonb;
        END IF;
        v_min_ver := GREATEST(
            CASE WHEN v_qtype = 'mcq' THEN 1 ELSE 29 END,
            COALESCE((v_item->>'min_version_code')::INTEGER, (v_item->>'minVersionCode')::INTEGER, CASE WHEN v_qtype = 'mcq' THEN 1 ELSE 29 END)
        );

        v_opts := COALESCE(v_item->'options', '[]'::jsonb);
        v_correct := COALESCE((v_item->>'correct_index')::INTEGER, 0);
        IF v_qtype = 'mcq' THEN
            IF jsonb_typeof(v_opts) <> 'array' OR jsonb_array_length(v_opts) <> 4 THEN
                RAISE EXCEPTION 'Question % must have exactly 4 options', v_id;
            END IF;
            FOR v_opt_idx IN 0..3 LOOP
                IF jsonb_typeof(v_opts->v_opt_idx) <> 'string'
                   OR BTRIM(COALESCE(v_opts->>v_opt_idx, '')) = '' THEN
                    RAISE EXCEPTION 'Question % option % must be a non-empty string', v_id, v_opt_idx;
                END IF;
            END LOOP;
            IF v_correct < 0 OR v_correct > 3 THEN
                RAISE EXCEPTION 'Invalid correct_index (%) for question %', v_correct, v_id;
            END IF;
        ELSE
            IF v_payload = '{}'::jsonb THEN
                RAISE EXCEPTION 'Interactive question % (%) requires non-empty puzzle_payload', v_id, v_qtype;
            END IF;
            IF v_cat <> 'puzzle_oasis' THEN
                IF jsonb_typeof(v_opts) <> 'array' OR jsonb_array_length(v_opts) <> 4 THEN
                    RAISE EXCEPTION 'Interactive question % in category (%) must provide 4 non-empty fallback MCQ options', v_id, v_cat;
                END IF;
                FOR v_opt_idx IN 0..3 LOOP
                    IF jsonb_typeof(v_opts->v_opt_idx) <> 'string'
                       OR BTRIM(COALESCE(v_opts->>v_opt_idx, '')) = '' THEN
                        RAISE EXCEPTION 'Interactive question % fallback option % must be a non-empty string', v_id, v_opt_idx;
                    END IF;
                END LOOP;
                IF v_correct < 0 OR v_correct > 3 THEN
                    RAISE EXCEPTION 'Invalid correct_index (%) for interactive question %', v_correct, v_id;
                END IF;
            ELSE
                IF jsonb_typeof(v_opts) <> 'array' OR jsonb_array_length(v_opts) NOT IN (0, 2, 4) THEN
                    RAISE EXCEPTION 'Interactive question % in puzzle_oasis must have 0, 2, or 4 options', v_id;
                END IF;
                IF jsonb_array_length(v_opts) = 0 THEN
                    v_correct := 0;
                ELSIF v_correct < 0 OR v_correct >= jsonb_array_length(v_opts) THEN
                    RAISE EXCEPTION 'Invalid correct_index (%) for question % (options length %)', v_correct, v_id, jsonb_array_length(v_opts);
                END IF;
            END IF;
        END IF;

        v_expl := BTRIM(COALESCE(v_item->>'explanation', ''));
        v_scope := CASE
            WHEN v_qtype <> 'mcq' THEN 'solo_only'
            ELSE LOWER(BTRIM(COALESCE(v_item->>'sync_scope', 'solo_only')))
        END;
        IF v_scope NOT IN ('solo_only', 'all_with_fallback') THEN
            v_scope := 'solo_only';
        END IF;
        v_sort := COALESCE((v_item->>'sort_order')::INTEGER, 100);
        v_vis := COALESCE((v_item->>'is_visible')::BOOLEAN, TRUE);

        INSERT INTO public.quiz_questions (
            id, category_id, level_number, question_text, options,
            correct_index, explanation, sync_scope, sort_order, is_visible,
            question_type, puzzle_payload, min_version_code,
            cms_revision, updated_at
        )
        VALUES (
            v_id, v_cat, v_lvl, v_qtext, v_opts,
            v_correct, v_expl, v_scope, v_sort, v_vis,
            v_qtype, v_payload, v_min_ver,
            v_new_cms, NOW()
        )
        ON CONFLICT (id) DO UPDATE
        SET level_number = EXCLUDED.level_number,
            question_text = EXCLUDED.question_text,
            options = EXCLUDED.options,
            correct_index = EXCLUDED.correct_index,
            explanation = EXCLUDED.explanation,
            sync_scope = EXCLUDED.sync_scope,
            sort_order = EXCLUDED.sort_order,
            is_visible = EXCLUDED.is_visible,
            question_type = EXCLUDED.question_type,
            puzzle_payload = EXCLUDED.puzzle_payload,
            min_version_code = EXCLUDED.min_version_code,
            cms_revision = v_new_cms,
            updated_at = NOW();

        v_upserted := v_upserted + 1;
        IF v_lvl > v_max_level THEN
            v_max_level := v_lvl;
        END IF;
    END LOOP;

    UPDATE public.quiz_categories qc
    SET total_levels = GREATEST(qc.total_levels, v_max_level),
        cms_revision = v_new_cms,
        updated_at = NOW()
    WHERE qc.id = v_cat;

    PERFORM public._write_admin_audit_log(
        'bulk_upsert_quiz_questions',
        'quiz_category',
        v_cat,
        'استيراد جماعي لملف أسئلة وألغاز JSON',
        jsonb_build_object(
            'upserted_count', v_upserted,
            'max_level', v_max_level,
            'cms_revision', v_new_cms
        )
    );

    RETURN jsonb_build_object(
        'success', TRUE,
        'category_id', v_cat,
        'upserted_count', v_upserted,
        'max_level', v_max_level,
        'cms_version', v_new_cms
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_bulk_upsert_quiz_questions(TEXT, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_bulk_upsert_quiz_questions(TEXT, JSONB) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_export_category_pack_payload(
    p_category_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_cat TEXT := LOWER(BTRIM(COALESCE(p_category_id, '')));
    v_cat_row RECORD;
    v_levels JSONB := '{}'::jsonb;
    v_hidden_ids JSONB := '[]'::jsonb;
    v_total INTEGER := 0;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    SELECT qc.* INTO v_cat_row
    FROM public.quiz_categories qc
    WHERE qc.id = v_cat;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Quiz category not found: %', v_cat;
    END IF;

    SELECT COUNT(*)
    INTO v_total
    FROM public.quiz_questions qq
    WHERE qq.category_id = v_cat
      AND qq.is_visible = TRUE;

    SELECT COALESCE(
        jsonb_object_agg(lvl_group.lvl_key, lvl_group.items),
        '{}'::jsonb
    )
    INTO v_levels
    FROM (
        SELECT
            qq.level_number::TEXT AS lvl_key,
            jsonb_agg(
                jsonb_build_object(
                    'id', qq.id,
                    'question', qq.question_text,
                    'options', qq.options,
                    'correct', qq.correct_index,
                    'explanation', qq.explanation,
                    'sortOrder', qq.sort_order,
                    'syncScope', qq.sync_scope,
                    'questionType', qq.question_type,
                    'puzzlePayload', qq.puzzle_payload,
                    'minVersionCode', qq.min_version_code
                )
                ORDER BY qq.sort_order, qq.id
            ) AS items
        FROM public.quiz_questions qq
        WHERE qq.category_id = v_cat
          AND qq.is_visible = TRUE
        GROUP BY qq.level_number
    ) lvl_group;

    SELECT COALESCE(
        to_jsonb(ARRAY(
            SELECT DISTINCT hid
            FROM (
                SELECT UNNEST(COALESCE(v_cat_row.hidden_local_question_ids, ARRAY[]::TEXT[])) AS hid
                UNION
                SELECT qq.id AS hid
                FROM public.quiz_questions qq
                WHERE qq.category_id = v_cat
                  AND qq.is_visible = FALSE
            ) h
            WHERE BTRIM(COALESCE(hid, '')) <> ''
            ORDER BY hid
        )),
        '[]'::jsonb
    )
    INTO v_hidden_ids;

    RETURN jsonb_build_object(
        'categoryId', v_cat_row.id,
        'categoryName', v_cat_row.name,
        'description', v_cat_row.description,
        'totalLevels', v_cat_row.total_levels,
        'questionsPerLevel', v_cat_row.questions_per_level,
        'levelDrawMode', v_cat_row.level_draw_mode,
        'packVersion', v_cat_row.pack_version + 1,
        'questionsCount', v_total,
        'hiddenIds', v_hidden_ids,
        'levels', v_levels
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_export_category_pack_payload(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_export_category_pack_payload(TEXT) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 5. Add New Sovereign Feature Flags & Sync Published v1.4.2 Version Name
-- ----------------------------------------------------------------------------
UPDATE public.app_release_config
SET feature_flags = COALESCE(feature_flags, '{}'::jsonb)
        || jsonb_build_object(
            'puzzle_oasis', COALESCE((feature_flags ->> 'puzzle_oasis')::BOOLEAN, TRUE),
            'multi_mode_puzzles', COALESCE((feature_flags ->> 'multi_mode_puzzles')::BOOLEAN, TRUE)
        ),
    latest_version_name = CASE
        WHEN latest_version_code = 28 AND latest_version_name = '1.3.1' THEN '1.4.2'
        ELSE latest_version_name
    END,
    updated_at = NOW()
WHERE platform = 'android';

-- ----------------------------------------------------------------------------
-- 6. Instant Post-Migration Verification Summary (0 Overloads & 0 anon leaks)
-- ----------------------------------------------------------------------------
SELECT
    p.proname AS func_name,
    COUNT(*) - 1 AS overload_count,
    BOOL_OR(has_function_privilege('anon', p.oid, 'EXECUTE')) AS anon_can_exec
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN (
      'sync_puzzle_oasis_progress',
      'get_my_puzzle_oasis_progress',
      'delete_own_puzzle_oasis_progress',
      'admin_upsert_quiz_question',
      'admin_bulk_upsert_quiz_questions',
      'admin_export_category_pack_payload'
  )
GROUP BY p.proname
ORDER BY p.proname;

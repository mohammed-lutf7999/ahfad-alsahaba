-- ==============================================================================
-- 025b: Conquest Campaign («خريطة الفتوحات 2.5D») Idempotent SECURITY DEFINER RPCs
-- ==============================================================================
-- LOCAL MIGRATION (Gate 2) — Do NOT apply live until Gate 4 approval.
-- Strict Compliance (AGENTS.md Rule #2 + FUNCTIONS_INDEX.md Charter):
--   - SECURITY DEFINER + SET search_path = public, auth + #variable_conflict use_column
--   - REVOKE ALL ... FROM PUBLIC, anon; GRANT EXECUTE TO authenticated, service_role
--   - Strict progression guard: rejects stage N before stage N-1 (>=1 star),
--     rejects chapter C before Boss 10 (>=1 star) + >=18/30 chapter stars.
--   - Anti-inflation economy: first-pass coins + 3-star delta paid ONCE ONLY,
--     chests (4/7/10) guarded by stage completion & unique `claimed_chests`,
--     full idempotency via `p_client_event_id`.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. `get_conquest_progress`: Read authenticated player's conquest progress
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.get_conquest_progress() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_conquest_progress() TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 2. `record_conquest_stage_result`: Atomic, Idempotent Stage Completion RPC
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.record_conquest_stage_result(INTEGER, INTEGER, INTEGER, INTEGER, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_conquest_stage_result(INTEGER, INTEGER, INTEGER, INTEGER, TEXT) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 3. `claim_conquest_chest`: One-Time Chest Claim Guarded by Stage Completion
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.claim_conquest_chest(INTEGER, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_conquest_chest(INTEGER, INTEGER) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 4. `delete_own_conquest_progress`: Google Play Data Deletion Compliance RPC
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.delete_own_conquest_progress() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_own_conquest_progress() TO authenticated, service_role;

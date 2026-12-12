-- ==============================================================================
-- 034: Stage-2 Hardened Solo Progress & Leaderboard Sync RPCs
-- ==============================================================================
-- Moves the new app (`1.5.3+32+`) off direct `user_progress`, `leaderboard`,
-- and starter `user_inventory` REST writes onto atomic, server-authoritative
-- `SECURITY DEFINER` RPCs while preserving 100% backward compatibility for
-- older installed versions (`v1.4.2–v1.5.2`), which remain guarded by `033`.
--
-- Strictly complies with AGENTS.md Rule #2 & Rule #3:
--   - `#variable_conflict use_column` in all PL/pgSQL functions
--   - `SET search_path = public, auth` on every function
--   - `REVOKE ALL` from PUBLIC, anon + explicit `GRANT EXECUTE` to authenticated
--   - Zero overloads, zero `anon` surface increase (`ANON_SD_COUNT` unchanged)
--   - Enforces server-side monotonic scores, locked gems/trophies/win_streak,
--     bounded coin/score deltas, and cosmetic ownership validation
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Atomic Solo Progress + Leaderboard + Starter Inventory Sync RPC
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.sync_solo_progress_v2(
    TEXT, INTEGER, INTEGER, INTEGER, JSONB, JSONB, JSONB, JSONB,
    INTEGER, INTEGER, INTEGER, INTEGER, TEXT, TEXT, TEXT, TEXT, BOOLEAN
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_solo_progress_v2(
    TEXT, INTEGER, INTEGER, INTEGER, JSONB, JSONB, JSONB, JSONB,
    INTEGER, INTEGER, INTEGER, INTEGER, TEXT, TEXT, TEXT, TEXT, BOOLEAN
) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 2. Lightweight Leaderboard Score Sync RPC (AuthService & LeaderboardService)
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.sync_leaderboard_score_v2(
    INTEGER, TEXT, TEXT, TEXT
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_leaderboard_score_v2(
    INTEGER, TEXT, TEXT, TEXT
) TO authenticated, service_role;

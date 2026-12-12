-- ==============================================================================
-- 033: Anti-Tamper Economic & Match Integrity Guards + `cancel_waiting_match`
-- ==============================================================================
-- Strictly complies with AGENTS.md Rule #2:
--   - `#variable_conflict use_column` in all PL/pgSQL functions
--   - `SET search_path = public, auth` on every function
--   - `REVOKE ALL` from PUBLIC, anon + explicit `GRANT EXECUTE` to authenticated
--   - Zero overloads, zero `anon` surface increase (`ANON_SD_COUNT` unchanged)
--   - 100% backward-compatible with installed app versions (`v1.4.2–v1.5.2`)
--     and Online Multiplayer while shutting down direct REST API tampering!
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Anti-Tamper Guard on `public.user_inventory` (Blocks Free Paid Items)
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.trg_fn_guard_user_inventory_insert() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trg_fn_guard_user_inventory_insert() TO authenticated, service_role;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_a_guard_user_inventory_insert'
          AND tgrelid = 'public.user_inventory'::regclass
    ) THEN
        CREATE TRIGGER trg_a_guard_user_inventory_insert
            BEFORE INSERT ON public.user_inventory
            FOR EACH ROW
            EXECUTE FUNCTION public.trg_fn_guard_user_inventory_insert();
    END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 2. Anti-Tamper Guard on `public.leaderboard` (Locks Trophies & Bounds Score)
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.trg_fn_guard_leaderboard_write() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trg_fn_guard_leaderboard_write() TO authenticated, service_role;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_a_guard_leaderboard_write'
          AND tgrelid = 'public.leaderboard'::regclass
    ) THEN
        CREATE TRIGGER trg_a_guard_leaderboard_write
            BEFORE INSERT OR UPDATE ON public.leaderboard
            FOR EACH ROW
            EXECUTE FUNCTION public.trg_fn_guard_leaderboard_write();
    END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 3. Anti-Tamper Guard on `public.user_progress` (Locks Gems/Streak & Bounds Coins/XP)
-- ------------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public.trg_fn_guard_user_progress_write() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trg_fn_guard_user_progress_write() TO authenticated, service_role;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_a_guard_user_progress_write'
          AND tgrelid = 'public.user_progress'::regclass
    ) THEN
        CREATE TRIGGER trg_a_guard_user_progress_write
            BEFORE INSERT OR UPDATE ON public.user_progress
            FOR EACH ROW
            EXECUTE FUNCTION public.trg_fn_guard_user_progress_write();
    END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 4. Anti-Tamper Guards on `public.matches` & `public.match_participants`
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.trg_fn_guard_matches_update()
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

    IF OLD.status IN ('waiting', 'matched', 'ready')
       AND NEW.status IN ('finished', 'cancelled')
       AND NEW.winner_id IS NOT DISTINCT FROM OLD.winner_id
       AND NEW.player1_id IS NOT DISTINCT FROM OLD.player1_id
       AND NEW.player2_id IS NOT DISTINCT FROM OLD.player2_id
       AND NEW.question_ids IS NOT DISTINCT FROM OLD.question_ids
       AND NEW.seed IS NOT DISTINCT FROM OLD.seed
       AND NEW.is_ghost_match IS NOT DISTINCT FROM OLD.is_ghost_match
       AND NEW.is_friendly IS NOT DISTINCT FROM OLD.is_friendly THEN
        RETURN NEW;
    END IF;

    RAISE EXCEPTION 'Direct modification of active/completed match fields is forbidden; use match RPCs'
        USING ERRCODE = '42501';
END;
$$;

REVOKE ALL ON FUNCTION public.trg_fn_guard_matches_update() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trg_fn_guard_matches_update() TO authenticated, service_role;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_a_guard_matches_update'
          AND tgrelid = 'public.matches'::regclass
    ) THEN
        CREATE TRIGGER trg_a_guard_matches_update
            BEFORE UPDATE ON public.matches
            FOR EACH ROW
            EXECUTE FUNCTION public.trg_fn_guard_matches_update();
    END IF;
END $$;

CREATE OR REPLACE FUNCTION public.trg_fn_guard_match_participants_update()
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

    NEW.current_score := LEAST(
        125,
        GREATEST(
            COALESCE(OLD.current_score, 0),
            LEAST(COALESCE(NEW.current_score, COALESCE(OLD.current_score, 0)), COALESCE(OLD.current_score, 0) + 25)
        )
    );
    NEW.current_question_index := LEAST(
        5,
        GREATEST(COALESCE(OLD.current_question_index, 0), COALESCE(NEW.current_question_index, 0))
    );
    NEW.finished_at := OLD.finished_at;
    NEW.forfeited := OLD.forfeited;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.trg_fn_guard_match_participants_update() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.trg_fn_guard_match_participants_update() TO authenticated, service_role;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgname = 'trg_a_guard_match_participants_update'
          AND tgrelid = 'public.match_participants'::regclass
    ) THEN
        CREATE TRIGGER trg_a_guard_match_participants_update
            BEFORE UPDATE ON public.match_participants
            FOR EACH ROW
            EXECUTE FUNCTION public.trg_fn_guard_match_participants_update();
    END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 5. Hardened RPC `cancel_waiting_match` (Replaces direct matches UPDATE)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.cancel_waiting_match(
    p_match_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_updated INTEGER := 0;
BEGIN
    IF v_uid IS NULL OR p_match_id IS NULL THEN
        RETURN FALSE;
    END IF;

    UPDATE public.matches m
    SET status = 'cancelled'
    WHERE m.id = p_match_id
      AND m.status IN ('waiting', 'matched', 'ready')
      AND (m.player1_id = v_uid OR m.player2_id = v_uid);
    GET DIAGNOSTICS v_updated = ROW_COUNT;

    RETURN v_updated > 0;
END;
$$;

REVOKE ALL ON FUNCTION public.cancel_waiting_match(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_waiting_match(UUID) TO authenticated, service_role;

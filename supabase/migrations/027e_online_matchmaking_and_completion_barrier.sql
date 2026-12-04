-- ============================================================================
-- Migration 027e: Online Matchmaking Rescue, Queue RLS Fix, Match Completion
-- Barrier (Single-Winner Lock + Forfeit + 20s Server Guard) & Atomic Rematch
-- Target: Live Supabase (khatzzpqxaiwuoodgcst) — 100% Additive-Only & Idempotent
-- ============================================================================

-- 1) Fix matchmaking_queue RLS (add SELECT policy + InitPlan optimization -> 0 Advisor warnings)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'matchmaking_queue'
      AND policyname = 'Users can view their own queue entry'
  ) THEN
    CREATE POLICY "Users can view their own queue entry"
      ON public.matchmaking_queue
      FOR SELECT
      TO authenticated
      USING ((SELECT auth.uid()) = user_id);
  ELSE
    ALTER POLICY "Users can view their own queue entry"
      ON public.matchmaking_queue
      TO authenticated
      USING ((SELECT auth.uid()) = user_id);
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'matchmaking_queue' AND policyname = 'Users can insert themselves'
  ) THEN
    ALTER POLICY "Users can insert themselves"
      ON public.matchmaking_queue
      TO authenticated
      WITH CHECK ((SELECT auth.uid()) = user_id);
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'matchmaking_queue' AND policyname = 'Users can update queue heartbeat'
  ) THEN
    ALTER POLICY "Users can update queue heartbeat"
      ON public.matchmaking_queue
      TO authenticated
      USING ((SELECT auth.uid()) = user_id)
      WITH CHECK ((SELECT auth.uid()) = user_id);
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'matchmaking_queue' AND policyname = 'Users can delete themselves'
  ) THEN
    ALTER POLICY "Users can delete themselves"
      ON public.matchmaking_queue
      TO authenticated
      USING ((SELECT auth.uid()) = user_id);
  END IF;
END $$;

-- 2) Additive columns on match_participants for Completion Barrier & Forfeit
ALTER TABLE public.match_participants
  ADD COLUMN IF NOT EXISTS rewards_settled BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS forfeited BOOLEAN NOT NULL DEFAULT FALSE;

-- Historical backfill so previously finished rows are never double-settled
-- Scoped strictly to matches.status = 'finished' for safe idempotent re-runs
UPDATE public.match_participants AS mp
SET rewards_settled = TRUE
FROM public.matches AS m
WHERE m.id = mp.match_id
  AND m.status = 'finished'
  AND mp.finished_at IS NOT NULL
  AND mp.rewards_settled = FALSE;

-- 3) Deduplicate any legacy duplicate parent_match_id links before creating unique index
WITH ranked_rematches AS (
  SELECT m.id,
         ROW_NUMBER() OVER (
           PARTITION BY m.parent_match_id
           ORDER BY m.created_at ASC, m.id ASC
         ) AS rn
  FROM public.matches AS m
  WHERE m.parent_match_id IS NOT NULL
)
UPDATE public.matches AS m
SET parent_match_id = NULL
FROM ranked_rematches AS r
WHERE m.id = r.id
  AND r.rn > 1;

CREATE UNIQUE INDEX IF NOT EXISTS idx_matches_unique_parent_rematch
  ON public.matches (parent_match_id)
  WHERE parent_match_id IS NOT NULL;

-- 4) Safe SECURITY DEFINER cancel_matchmaking RPC (belt-and-suspenders over RLS fix)
CREATE OR REPLACE FUNCTION public.cancel_matchmaking(
    p_user_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id THEN
        RAISE EXCEPTION 'Unauthorized';
    END IF;

    DELETE FROM public.matchmaking_queue AS q
    WHERE q.user_id = p_user_id;

    RETURN FOUND;
END;
$function$;

REVOKE ALL ON FUNCTION public.cancel_matchmaking(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_matchmaking(uuid) TO authenticated, service_role;

-- 5) Upgrade find_or_create_match (exact signature & return table — 0 Overloads)
--    - Rescues an already-created fresh human match (<25s) on periodic retry/poll.
--    - 3-tier ladder: 0-4s fresh opp + trophy band -> >=4s fresh opp any trophies ->
--      >=5s allow consecutive same opponent (sets is_friendly=TRUE after 3 ranked in 15m).
CREATE OR REPLACE FUNCTION public.find_or_create_match(
    p_user_id uuid,
    p_app_version text DEFAULT '1.0.13'::text,
    p_trophies integer DEFAULT 1000,
    p_last_opponent_id uuid DEFAULT NULL::uuid
)
RETURNS TABLE(match_id uuid, player1_id uuid, player2_id uuid, seed bigint, question_ids text[])
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
    v_opponent_id UUID;
    v_match_id UUID;
    v_seed BIGINT;
    v_question_ids TEXT[];
    v_queue_id UUID;
    v_self_trophies INT := 1000;
    v_my_created_at TIMESTAMPTZ;
    v_my_wait_seconds DOUBLE PRECISION := 0;
    v_recent_match RECORD;
    v_recent_pair_count INT := 0;
    v_is_friendly BOOLEAN := FALSE;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id THEN
        RAISE EXCEPTION 'Unauthorized';
    END IF;

    PERFORM public._assert_player_allowed(p_user_id, 'online');

    -- Step A: Rescue an already-created fresh active human match (immune to Realtime drops & clock skew)
    SELECT m.id, m.player1_id, m.player2_id, m.seed, m.question_ids
    INTO v_recent_match
    FROM public.matches AS m
    JOIN public.match_participants AS mp
      ON mp.match_id = m.id AND mp.user_id = p_user_id
    WHERE (m.player1_id = p_user_id OR m.player2_id = p_user_id)
      AND COALESCE(m.is_ghost_match, FALSE) = FALSE
      AND COALESCE(m.is_private, FALSE) = FALSE
      AND m.status IN ('matched', 'ready')
      AND mp.finished_at IS NULL
      AND m.created_at > NOW() - INTERVAL '25 seconds'
    ORDER BY m.created_at DESC
    LIMIT 1;

    IF v_recent_match.id IS NOT NULL THEN
        DELETE FROM public.matchmaking_queue AS q WHERE q.user_id = p_user_id;
        RETURN QUERY SELECT
            v_recent_match.id,
            v_recent_match.player1_id,
            v_recent_match.player2_id,
            v_recent_match.seed,
            v_recent_match.question_ids;
        RETURN;
    END IF;

    SELECT COALESCE(
        (SELECT lb.trophies FROM public.leaderboard AS lb WHERE lb.user_id = p_user_id LIMIT 1),
        p_trophies,
        1000
    ) INTO v_self_trophies;

    -- Purge genuinely stale queue entries (>20s without heartbeat)
    DELETE FROM public.matchmaking_queue AS q
    WHERE q.updated_at < NOW() - INTERVAL '20 seconds';

    -- Close only truly abandoned (>3 minutes) non-private matches as 'cancelled' (never fake 'finished' draws)
    UPDATE public.matches AS m
    SET status = 'cancelled'
    WHERE (m.player1_id = p_user_id OR m.player2_id = p_user_id)
      AND m.status NOT IN ('finished', 'cancelled')
      AND COALESCE(m.is_private, FALSE) = FALSE
      AND m.created_at < NOW() - INTERVAL '3 minutes';

    -- Measure caller's accumulated wait time in current search
    SELECT q.created_at INTO v_my_created_at
    FROM public.matchmaking_queue AS q
    WHERE q.user_id = p_user_id
      AND q.updated_at > NOW() - INTERVAL '20 seconds'
    LIMIT 1;

    IF v_my_created_at IS NOT NULL THEN
        v_my_wait_seconds := GREATEST(0, EXTRACT(EPOCH FROM (NOW() - v_my_created_at)));
    END IF;

    -- Tier 1 (0s-4s): Prefer fresh opponent within expanding trophy band
    SELECT q.id, q.user_id
    INTO v_queue_id, v_opponent_id
    FROM public.matchmaking_queue AS q
    WHERE q.user_id != p_user_id
      AND q.updated_at > NOW() - INTERVAL '20 seconds'
      AND (p_last_opponent_id IS NULL OR q.user_id != p_last_opponent_id)
      AND ABS(COALESCE(q.trophies, 1000) - v_self_trophies)
          <= (100 + (GREATEST(v_my_wait_seconds, EXTRACT(EPOCH FROM (NOW() - q.created_at))) * 30))
    ORDER BY
      ABS(COALESCE(q.trophies, 1000) - v_self_trophies) ASC,
      q.created_at ASC
    LIMIT 1
    FOR UPDATE SKIP LOCKED;

    -- Tier 2 (>=4s wait): Relax trophy band for a fresh opponent
    IF v_opponent_id IS NULL THEN
        SELECT q.id, q.user_id
        INTO v_queue_id, v_opponent_id
        FROM public.matchmaking_queue AS q
        WHERE q.user_id != p_user_id
          AND q.updated_at > NOW() - INTERVAL '20 seconds'
          AND (p_last_opponent_id IS NULL OR q.user_id != p_last_opponent_id)
          AND (q.created_at < NOW() - INTERVAL '4 seconds' OR v_my_wait_seconds >= 4)
        ORDER BY q.created_at ASC
        LIMIT 1
        FOR UPDATE SKIP LOCKED;
    END IF;

    -- Tier 3 (>=5s wait): Small-pool / consecutive opponent rescue (no permanent lock-out!)
    IF v_opponent_id IS NULL THEN
        SELECT q.id, q.user_id
        INTO v_queue_id, v_opponent_id
        FROM public.matchmaking_queue AS q
        WHERE q.user_id != p_user_id
          AND q.updated_at > NOW() - INTERVAL '20 seconds'
          AND (q.created_at < NOW() - INTERVAL '5 seconds' OR v_my_wait_seconds >= 5)
        ORDER BY q.created_at ASC
        LIMIT 1
        FOR UPDATE SKIP LOCKED;
    END IF;

    IF v_opponent_id IS NOT NULL THEN
        DELETE FROM public.matchmaking_queue AS q WHERE q.id = v_queue_id;
        DELETE FROM public.matchmaking_queue AS q WHERE q.user_id = p_user_id;

        UPDATE public.matches AS m
        SET status = 'cancelled'
        WHERE (m.player1_id = v_opponent_id OR m.player2_id = v_opponent_id)
          AND m.status NOT IN ('finished', 'cancelled')
          AND COALESCE(m.is_private, FALSE) = FALSE
          AND m.created_at < NOW() - INTERVAL '3 minutes';

        -- Smart Anti-Farming: allow unlimited consecutive matches, but switch to friendly after 3 ranked in 15m
        SELECT COUNT(*)::INT INTO v_recent_pair_count
        FROM public.matches AS m
        WHERE COALESCE(m.is_ghost_match, FALSE) = FALSE
          AND COALESCE(m.is_friendly, FALSE) = FALSE
          AND COALESCE(m.is_private, FALSE) = FALSE
          AND m.status <> 'cancelled'
          AND m.created_at > NOW() - INTERVAL '15 minutes'
          AND (
              (m.player1_id = p_user_id AND m.player2_id = v_opponent_id)
              OR (m.player1_id = v_opponent_id AND m.player2_id = p_user_id)
          );

        IF v_recent_pair_count >= 3 THEN
            v_is_friendly := TRUE;
        END IF;

        v_seed := FLOOR(RANDOM() * 2147483647)::BIGINT;
        v_question_ids := public.generate_match_question_ids();

        INSERT INTO public.matches (
            player1_id, player2_id, seed, status, question_ids,
            current_question, is_private, is_ghost_match, is_friendly, created_at
        )
        VALUES (
            v_opponent_id, p_user_id, v_seed, 'matched', v_question_ids,
            0, FALSE, FALSE, v_is_friendly, NOW()
        )
        RETURNING id INTO v_match_id;

        INSERT INTO public.match_participants (match_id, user_id, is_ready, current_score, current_question_index)
        VALUES
            (v_match_id, v_opponent_id, FALSE, 0, 0),
            (v_match_id, p_user_id, FALSE, 0, 0);

        RETURN QUERY SELECT v_match_id, v_opponent_id, p_user_id, v_seed, v_question_ids;
    ELSE
        INSERT INTO public.matchmaking_queue (user_id, app_version, trophies, updated_at, created_at)
        VALUES (p_user_id, COALESCE(p_app_version, '1.0.13'), v_self_trophies, NOW(), NOW())
        ON CONFLICT (user_id) DO UPDATE SET
            app_version = EXCLUDED.app_version,
            trophies = EXCLUDED.trophies,
            created_at = CASE
                WHEN public.matchmaking_queue.updated_at < NOW() - INTERVAL '20 seconds'
                THEN NOW()
                ELSE public.matchmaking_queue.created_at
            END,
            updated_at = NOW();

        RETURN;
    END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.find_or_create_match(uuid, text, integer, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.find_or_create_match(uuid, text, integer, uuid) TO authenticated, service_role;

-- 6) Harden submit_answer: forbid score mutation after match is finished or player finished/forfeited
CREATE OR REPLACE FUNCTION public.submit_answer(
    p_match_id uuid,
    p_user_id uuid,
    p_question_index integer,
    p_is_correct boolean,
    p_time_left integer
)
RETURNS TABLE(new_score integer, opponent_score integer)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
  v_points_earned INT := 0;
  v_my_new_score INT;
  v_opp_score INT := 0;
BEGIN
  IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  IF p_is_correct THEN
    v_points_earned := 10 + GREATEST(0, LEAST(COALESCE(p_time_left, 0), 15));
  ELSE
    v_points_earned := 0;
  END IF;

  -- Idempotency + post-finish freeze guard
  UPDATE public.match_participants AS mp
  SET
    current_score = COALESCE(mp.current_score, 0) + v_points_earned,
    current_question_index = p_question_index + 1
  WHERE mp.match_id = p_match_id
    AND mp.user_id = p_user_id
    AND mp.finished_at IS NULL
    AND COALESCE(mp.forfeited, FALSE) = FALSE
    AND p_question_index BETWEEN 0 AND 4
    AND COALESCE(mp.current_question_index, 0) <= p_question_index
    AND EXISTS (
      SELECT 1 FROM public.matches AS m
      WHERE m.id = p_match_id
        AND m.status NOT IN ('finished', 'cancelled')
    )
  RETURNING mp.current_score INTO v_my_new_score;

  IF v_my_new_score IS NULL THEN
    SELECT COALESCE(mp.current_score, 0)
    INTO v_my_new_score
    FROM public.match_participants AS mp
    WHERE mp.match_id = p_match_id AND mp.user_id = p_user_id
    LIMIT 1;
  END IF;

  SELECT COALESCE(mp.current_score, 0)
  INTO v_opp_score
  FROM public.match_participants AS mp
  WHERE mp.match_id = p_match_id AND mp.user_id != p_user_id
  LIMIT 1;

  RETURN QUERY SELECT COALESCE(v_my_new_score, 0), COALESCE(v_opp_score, 0);
END;
$function$;

REVOKE ALL ON FUNCTION public.submit_answer(uuid, uuid, integer, boolean, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_answer(uuid, uuid, integer, boolean, integer) TO authenticated, service_role;

-- 7) Atomic Match Completion Barrier & Forfeit RPC: mark_player_finished
CREATE OR REPLACE FUNCTION public.mark_player_finished(
    p_match_id uuid,
    p_user_id uuid,
    p_forfeit boolean DEFAULT FALSE
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
    v_match RECORD;
    v_my_score INT := 0;
    v_my_finished_at TIMESTAMPTZ;
    v_my_forfeited BOOLEAN := FALSE;
    v_opp_score INT := 0;
    v_opp_q INT := 0;
    v_opp_finished_at TIMESTAMPTZ;
    v_opp_forfeited BOOLEAN := FALSE;
    v_wait_elapsed INT := 0;
    v_both_finished BOOLEAN := FALSE;
    v_can_force BOOLEAN := FALSE;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id THEN
        RAISE EXCEPTION 'Unauthorized';
    END IF;

    -- Lock match row atomically to prevent concurrent settlement races
    SELECT m.id, m.status, COALESCE(m.is_ghost_match, FALSE) AS is_ghost, m.winner_id
    INTO v_match
    FROM public.matches AS m
    WHERE m.id = p_match_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'المباراة غير موجودة';
    END IF;

    UPDATE public.match_participants AS mp
    SET finished_at = COALESCE(mp.finished_at, NOW()),
        forfeited = CASE
            WHEN v_match.status = 'finished' THEN COALESCE(mp.forfeited, FALSE)
            ELSE COALESCE(mp.forfeited, FALSE) OR COALESCE(p_forfeit, FALSE)
        END
    WHERE mp.match_id = p_match_id
      AND mp.user_id = p_user_id
    RETURNING
        COALESCE(mp.current_score, 0),
        mp.finished_at,
        COALESCE(mp.forfeited, FALSE)
    INTO v_my_score, v_my_finished_at, v_my_forfeited;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'غير مصرح لك بالوصول لهذه المباراة';
    END IF;

    IF v_match.is_ghost THEN
        SELECT GREATEST(COALESCE(m.ghost_score, 0), COALESCE(gr.total_score, 0))
        INTO v_opp_score
        FROM public.matches AS m
        LEFT JOIN public.ghost_recordings AS gr ON gr.id = m.source_ghost_recording_id
        WHERE m.id = p_match_id;

        RETURN jsonb_build_object(
            'status', 'ready_to_finish',
            'both_finished', TRUE,
            'can_force_finish', TRUE,
            'wait_elapsed_seconds', 0,
            'my_score', v_my_score,
            'opponent_score', COALESCE(v_opp_score, 0),
            'opponent_question_index', 5,
            'opponent_finished', TRUE,
            'opponent_forfeited', FALSE,
            'match_status', v_match.status
        );
    END IF;

    SELECT
        COALESCE(mp.current_score, 0),
        COALESCE(mp.current_question_index, 0),
        mp.finished_at,
        COALESCE(mp.forfeited, FALSE)
    INTO v_opp_score, v_opp_q, v_opp_finished_at, v_opp_forfeited
    FROM public.match_participants AS mp
    WHERE mp.match_id = p_match_id
      AND mp.user_id != p_user_id
    LIMIT 1;

    v_wait_elapsed := GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (NOW() - v_my_finished_at)))::INT);
    v_both_finished := (v_match.status = 'finished')
        OR (v_opp_finished_at IS NOT NULL)
        OR COALESCE(v_opp_forfeited, FALSE)
        OR COALESCE(v_my_forfeited, FALSE);
    v_can_force := v_both_finished OR (v_wait_elapsed >= 20);

    RETURN jsonb_build_object(
        'status', CASE WHEN v_can_force THEN 'ready_to_finish' ELSE 'waiting_opponent' END,
        'both_finished', v_both_finished,
        'can_force_finish', v_can_force,
        'wait_elapsed_seconds', v_wait_elapsed,
        'my_score', v_my_score,
        'opponent_score', COALESCE(v_opp_score, 0),
        'opponent_question_index', COALESCE(v_opp_q, 0),
        'opponent_finished', (v_opp_finished_at IS NOT NULL) OR COALESCE(v_opp_forfeited, FALSE),
        'opponent_forfeited', COALESCE(v_opp_forfeited, FALSE),
        'match_status', v_match.status
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.mark_player_finished(uuid, uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_player_finished(uuid, uuid, boolean) TO authenticated, service_role;

-- 8) Upgrade finish_match (exact signature & return table — 0 Overloads, 100% backward compatible):
--    - Atomic row lock on matches (FOR UPDATE).
--    - Server-authoritative 20s guard against premature settlement by v1.4.1+ clients.
--    - Single immutable winner_id lock once matches.status = 'finished' (kills Double-Winner Paradox!).
--    - Fair forfeit winner override + rewards_settled idempotency guard.
CREATE OR REPLACE FUNCTION public.finish_match(
    p_match_id uuid,
    p_user_id uuid
)
RETURNS TABLE(winner_user_id uuid, my_final_score integer, opponent_final_score integer, trophies_delta integer, my_total_trophies integer)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
  v_my_score INT := 0;
  v_opp_id UUID;
  v_opp_score INT := 0;
  v_ghost_score INT := 0;
  v_the_winner UUID := NULL;
  v_trophies_delta INT := 0;
  v_my_new_trophies INT := 1000;
  v_prev_finished_at TIMESTAMPTZ;
  v_already_settled BOOLEAN := FALSE;
  v_my_forfeited BOOLEAN := FALSE;
  v_opp_finished_at TIMESTAMPTZ;
  v_opp_forfeited BOOLEAN := FALSE;
  v_match_status TEXT := 'matched';
  v_existing_winner_id UUID := NULL;
  v_display_name TEXT := 'لاعب';
  v_cur_streak INT := 0;
  v_new_streak INT := 0;
  v_cur_trophies INT := 1000;
  v_arena_multiplier FLOAT := 1.2;
  v_correct_est INT := 0;
  v_match_coins INT := 0;
  v_xp_to_add INT := 0;
  v_is_friendly BOOLEAN := FALSE;
  v_is_ghost BOOLEAN := FALSE;
  v_i_won BOOLEAN := FALSE;
  v_i_lost BOOLEAN := FALSE;
BEGIN
  IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  DELETE FROM public.matchmaking_queue AS q WHERE q.user_id = p_user_id;

  -- Lock match row atomically so both players cannot race on winner_id
  SELECT
    COALESCE(m.status, 'matched'),
    m.winner_id,
    COALESCE(m.is_friendly, FALSE),
    COALESCE(m.is_ghost_match, FALSE)
  INTO v_match_status, v_existing_winner_id, v_is_friendly, v_is_ghost
  FROM public.matches AS m
  WHERE m.id = p_match_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'المباراة غير موجودة';
  END IF;

  IF v_match_status = 'cancelled' THEN
    RAISE EXCEPTION 'تم إلغاء هذه المباراة';
  END IF;

  SELECT
    mp.finished_at,
    COALESCE(mp.rewards_settled, FALSE),
    COALESCE(mp.forfeited, FALSE),
    COALESCE(mp.current_score, 0)
  INTO v_prev_finished_at, v_already_settled, v_my_forfeited, v_my_score
  FROM public.match_participants AS mp
  WHERE mp.match_id = p_match_id AND mp.user_id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'غير مصرح لك بالوصول لهذه المباراة';
  END IF;

  IF v_is_ghost THEN
    SELECT
      COALESCE(m.ghost_score, 0),
      COALESCE(gr.total_score, 0)
    INTO v_opp_score, v_ghost_score
    FROM public.matches AS m
    LEFT JOIN public.ghost_recordings AS gr ON gr.id = m.source_ghost_recording_id
    WHERE m.id = p_match_id;

    v_opp_score := GREATEST(COALESCE(v_opp_score, 0), COALESCE(v_ghost_score, 0));
    v_opp_id := NULL;
  ELSE
    SELECT
      mp.user_id,
      COALESCE(mp.current_score, 0),
      mp.finished_at,
      COALESCE(mp.forfeited, FALSE)
    INTO v_opp_id, v_opp_score, v_opp_finished_at, v_opp_forfeited
    FROM public.match_participants AS mp
    WHERE mp.match_id = p_match_id AND mp.user_id != p_user_id
    LIMIT 1;
  END IF;

  -- Server-authoritative 20s wait guard for barrier-aware (v1.4.1+) clients.
  -- Legacy clients (v1.3.1/v1.4.0) have v_prev_finished_at IS NULL and remain 100% compatible.
  IF NOT v_is_ghost
     AND v_match_status <> 'finished'
     AND v_prev_finished_at IS NOT NULL
     AND NOT v_my_forfeited
     AND v_opp_finished_at IS NULL
     AND NOT v_opp_forfeited
     AND NOW() < v_prev_finished_at + INTERVAL '20 seconds' THEN
    RAISE EXCEPTION 'WAITING_OPPONENT';
  END IF;

  -- Mark participant finished (rewards_settled set below after computing delta)
  UPDATE public.match_participants AS mp
  SET finished_at = COALESCE(mp.finished_at, NOW())
  WHERE mp.match_id = p_match_id AND mp.user_id = p_user_id
  RETURNING COALESCE(mp.current_score, 0) INTO v_my_score;

  SELECT COALESCE(up.win_streak, 0) INTO v_cur_streak
  FROM public.user_progress AS up
  WHERE up.user_id = p_user_id
  LIMIT 1;
  v_cur_streak := COALESCE(v_cur_streak, 0);

  SELECT COALESCE(lb.trophies, 1000) INTO v_cur_trophies
  FROM public.leaderboard AS lb
  WHERE lb.user_id = p_user_id
  LIMIT 1;
  v_cur_trophies := COALESCE(v_cur_trophies, 1000);

  -- Lock single authoritative winner once match status becomes 'finished'
  IF v_match_status = 'finished' THEN
    v_the_winner := v_existing_winner_id;
  ELSE
    IF NOT v_is_ghost AND v_opp_forfeited AND NOT v_my_forfeited THEN
      v_the_winner := p_user_id;
    ELSIF NOT v_is_ghost AND v_my_forfeited AND NOT v_opp_forfeited THEN
      IF v_opp_id IS NOT NULL AND EXISTS(SELECT 1 FROM auth.users AS au WHERE au.id = v_opp_id) THEN
        v_the_winner := v_opp_id;
      ELSE
        v_the_winner := NULL;
      END IF;
    ELSIF v_my_score > COALESCE(v_opp_score, 0) THEN
      v_the_winner := p_user_id;
    ELSIF COALESCE(v_opp_score, 0) > v_my_score THEN
      IF v_opp_id IS NOT NULL AND EXISTS(SELECT 1 FROM auth.users AS au WHERE au.id = v_opp_id) THEN
        v_the_winner := v_opp_id;
      ELSE
        v_the_winner := NULL;
      END IF;
    ELSE
      v_the_winner := NULL;
    END IF;

    UPDATE public.matches AS m
    SET status = 'finished', winner_id = v_the_winner
    WHERE m.id = p_match_id;
  END IF;

  v_i_won := (v_the_winner IS NOT NULL AND v_the_winner = p_user_id);
  v_i_lost := (v_the_winner IS NOT NULL AND v_the_winner != p_user_id)
      OR (v_is_ghost AND COALESCE(v_opp_score, 0) > v_my_score)
      OR (NOT v_is_ghost AND v_my_forfeited AND NOT v_opp_forfeited);

  IF v_i_won THEN
    v_new_streak := v_cur_streak + 1;
    v_trophies_delta := 25 + LEAST(v_new_streak * 2, 10);
  ELSIF v_i_lost THEN
    IF v_is_friendly = TRUE THEN
      v_new_streak := v_cur_streak;
      v_trophies_delta := 0;
    ELSIF NOT v_already_settled AND NOT v_my_forfeited AND EXISTS (
      SELECT 1 FROM public.user_inventory AS ui
      WHERE ui.user_id = p_user_id AND ui.item_id = 'powerup_shield'
    ) THEN
      DELETE FROM public.user_inventory AS ui
      WHERE ui.user_id = p_user_id AND ui.item_id = 'powerup_shield';
      v_new_streak := v_cur_streak;
      v_trophies_delta := 0;
    ELSE
      v_new_streak := 0;
      v_trophies_delta := -12;
    END IF;
  ELSE
    v_new_streak := v_cur_streak;
    v_trophies_delta := 5;
  END IF;

  IF v_is_friendly = TRUE THEN
    v_trophies_delta := 0;
    v_new_streak := v_cur_streak;
  END IF;

  IF NOT v_already_settled THEN
    UPDATE public.match_participants AS mp
    SET rewards_settled = TRUE
    WHERE mp.match_id = p_match_id AND mp.user_id = p_user_id;

    v_xp_to_add := COALESCE(v_my_score, 0);
    IF v_xp_to_add > 0 AND EXISTS (
      SELECT 1 FROM public.user_inventory AS ui
      WHERE ui.user_id = p_user_id AND ui.item_id = 'powerup_xp_banner'
    ) THEN
      DELETE FROM public.user_inventory AS ui
      WHERE ui.user_id = p_user_id AND ui.item_id = 'powerup_xp_banner';
      v_xp_to_add := v_xp_to_add * 2;
    END IF;

    SELECT COALESCE(
      (SELECT up.display_name FROM public.user_progress AS up WHERE up.user_id = p_user_id LIMIT 1),
      (SELECT lb.display_name FROM public.leaderboard AS lb WHERE lb.user_id = p_user_id LIMIT 1),
      'لاعب'
    ) INTO v_display_name;

    INSERT INTO public.leaderboard (
      user_id,
      display_name,
      score,
      trophies,
      wins_count,
      matches_count,
      updated_at
    )
    VALUES (
      p_user_id,
      v_display_name,
      v_xp_to_add,
      GREATEST(800, 1000 + v_trophies_delta),
      CASE WHEN v_i_won THEN 1 ELSE 0 END,
      1,
      NOW()
    )
    ON CONFLICT (user_id) DO UPDATE SET
      score = COALESCE(public.leaderboard.score, 0) + v_xp_to_add,
      trophies = GREATEST(800, COALESCE(public.leaderboard.trophies, 1000) + v_trophies_delta),
      wins_count = COALESCE(public.leaderboard.wins_count, 0) + CASE WHEN v_i_won THEN 1 ELSE 0 END,
      matches_count = COALESCE(public.leaderboard.matches_count, 0) + 1,
      updated_at = NOW()
    RETURNING trophies INTO v_my_new_trophies;

    IF v_my_new_trophies >= 1850 THEN v_arena_multiplier := 2.5;
    ELSIF v_my_new_trophies >= 1600 THEN v_arena_multiplier := 2.0;
    ELSIF v_my_new_trophies >= 1400 THEN v_arena_multiplier := 1.8;
    ELSIF v_my_new_trophies >= 1200 THEN v_arena_multiplier := 1.5;
    ELSIF v_my_new_trophies >= 1000 THEN v_arena_multiplier := 1.2;
    ELSE v_arena_multiplier := 1.0;
    END IF;

    IF v_my_score > 0 THEN
      v_correct_est := GREATEST(1, LEAST(5, FLOOR(v_my_score / 18.0)::INT));
    ELSE
      v_correct_est := 0;
    END IF;

    v_match_coins := FLOOR((10.0 + v_correct_est * 3.0) * v_arena_multiplier)::INT;

    UPDATE public.user_progress AS up
    SET
      total_score = COALESCE(up.total_score, 0) + v_xp_to_add,
      high_score = GREATEST(COALESCE(up.high_score, 0), v_xp_to_add),
      coins = COALESCE(up.coins, 100) + v_match_coins,
      win_streak = v_new_streak,
      updated_at = NOW()
    WHERE up.user_id = p_user_id;
  ELSE
    v_trophies_delta := 0;
    SELECT COALESCE(lb.trophies, 1000) INTO v_my_new_trophies
    FROM public.leaderboard AS lb
    WHERE lb.user_id = p_user_id;
  END IF;

  RETURN QUERY SELECT
    v_the_winner,
    COALESCE(v_my_score, 0),
    COALESCE(v_opp_score, 0),
    v_trophies_delta,
    COALESCE(v_my_new_trophies, 1000);
END;
$function$;

REVOKE ALL ON FUNCTION public.finish_match(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.finish_match(uuid, uuid) TO authenticated, service_role;

-- 9) Atomic Rematch: lock parent match row FOR UPDATE so simultaneous taps share ONE rematch room
CREATE OR REPLACE FUNCTION public.create_instant_rematch(
    p_parent_match_id uuid,
    p_user_id uuid
)
RETURNS TABLE(match_id uuid, player1_id uuid, player2_id uuid, seed bigint, question_ids text[], is_friendly boolean)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
    v_old_match RECORD;
    v_existing_rematch RECORD;
    v_new_match_id UUID;
    v_new_seed BIGINT;
    v_new_questions TEXT[];
    v_rematch_count INT := 0;
    v_is_friendly BOOLEAN := FALSE;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id THEN
        RAISE EXCEPTION 'Unauthorized';
    END IF;

    PERFORM public._assert_player_allowed(p_user_id, 'online');

    -- Lock parent match atomically so simultaneous rematch clicks cannot create 2 child rooms
    SELECT m.id, m.player1_id, m.player2_id,
           COALESCE(m.rematch_count, 0) AS count,
           COALESCE(m.is_friendly, FALSE) AS is_friendly,
           COALESCE(m.is_private, FALSE) AS is_private
    INTO v_old_match
    FROM public.matches AS m
    WHERE m.id = p_parent_match_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'المباراة الأصلية غير موجودة';
    END IF;

    IF v_old_match.player1_id != p_user_id AND v_old_match.player2_id != p_user_id THEN
        RAISE EXCEPTION 'غير مصرح لك بتجديد هذه المباراة';
    END IF;

    SELECT m.id, m.player1_id, m.player2_id, m.seed, m.question_ids,
           COALESCE(m.is_friendly, FALSE) AS friendly
    INTO v_existing_rematch
    FROM public.matches AS m
    WHERE m.parent_match_id = p_parent_match_id
    LIMIT 1;

    IF v_existing_rematch.id IS NOT NULL THEN
        RETURN QUERY SELECT
            v_existing_rematch.id,
            v_existing_rematch.player1_id,
            v_existing_rematch.player2_id,
            v_existing_rematch.seed,
            v_existing_rematch.question_ids,
            v_existing_rematch.friendly;
        RETURN;
    END IF;

    v_rematch_count := v_old_match.count + 1;
    IF v_rematch_count >= 3 OR v_old_match.is_friendly OR v_old_match.is_private THEN
        v_is_friendly := TRUE;
    END IF;

    v_new_seed := FLOOR(RANDOM() * 2147483647)::BIGINT;
    v_new_questions := public.generate_match_question_ids();

    INSERT INTO public.matches (
        parent_match_id, player1_id, player2_id, seed, question_ids,
        status, is_ghost_match, is_friendly, rematch_count, created_at
    )
    VALUES (
        p_parent_match_id, v_old_match.player1_id, v_old_match.player2_id, v_new_seed, v_new_questions,
        'matched', FALSE, v_is_friendly, v_rematch_count, NOW()
    )
    RETURNING id INTO v_new_match_id;

    INSERT INTO public.match_participants (match_id, user_id, current_score, is_ready)
    VALUES
        (v_new_match_id, v_old_match.player1_id, 0, FALSE),
        (v_new_match_id, v_old_match.player2_id, 0, FALSE);

    RETURN QUERY SELECT
        v_new_match_id,
        v_old_match.player1_id,
        v_old_match.player2_id,
        v_new_seed,
        v_new_questions,
        v_is_friendly;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_instant_rematch(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_instant_rematch(uuid, uuid) TO authenticated, service_role;

-- ============================================================================
-- Migration 027f: Security Hardening (Revoke 17 Unused anon Grants + Preserve
-- check_is_admin() for 5 Public RLS SELECT Policies), Atomic confirm_ready
-- (FOR UPDATE + Strict Auth Guard + Cancelled/Finished Handling), and Unified
-- 3-Minute 'cancelled' Stale Cleanup in find_or_create_ghost_match.
-- Target: Live Supabase (khatzzpqxaiwuoodgcst) — 100% Additive & Backward-Safe
-- Compatible with v1.3.1+25, v1.4.0+26, and v1.4.1+27 (0 Overloads, 0 App Rebuild).
-- ============================================================================

-- 1) Scope admin-only tombstone policy strictly to authenticated (leave the 5 shared
--    {public} SELECT policies on store_items/library_*/quiz_* untouched and keep
--    check_is_admin() executable by anon so guests never hit ERROR 42501).
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'library_item_tombstones'
      AND policyname = 'Admins read library tombstones'
  ) THEN
    ALTER POLICY "Admins read library tombstones"
      ON public.library_item_tombstones
      TO authenticated;
  END IF;
END $$;

-- 2) Fortify confirm_ready (exact signature & return table — 0 Overloads):
--    - Strict ownership guard (rejects NULL auth.uid() or mismatched caller for non-service roles)
--    - Atomic FOR UPDATE lock on public.matches before updating readiness & started_at
--    - Rejects 'cancelled' matches explicitly; returns actual 'finished' state when finished
CREATE OR REPLACE FUNCTION public.confirm_ready(
    p_match_id uuid,
    p_user_id uuid
)
RETURNS TABLE(both_ready boolean, match_status text, start_at timestamp with time zone)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
  v_ready_count INT := 0;
  v_current_status TEXT;
  v_start_time TIMESTAMPTZ;
BEGIN
  IF COALESCE(NULLIF(auth.role(), ''), NULLIF(current_setting('role', TRUE), 'none'), 'postgres')
       NOT IN ('service_role', 'postgres', 'supabase_admin')
     AND (auth.uid() IS NULL OR auth.uid() IS DISTINCT FROM p_user_id) THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  -- Lock match row atomically so simultaneous readiness taps cannot diverge on started_at
  SELECT m.status, m.started_at
  INTO v_current_status, v_start_time
  FROM public.matches AS m
  WHERE m.id = p_match_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'المباراة غير موجودة';
  END IF;

  IF v_current_status = 'cancelled' THEN
    RAISE EXCEPTION 'تم إلغاء هذه المباراة';
  END IF;

  IF v_current_status = 'finished' THEN
    RETURN QUERY SELECT FALSE, 'finished'::TEXT, v_start_time;
    RETURN;
  END IF;

  -- Guarantee this player is removed from matchmaking_queue so background heartbeats are no-ops
  DELETE FROM public.matchmaking_queue AS q
  WHERE q.user_id = p_user_id;

  -- Mark this player ready
  UPDATE public.match_participants AS mp
  SET is_ready = TRUE, ready_at = NOW()
  WHERE mp.match_id = p_match_id AND mp.user_id = p_user_id;

  -- Count ready participants
  SELECT COUNT(*) INTO v_ready_count
  FROM public.match_participants AS mp
  WHERE mp.match_id = p_match_id AND mp.is_ready = TRUE;

  -- When both ready (or already ready), preserve single authoritative started_at
  IF v_ready_count >= 2 THEN
    IF v_current_status IN ('matched', 'waiting') THEN
      v_start_time := NOW() + INTERVAL '3 seconds';
      UPDATE public.matches AS m
      SET status = 'ready', started_at = v_start_time
      WHERE m.id = p_match_id;
    END IF;

    RETURN QUERY SELECT TRUE, 'ready'::TEXT, v_start_time;
  ELSE
    RETURN QUERY SELECT FALSE, COALESCE(v_current_status, 'matched'), v_start_time;
  END IF;
END;
$function$;

-- 3) Fortify find_or_create_ghost_match (exact signature & return table — 0 Overloads):
--    - Strict ownership guard (rejects NULL auth.uid() or mismatched caller for non-service roles)
--    - Unified 3-minute 'cancelled' stale cleanup (never prematurely closes active matches as 'finished'!)
CREATE OR REPLACE FUNCTION public.find_or_create_ghost_match(
    p_user_id uuid,
    p_trophies integer DEFAULT 1000
)
RETURNS TABLE(
    match_id uuid,
    ghost_user_id uuid,
    ghost_name text,
    ghost_avatar_index integer,
    ghost_frame text,
    ghost_level integer,
    ghost_trophies integer,
    seed bigint,
    question_ids text[],
    timeline jsonb,
    is_friendly boolean,
    daily_ghost_count integer,
    is_human_match boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
    v_daily_count INT := 0;
    v_is_friendly BOOLEAN := FALSE;
    v_ghost RECORD;
    v_new_match_id UUID;
    v_self_trophies INT := 1000;
    v_recent_match RECORD;
    v_opp_id UUID;
BEGIN
    IF COALESCE(NULLIF(auth.role(), ''), NULLIF(current_setting('role', TRUE), 'none'), 'postgres')
         NOT IN ('service_role', 'postgres', 'supabase_admin')
       AND (auth.uid() IS NULL OR auth.uid() IS DISTINCT FROM p_user_id) THEN
        RAISE EXCEPTION 'Unauthorized';
    END IF;

    PERFORM public._assert_player_allowed(p_user_id, 'ghost_match');

    DELETE FROM public.matchmaking_queue AS q WHERE q.user_id = p_user_id;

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
        v_opp_id := CASE
            WHEN v_recent_match.player1_id = p_user_id THEN v_recent_match.player2_id
            ELSE v_recent_match.player1_id
        END;

        RETURN QUERY SELECT
            v_recent_match.id,
            v_opp_id,
            NULL::TEXT,
            NULL::INT,
            NULL::TEXT,
            NULL::INT,
            NULL::INT,
            v_recent_match.seed,
            v_recent_match.question_ids,
            NULL::JSONB,
            FALSE,
            0,
            TRUE;
        RETURN;
    END IF;

    SELECT COALESCE(
        (SELECT lb.trophies FROM public.leaderboard AS lb WHERE lb.user_id = p_user_id LIMIT 1),
        p_trophies,
        1000
    ) INTO v_self_trophies;

    -- Close only truly abandoned (>3 minutes) non-private matches as 'cancelled' (matching 027e)
    UPDATE public.matches AS m
    SET status = 'cancelled'
    WHERE (m.player1_id = p_user_id OR m.player2_id = p_user_id)
      AND m.status NOT IN ('finished', 'cancelled')
      AND COALESCE(m.is_private, FALSE) = FALSE
      AND m.created_at < NOW() - INTERVAL '3 minutes';

    SELECT COUNT(DISTINCT m.id)
    INTO v_daily_count
    FROM public.matches AS m
    WHERE m.player1_id = p_user_id
      AND m.is_ghost_match = TRUE
      AND m.created_at >= CURRENT_DATE::TIMESTAMPTZ;

    IF v_daily_count >= 15 THEN
        v_is_friendly := TRUE;
    END IF;

    SELECT g.id, g.user_id, g.display_name, g.avatar_index, g.equipped_frame,
           g.player_level, g.trophies, g.seed, g.question_ids, g.timeline, g.total_score
    INTO v_ghost
    FROM public.ghost_recordings AS g
    WHERE g.is_active = TRUE
      AND (g.user_id IS NULL OR g.user_id != p_user_id)
      AND g.id NOT IN (
          SELECT COALESCE(m.source_ghost_recording_id, '00000000-0000-0000-0000-000000000000'::UUID)
          FROM public.matches AS m
          WHERE m.player1_id = p_user_id
            AND m.is_ghost_match = TRUE
            AND m.created_at > NOW() - INTERVAL '2 hours'
      )
    ORDER BY
      (g.user_id IS NOT NULL) DESC,
      ABS(g.trophies - v_self_trophies) ASC,
      g.use_count ASC,
      RANDOM()
    LIMIT 1;

    IF v_ghost.id IS NULL THEN
        SELECT g.id, g.user_id, g.display_name, g.avatar_index, g.equipped_frame,
               g.player_level, g.trophies, g.seed, g.question_ids, g.timeline, g.total_score
        INTO v_ghost
        FROM public.ghost_recordings AS g
        WHERE g.is_active = TRUE
          AND (g.user_id IS NULL OR g.user_id != p_user_id)
        ORDER BY
          (g.user_id IS NOT NULL) DESC,
          ABS(g.trophies - v_self_trophies) ASC,
          g.use_count ASC,
          RANDOM()
        LIMIT 1;
    END IF;

    IF v_ghost.id IS NULL THEN
        RAISE EXCEPTION 'لا توجد تسجيلات أشباح متوفرة حالياً';
    END IF;

    UPDATE public.ghost_recordings AS g
    SET use_count = g.use_count + 1
    WHERE g.id = v_ghost.id;

    INSERT INTO public.matches (
        player1_id, player2_id, seed, status, question_ids,
        current_question, is_private, is_ghost_match, source_ghost_recording_id,
        is_friendly, ghost_score, created_at
    )
    VALUES (
        p_user_id, NULL, v_ghost.seed, 'matched', v_ghost.question_ids,
        0, FALSE, TRUE, v_ghost.id,
        v_is_friendly, COALESCE(v_ghost.total_score, 0), NOW()
    )
    RETURNING id INTO v_new_match_id;

    INSERT INTO public.match_participants (match_id, user_id, is_ready, current_score, current_question_index)
    VALUES (v_new_match_id, p_user_id, TRUE, 0, 0);

    RETURN QUERY SELECT
        v_new_match_id,
        v_ghost.user_id,
        v_ghost.display_name,
        v_ghost.avatar_index,
        v_ghost.equipped_frame,
        v_ghost.player_level,
        v_ghost.trophies,
        v_ghost.seed,
        v_ghost.question_ids,
        v_ghost.timeline,
        v_is_friendly,
        v_daily_count,
        FALSE;
END;
$function$;

-- 4) Category B (13 Authenticated-Only RPCs): REVOKE from PUBLIC, anon -> GRANT authenticated, service_role
--    (check_is_admin() intentionally preserved for anon due to 5 shared {public} SELECT RLS policies)
REVOKE ALL ON FUNCTION public.confirm_ready(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_ready(uuid, uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.find_or_create_ghost_match(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.find_or_create_ghost_match(uuid, integer) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.create_private_room(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_private_room(uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.save_ghost_timeline(uuid, uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_ghost_timeline(uuid, uuid, jsonb) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.purchase_store_item(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.purchase_store_item(uuid, text) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.create_guild(text, text, integer, text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_guild(text, text, integer, text, integer) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.join_guild(uuid, text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.join_guild(uuid, text, integer) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.leave_guild() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leave_guild() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.contribute_guild_score(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.contribute_guild_score(integer) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.report_diwan_message(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.report_diwan_message(uuid, text) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.create_live_quiz_session(text, text, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_live_quiz_session(text, text, jsonb) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.submit_live_quiz_answer(uuid, integer, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_live_quiz_answer(uuid, integer, boolean) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.update_live_quiz_session_state(uuid, text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_live_quiz_session_state(uuid, text, integer) TO authenticated, service_role;

-- 5) Category C (4 Internal Trigger Functions): REVOKE from PUBLIC, anon, authenticated
REVOKE ALL ON FUNCTION public.trg_fn_cms_auto_revision() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_fn_guard_store_item_delete() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_fn_sync_leaderboard_glory() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_fn_sync_user_progress_level() FROM PUBLIC, anon, authenticated;

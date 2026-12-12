-- ==============================================================================
-- 035: Stage-3 Total Direct-Write Lockdown (100% RPC-Only Writes)
-- ==============================================================================
-- Applied after `v1.5.3+32` (`min_version_code = 32`, `latest_version_code = 32`)
-- is published on Google Play and all client writes have migrated to hardened
-- `SECURITY DEFINER` RPCs (`sync_solo_progress_v2`, `sync_leaderboard_score_v2`,
-- `purchase_store_item`, `claim_conquest_chest`, `claim_inbox_reward`,
-- `claim_daily_login`, `find_or_create_match`, `cancel_waiting_match`,
-- `submit_answer`, `mark_player_finished`, `finish_match`, `confirm_ready`).
--
-- Uses non-destructive `ALTER POLICY` to lock all 7 direct `INSERT`/`UPDATE`
-- policies across the 5 sensitive tables (`user_progress`, `leaderboard`,
-- `user_inventory`, `matches`, `match_participants`) to `FALSE`, leaving:
--   - All `SELECT` policies 100% intact (Leaderboard, Profile, Realtime streams)
--   - All self-`DELETE` policies 100% intact (Account deletion & consumed powerups)
--   - All `033` BEFORE triggers intact as Defense-in-Depth Layer 2
--   - All `SECURITY DEFINER` RPCs running at 100% speed (bypass RLS cleanly)
-- ==============================================================================

-- 1. Lock direct INSERT/UPDATE on `public.user_progress`
ALTER POLICY "Users can insert own progress"
    ON public.user_progress
    WITH CHECK (FALSE);

ALTER POLICY "Users can update own progress"
    ON public.user_progress
    USING (FALSE)
    WITH CHECK (FALSE);

-- 2. Lock direct INSERT/UPDATE on `public.leaderboard`
ALTER POLICY "Users can insert own score"
    ON public.leaderboard
    WITH CHECK (FALSE);

ALTER POLICY "Users can update own score"
    ON public.leaderboard
    USING (FALSE)
    WITH CHECK (FALSE);

-- 3. Lock direct INSERT on `public.user_inventory`
ALTER POLICY "Owner insert user_inventory"
    ON public.user_inventory
    WITH CHECK (FALSE);

-- 4. Lock direct UPDATE on `public.matches`
ALTER POLICY "System updates matches"
    ON public.matches
    USING (FALSE)
    WITH CHECK (FALSE);

-- 5. Lock direct UPDATE on `public.match_participants`
ALTER POLICY "Users can update their own progress"
    ON public.match_participants
    USING (FALSE)
    WITH CHECK (FALSE);

-- ==============================================================================
-- 032: Zero-Downtime Supabase Advisors Hardening (`search_path` & RLS InitPlan)
-- ==============================================================================
-- Resolves:
--   1. `function_search_path_mutable` (2 -> 0):
--      - `public.calculate_level_and_title(integer)`
--      - `public.generate_match_question_ids()`
--   2. `auth_rls_initplan` (17 -> 0):
--      Wraps every bare `auth.uid()` call in `(SELECT auth.uid())` across all
--      17 legacy RLS policies using non-destructive `ALTER POLICY` (zero policy
--      gap, zero behavioral change, 100% compatible with v1.0.0 .. v1.5.2+).
-- ==============================================================================

-- 1. Lock search_path on the 2 remaining functions (zero signature/overload change)
ALTER FUNCTION public.calculate_level_and_title(INTEGER)
    SET search_path = public, auth;

ALTER FUNCTION public.generate_match_question_ids()
    SET search_path = public, auth;

-- 2. Wrap auth.uid() in (SELECT auth.uid()) on all 17 InitPlan policies
ALTER POLICY "Reporters see own reports"
    ON public.diwan_reports
    USING ((SELECT auth.uid()) = reporter_id OR (SELECT public.check_is_admin()));

ALTER POLICY "Users can delete own score"
    ON public.leaderboard
    USING ((SELECT auth.uid()) = user_id);

ALTER POLICY "Users can insert own score"
    ON public.leaderboard
    WITH CHECK ((SELECT auth.uid()) = user_id);

ALTER POLICY "Users can update own score"
    ON public.leaderboard
    USING ((SELECT auth.uid()) = user_id);

ALTER POLICY "Users can see participants in their match"
    ON public.match_participants
    USING (
        EXISTS (
            SELECT 1
            FROM public.matches m
            WHERE m.id = match_participants.match_id
              AND (m.player1_id = (SELECT auth.uid()) OR m.player2_id = (SELECT auth.uid()))
        )
    );

ALTER POLICY "Users can update their own progress"
    ON public.match_participants
    USING ((SELECT auth.uid()) = user_id);

ALTER POLICY "System updates matches"
    ON public.matches
    USING ((SELECT auth.uid()) = player1_id OR (SELECT auth.uid()) = player2_id);

ALTER POLICY "Users can see their matches"
    ON public.matches
    USING ((SELECT auth.uid()) = player1_id OR (SELECT auth.uid()) = player2_id);

ALTER POLICY "Players read own permissions"
    ON public.player_permissions
    USING ((SELECT auth.uid()) = user_id OR (SELECT public.check_is_admin()));

ALTER POLICY "Users manage own push tokens"
    ON public.player_push_tokens
    USING ((SELECT auth.uid()) = user_id OR (SELECT public.check_is_admin()))
    WITH CHECK ((SELECT auth.uid()) = user_id OR (SELECT public.check_is_admin()));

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

ALTER POLICY "Owner delete user_inventory"
    ON public.user_inventory
    USING ((SELECT auth.uid()) = user_id);

ALTER POLICY "Owner insert user_inventory"
    ON public.user_inventory
    WITH CHECK ((SELECT auth.uid()) = user_id);

ALTER POLICY "Owner read user_inventory"
    ON public.user_inventory
    USING ((SELECT auth.uid()) = user_id);

ALTER POLICY "Users can delete own progress"
    ON public.user_progress
    USING ((SELECT auth.uid()) = user_id);

ALTER POLICY "Users can insert own progress"
    ON public.user_progress
    WITH CHECK ((SELECT auth.uid()) = user_id);

ALTER POLICY "Users can update own progress"
    ON public.user_progress
    USING ((SELECT auth.uid()) = user_id);

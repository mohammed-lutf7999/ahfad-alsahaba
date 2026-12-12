-- ==============================================================================
-- 031: Fix Live Chat Realtime RLS (`42501 _is_user_owner`) & Replica Identity
-- ==============================================================================
-- Root cause fixed:
--   Migration 027a revoked EXECUTE on `public._is_user_owner(UUID)` from
--   PUBLIC, anon, and authenticated, while referencing `_is_user_owner(...)`
--   inside 5 RLS SELECT policies (`chat_messages`, `private_messages`,
--   `private_conversations`, `private_message_reports`, `user_blocks`).
--   Because Supabase Realtime evaluates RLS as `authenticated`/`anon`, every
--   live INSERT/UPDATE event on `chat_messages` and `private_messages` failed
--   silently with PostgreSQL ERROR 42501 (`permission denied for function
--   _is_user_owner`), forcing players to exit & re-enter chats to see messages.
--
-- Safety guarantees:
--   - Uses non-destructive `ALTER POLICY` (zero window without RLS policies).
--   - Zero impact on online multiplayer tables (`matches`, `match_participants`).
--   - Zero increase in `anon` SECURITY DEFINER surface (`ANON_SD_COUNT` unchanged).
--   - Zero `auth_rls_initplan` or `multiple_permissive_policies` warnings:
--     * `chat_messages` restricts `"Read diwan messages last 24h"` to
--       `authenticated` with `(SELECT public._check_is_owner())`, and adds a
--       non-overlapping `TO anon` policy with zero function calls.
--     * All authenticated-only tables use `(SELECT public._check_is_owner())`.
--   - `private_messages` SELECT policy allows participants to receive live
--     admin soft-delete UPDATEs (content is already redacted to
--     '[تم حذف الرسالة من الإدارة]' by `owner_moderate_private_chat`).
--   - `REPLICA IDENTITY FULL` enabled on `chat_messages` and `private_messages`.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. public.chat_messages: Split authenticated & anon SELECT policies cleanly
-- ------------------------------------------------------------------------------
ALTER POLICY "Read diwan messages last 24h"
    ON public.chat_messages
    TO authenticated
    USING (
        created_at >= NOW() - INTERVAL '24 hours'
        AND (
            channel NOT LIKE 'guild_%'
            OR EXISTS (
                SELECT 1
                FROM public.guild_members gm
                WHERE gm.user_id = (SELECT auth.uid())
                  AND ('guild_' || gm.guild_id::text) = channel
            )
            OR (SELECT public._check_is_owner())
        )
    );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'chat_messages'
          AND policyname = 'Anon read public diwan last 24h'
    ) THEN
        CREATE POLICY "Anon read public diwan last 24h"
            ON public.chat_messages FOR SELECT
            TO anon
            USING (
                created_at >= NOW() - INTERVAL '24 hours'
                AND channel NOT LIKE 'guild_%'
            );
    END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 2. public.private_messages: Fix 42501 & allow live admin-delete UPDATE events
-- ------------------------------------------------------------------------------
ALTER POLICY "Participants or owner read active private messages"
    ON public.private_messages
    TO authenticated
    USING (
        (expires_at > NOW() OR (preserved_until IS NOT NULL AND preserved_until > NOW()))
        AND (
            sender_id = (SELECT auth.uid())
            OR receiver_id = (SELECT auth.uid())
            OR (SELECT public._check_is_owner())
        )
    );

-- ------------------------------------------------------------------------------
-- 3. public.private_conversations: Fix 42501 for authenticated reads
-- ------------------------------------------------------------------------------
ALTER POLICY "Participants or owner read private conversations"
    ON public.private_conversations
    TO authenticated
    USING (
        user_a_id = (SELECT auth.uid())
        OR user_b_id = (SELECT auth.uid())
        OR (SELECT public._check_is_owner())
    );

-- ------------------------------------------------------------------------------
-- 4. public.private_message_reports: Fix 42501 for authenticated reads
-- ------------------------------------------------------------------------------
ALTER POLICY "Reporters or owner read private reports"
    ON public.private_message_reports
    TO authenticated
    USING (
        reporter_id = (SELECT auth.uid())
        OR (SELECT public._check_is_owner())
    );

-- ------------------------------------------------------------------------------
-- 5. public.user_blocks: Fix 42501 so clients can read their own block list
-- ------------------------------------------------------------------------------
ALTER POLICY "Users read own blocks"
    ON public.user_blocks
    TO authenticated
    USING (
        blocker_id = (SELECT auth.uid())
        OR (SELECT public._check_is_owner())
    );

-- ------------------------------------------------------------------------------
-- 6. Enable FULL Replica Identity & verify Realtime publication membership
-- ------------------------------------------------------------------------------
ALTER TABLE public.chat_messages REPLICA IDENTITY FULL;
ALTER TABLE public.private_messages REPLICA IDENTITY FULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = 'chat_messages'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_messages;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = 'private_messages'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.private_messages;
    END IF;
END $$;

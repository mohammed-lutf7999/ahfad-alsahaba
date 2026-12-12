-- ============================================================================
-- AUTO-GENERATED CANONICAL SCHEMA REFERENCE — DO NOT EDIT MANUALLY!
-- Domain: 06_diwan_guilds_and_live_arenas.sql (ديوان الأحفاد، فلتر الأخلاق، الكتائب، والبطولات الجماعية الحية)
-- Source: supabase/migrations/001..034 (42 migrations)
-- Generator: python tools/export_supabase_schema.py
-- Summary: 12 tables | 13 RLS policies | 25 indexes | 0 triggers | 31 functions
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. TABLES & COLUMN/CONSTRAINT EVOLUTION
-- ----------------------------------------------------------------------------

-- Table: public.chat_messages (origin: 018_diwan_live_chat.sql)
CREATE TABLE IF NOT EXISTS public.chat_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    player_code TEXT,
    display_name TEXT NOT NULL CHECK (char_length(BTRIM(display_name)) BETWEEN 1 AND 50),
    avatar_index INTEGER NOT NULL DEFAULT 0,
    user_rank TEXT NOT NULL DEFAULT 'فارس',
    content TEXT NOT NULL CHECK (char_length(BTRIM(content)) BETWEEN 1 AND 250),
    channel TEXT NOT NULL DEFAULT 'global',
    message_kind TEXT NOT NULL DEFAULT 'text' CHECK (message_kind IN ('text', 'challenge_invite')),
    invite_room_code TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- Effective ALTERs for public.chat_messages:
--   [018_diwan_live_chat.sql]
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS reply_to_id UUID REFERENCES public.chat_messages(id) ON DELETE SET NULL;
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS reply_preview TEXT;
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS guild_invite_id UUID;
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS reactions_summary JSONB NOT NULL DEFAULT '{}'::jsonb;
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.chat_messages
    ADD CONSTRAINT chat_messages_message_kind_check
    CHECK (message_kind IN ('text', 'challenge_invite', 'guild_recruit', 'victory_share'));
--   [031_fix_chat_realtime_rls_and_replica_identity.sql]
ALTER TABLE public.chat_messages REPLICA IDENTITY FULL;

-- Table: public.guild_members (origin: 019_guilds_and_live_arenas.sql)
CREATE TABLE IF NOT EXISTS public.guild_members (
    guild_id UUID NOT NULL REFERENCES public.guilds(id) ON DELETE CASCADE,
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    display_name TEXT NOT NULL DEFAULT 'فارس',
    avatar_index INTEGER NOT NULL DEFAULT 0,
    role TEXT NOT NULL DEFAULT 'عضو' CHECK (role IN ('قائد', 'نائب', 'عضو')),
    weekly_contribution INTEGER NOT NULL DEFAULT 0,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- Effective ALTERs for public.guild_members:
--   [019_guilds_and_live_arenas.sql]
ALTER TABLE public.guild_members ENABLE ROW LEVEL SECURITY;

-- Table: public.guilds (origin: 019_guilds_and_live_arenas.sql)
CREATE TABLE IF NOT EXISTS public.guilds (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT UNIQUE NOT NULL CHECK (char_length(BTRIM(name)) BETWEEN 3 AND 30),
    description TEXT NOT NULL DEFAULT '',
    banner_icon INTEGER NOT NULL DEFAULT 0,
    weekly_score BIGINT NOT NULL DEFAULT 0,
    total_score BIGINT NOT NULL DEFAULT 0,
    max_members INTEGER NOT NULL DEFAULT 30 CHECK (max_members BETWEEN 5 AND 30),
    leader_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- Effective ALTERs for public.guilds:
--   [019_guilds_and_live_arenas.sql]
ALTER TABLE public.guilds ENABLE ROW LEVEL SECURITY;

-- Table: public.live_quiz_participants (origin: 019_guilds_and_live_arenas.sql)
CREATE TABLE IF NOT EXISTS public.live_quiz_participants (
    session_id UUID NOT NULL REFERENCES public.live_quiz_sessions(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    display_name TEXT NOT NULL DEFAULT 'متسابق',
    avatar_index INTEGER NOT NULL DEFAULT 0,
    score INTEGER NOT NULL DEFAULT 0,
    correct_count INTEGER NOT NULL DEFAULT 0,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (session_id, user_id)
);
-- Effective ALTERs for public.live_quiz_participants:
--   [019_guilds_and_live_arenas.sql]
ALTER TABLE public.live_quiz_participants ENABLE ROW LEVEL SECURITY;

-- Table: public.live_quiz_sessions (origin: 019_guilds_and_live_arenas.sql)
CREATE TABLE IF NOT EXISTS public.live_quiz_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    pin_code VARCHAR(6) UNIQUE NOT NULL,
    title TEXT NOT NULL DEFAULT 'بطولة الفرسان الحية',
    category_id TEXT NOT NULL DEFAULT 'quran',
    host_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    status TEXT NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting', 'active', 'finished')),
    current_question_index INTEGER NOT NULL DEFAULT 0,
    question_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    participants_count INTEGER NOT NULL DEFAULT 0,
    expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '6 hours'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- Effective ALTERs for public.live_quiz_sessions:
--   [019_guilds_and_live_arenas.sql]
ALTER TABLE public.live_quiz_sessions ENABLE ROW LEVEL SECURITY;

-- Table: public.ethics_banned_words (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE TABLE IF NOT EXISTS public.ethics_banned_words (
    id BIGSERIAL PRIMARY KEY,
    word TEXT UNIQUE NOT NULL CHECK (char_length(BTRIM(word)) BETWEEN 2 AND 80),
    match_mode TEXT NOT NULL DEFAULT 'exact_word'
        CHECK (match_mode IN ('exact_word', 'root_substring', 'regex_guard')),
    dialect_tag TEXT NOT NULL DEFAULT 'general'
        CHECK (dialect_tag IN ('general', 'yemen', 'gulf', 'levant', 'egypt', 'maghreb', 'english', 'links')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- Effective ALTERs for public.ethics_banned_words:
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.ethics_banned_words ENABLE ROW LEVEL SECURITY;

-- Table: public.ethics_whitelist_words (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE TABLE IF NOT EXISTS public.ethics_whitelist_words (
    id BIGSERIAL PRIMARY KEY,
    word TEXT UNIQUE NOT NULL CHECK (char_length(BTRIM(word)) BETWEEN 2 AND 80),
    note TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- Effective ALTERs for public.ethics_whitelist_words:
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.ethics_whitelist_words ENABLE ROW LEVEL SECURITY;

-- Table: public.friendships (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE TABLE IF NOT EXISTS public.friendships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    requester_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    addressee_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'blocked')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (requester_id <> addressee_id),
    UNIQUE (requester_id, addressee_id)
);
-- Effective ALTERs for public.friendships:
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.friendships ENABLE ROW LEVEL SECURITY;

-- Table: public.private_conversations (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE TABLE IF NOT EXISTS public.private_conversations (
    conversation_key TEXT PRIMARY KEY,
    user_a_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    user_b_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    last_message_preview TEXT NOT NULL DEFAULT '',
    last_message_sender_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    last_message_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    message_count INTEGER NOT NULL DEFAULT 0 CHECK (message_count >= 0),
    is_frozen BOOLEAN NOT NULL DEFAULT FALSE,
    frozen_reason TEXT NOT NULL DEFAULT '',
    frozen_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    has_active_reports BOOLEAN NOT NULL DEFAULT FALSE,
    ethics_flag_count INTEGER NOT NULL DEFAULT 0 CHECK (ethics_flag_count >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (user_a_id < user_b_id)
);
-- Effective ALTERs for public.private_conversations:
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.private_conversations ENABLE ROW LEVEL SECURITY;

-- Table: public.private_message_reports (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE TABLE IF NOT EXISTS public.private_message_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    message_id UUID NOT NULL REFERENCES public.private_messages(id) ON DELETE CASCADE,
    conversation_key TEXT NOT NULL REFERENCES public.private_conversations(conversation_key) ON DELETE CASCADE,
    reporter_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    reported_user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    reason TEXT NOT NULL DEFAULT 'مخالفة آداب المحادثة الخاصة',
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'reviewed', 'dismissed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (message_id, reporter_id)
);
-- Effective ALTERs for public.private_message_reports:
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.private_message_reports ENABLE ROW LEVEL SECURITY;

-- Table: public.private_messages (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE TABLE IF NOT EXISTS public.private_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_key TEXT NOT NULL REFERENCES public.private_conversations(conversation_key) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    receiver_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    message_kind TEXT NOT NULL DEFAULT 'text'
        CHECK (message_kind IN ('text', 'quick_phrase', 'challenge_invite', 'guild_invite')),
    content TEXT NOT NULL CHECK (char_length(BTRIM(content)) BETWEEN 1 AND 500),
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    is_deleted_by_admin BOOLEAN NOT NULL DEFAULT FALSE,
    is_reported BOOLEAN NOT NULL DEFAULT FALSE,
    expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '14 days'),
    preserved_until TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (sender_id <> receiver_id)
);
-- Effective ALTERs for public.private_messages:
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.private_messages ENABLE ROW LEVEL SECURITY;
--   [031_fix_chat_realtime_rls_and_replica_identity.sql]
ALTER TABLE public.private_messages REPLICA IDENTITY FULL;

-- Table: public.user_blocks (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE TABLE IF NOT EXISTS public.user_blocks (
    blocker_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    blocked_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    reason TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (blocker_id, blocked_id),
    CHECK (blocker_id <> blocked_id)
);
-- Effective ALTERs for public.user_blocks:
--   [027a_sovereign_control_and_social_chat_schema.sql]
ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 2. ACTIVE RLS POLICIES
-- ----------------------------------------------------------------------------

-- Policy: "Anon read public diwan last 24h" ON public.chat_messages (latest: 031_fix_chat_realtime_rls_and_replica_identity.sql)
CREATE POLICY "Anon read public diwan last 24h"
            ON public.chat_messages FOR SELECT
            TO anon
            USING (
                created_at >= NOW() - INTERVAL '24 hours'
                AND channel NOT LIKE 'guild_%'
            );

-- Policy: "Read diwan messages last 24h" ON public.chat_messages (latest: 031_fix_chat_realtime_rls_and_replica_identity.sql)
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

-- Policy: "Public view guild members" ON public.guild_members (latest: 019_guilds_and_live_arenas.sql)
CREATE POLICY "Public view guild members"
    ON public.guild_members FOR SELECT
    TO anon, authenticated
    USING (TRUE);

-- Policy: "Public view guilds" ON public.guilds (latest: 019_guilds_and_live_arenas.sql)
CREATE POLICY "Public view guilds"
    ON public.guilds FOR SELECT
    TO anon, authenticated
    USING (TRUE);

-- Policy: "Authenticated view live participants" ON public.live_quiz_participants (latest: 019_guilds_and_live_arenas.sql)
CREATE POLICY "Authenticated view live participants"
    ON public.live_quiz_participants FOR SELECT
    TO authenticated
    USING (TRUE);

-- Policy: "Authenticated view live sessions" ON public.live_quiz_sessions (latest: 019_guilds_and_live_arenas.sql)
CREATE POLICY "Authenticated view live sessions"
    ON public.live_quiz_sessions FOR SELECT
    TO authenticated
    USING (TRUE);

-- Policy: "Admins manage ethics banned words" ON public.ethics_banned_words (latest: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE POLICY "Admins manage ethics banned words"
    ON public.ethics_banned_words FOR ALL
    TO authenticated
    USING (public.check_is_admin())
    WITH CHECK (public.check_is_admin());

-- Policy: "Admins manage ethics whitelist words" ON public.ethics_whitelist_words (latest: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE POLICY "Admins manage ethics whitelist words"
    ON public.ethics_whitelist_words FOR ALL
    TO authenticated
    USING (public.check_is_admin())
    WITH CHECK (public.check_is_admin());

-- Policy: "Users read own friendships" ON public.friendships (latest: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE POLICY "Users read own friendships"
    ON public.friendships FOR SELECT
    TO authenticated
    USING (
        requester_id = (SELECT auth.uid())
        OR addressee_id = (SELECT auth.uid())
        OR public.check_is_admin()
    );

-- Policy: "Participants or owner read private conversations" ON public.private_conversations (latest: 031_fix_chat_realtime_rls_and_replica_identity.sql)
ALTER POLICY "Participants or owner read private conversations"
    ON public.private_conversations
    TO authenticated
    USING (
        user_a_id = (SELECT auth.uid())
        OR user_b_id = (SELECT auth.uid())
        OR (SELECT public._check_is_owner())
    );

-- Policy: "Reporters or owner read private reports" ON public.private_message_reports (latest: 031_fix_chat_realtime_rls_and_replica_identity.sql)
ALTER POLICY "Reporters or owner read private reports"
    ON public.private_message_reports
    TO authenticated
    USING (
        reporter_id = (SELECT auth.uid())
        OR (SELECT public._check_is_owner())
    );

-- Policy: "Participants or owner read active private messages" ON public.private_messages (latest: 031_fix_chat_realtime_rls_and_replica_identity.sql)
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

-- Policy: "Users read own blocks" ON public.user_blocks (latest: 031_fix_chat_realtime_rls_and_replica_identity.sql)
ALTER POLICY "Users read own blocks"
    ON public.user_blocks
    TO authenticated
    USING (
        blocker_id = (SELECT auth.uid())
        OR (SELECT public._check_is_owner())
    );

-- ----------------------------------------------------------------------------
-- 3. ACTIVE INDEXES
-- ----------------------------------------------------------------------------

-- Index: idx_chat_channel_created ON public.chat_messages (origin: 018_diwan_live_chat.sql)
CREATE INDEX IF NOT EXISTS idx_chat_channel_created
    ON public.chat_messages (channel, created_at DESC);

-- Index: idx_chat_messages_reply_to ON public.chat_messages (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_chat_messages_reply_to
    ON public.chat_messages (reply_to_id)
    WHERE reply_to_id IS NOT NULL;

-- Index: idx_chat_user_created ON public.chat_messages (origin: 018_diwan_live_chat.sql)
CREATE INDEX IF NOT EXISTS idx_chat_user_created
    ON public.chat_messages (user_id, created_at DESC);

-- Index: idx_guild_members_guild_id ON public.guild_members (origin: 019_guilds_and_live_arenas.sql)
CREATE INDEX IF NOT EXISTS idx_guild_members_guild_id
    ON public.guild_members (guild_id, weekly_contribution DESC);

-- Index: idx_guilds_weekly_score ON public.guilds (origin: 019_guilds_and_live_arenas.sql)
CREATE INDEX IF NOT EXISTS idx_guilds_weekly_score
    ON public.guilds (weekly_score DESC, total_score DESC);

-- Index: idx_live_participants_score ON public.live_quiz_participants (origin: 019_guilds_and_live_arenas.sql)
CREATE INDEX IF NOT EXISTS idx_live_participants_score
    ON public.live_quiz_participants (session_id, score DESC);

-- Index: idx_live_sessions_pin ON public.live_quiz_sessions (origin: 019_guilds_and_live_arenas.sql)
CREATE INDEX IF NOT EXISTS idx_live_sessions_pin
    ON public.live_quiz_sessions (pin_code);

-- Index: idx_ethics_banned_active_mode ON public.ethics_banned_words (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_ethics_banned_active_mode
    ON public.ethics_banned_words (match_mode, is_active)
    WHERE is_active = TRUE;

-- Index: idx_ethics_banned_created_by ON public.ethics_banned_words (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_ethics_banned_created_by
    ON public.ethics_banned_words (created_by)
    WHERE created_by IS NOT NULL;

-- Index: idx_friendships_addressee_status ON public.friendships (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_friendships_addressee_status
    ON public.friendships (addressee_id, status);

-- Index: idx_friendships_pair_unique ON public.friendships (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE UNIQUE INDEX IF NOT EXISTS idx_friendships_pair_unique
    ON public.friendships (LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id));

-- Index: idx_friendships_requester_status ON public.friendships (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_friendships_requester_status
    ON public.friendships (requester_id, status);

-- Index: idx_priv_conv_audit_sort ON public.private_conversations (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_priv_conv_audit_sort
    ON public.private_conversations (has_active_reports DESC, is_frozen DESC, last_message_at DESC);

-- Index: idx_priv_conv_frozen_by_fk ON public.private_conversations (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_priv_conv_frozen_by_fk
    ON public.private_conversations (frozen_by)
    WHERE frozen_by IS NOT NULL;

-- Index: idx_priv_conv_sender_fk ON public.private_conversations (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_priv_conv_sender_fk
    ON public.private_conversations (last_message_sender_id)
    WHERE last_message_sender_id IS NOT NULL;

-- Index: idx_priv_conv_user_a ON public.private_conversations (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_priv_conv_user_a
    ON public.private_conversations (user_a_id, last_message_at DESC);

-- Index: idx_priv_conv_user_b ON public.private_conversations (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_priv_conv_user_b
    ON public.private_conversations (user_b_id, last_message_at DESC);

-- Index: idx_pm_reports_conv_status ON public.private_message_reports (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_pm_reports_conv_status
    ON public.private_message_reports (conversation_key, status, created_at DESC);

-- Index: idx_pm_reports_reported_user ON public.private_message_reports (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_pm_reports_reported_user
    ON public.private_message_reports (reported_user_id, status);

-- Index: idx_pm_reports_reporter ON public.private_message_reports (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_pm_reports_reporter
    ON public.private_message_reports (reporter_id);

-- Index: idx_pm_conv_created ON public.private_messages (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_pm_conv_created
    ON public.private_messages (conversation_key, created_at DESC);

-- Index: idx_pm_expiry_cleanup ON public.private_messages (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_pm_expiry_cleanup
    ON public.private_messages (expires_at)
    WHERE preserved_until IS NULL;

-- Index: idx_pm_receiver_unread ON public.private_messages (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_pm_receiver_unread
    ON public.private_messages (receiver_id, is_read, created_at DESC)
    WHERE is_read = FALSE AND is_deleted_by_admin = FALSE;

-- Index: idx_pm_sender_created ON public.private_messages (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_pm_sender_created
    ON public.private_messages (sender_id, created_at DESC);

-- Index: idx_user_blocks_blocked ON public.user_blocks (origin: 027a_sovereign_control_and_social_chat_schema.sql)
CREATE INDEX IF NOT EXISTS idx_user_blocks_blocked
    ON public.user_blocks (blocked_id);

-- ----------------------------------------------------------------------------
-- 5. LATEST EFFECTIVE FUNCTIONS & RPCs
-- ----------------------------------------------------------------------------

-- Function: public._conversation_key_for | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: False | search_path: True
CREATE OR REPLACE FUNCTION public._conversation_key_for(p_u1 UUID, p_u2 UUID)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = public, auth
AS $$
    SELECT LEAST(p_u1::text, p_u2::text) || '_' || GREATEST(p_u1::text, p_u2::text);
$$;
-- Effective permission history for public._conversation_key_for:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public._conversation_key_for(UUID, UUID) FROM PUBLIC, anon, authenticated;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public._conversation_key_for(UUID, UUID) TO service_role;

-- Function: public._diwan_contains_profanity | latest: 027a_sovereign_control_and_social_chat_schema.sql | redefinitions: 3 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public._diwan_contains_profanity(p_text TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_res JSONB;
BEGIN
    v_res := public._evaluate_ethics_text(p_text);
    RETURN COALESCE((v_res->>'blocked')::boolean, FALSE);
END;
$$;
-- Effective permission history for public._diwan_contains_profanity:
--   [022_hotfix_diwan_profanity_filter.sql] REVOKE ALL ON FUNCTION public._diwan_contains_profanity(TEXT) FROM PUBLIC, anon, authenticated;
--   [022_hotfix_diwan_profanity_filter.sql] GRANT EXECUTE ON FUNCTION public._diwan_contains_profanity(TEXT) TO service_role;
--   [024a_level_question_management_schema_and_security.sql] REVOKE ALL ON FUNCTION public._diwan_contains_profanity FROM PUBLIC, anon; -- via DO block
--   [027a_sovereign_control_and_social_chat_schema.sql] REVOKE ALL ON FUNCTION public._diwan_contains_profanity(TEXT) FROM PUBLIC, anon, authenticated;
--   [027a_sovereign_control_and_social_chat_schema.sql] GRANT EXECUTE ON FUNCTION public._diwan_contains_profanity(TEXT) TO service_role;

-- Function: public._evaluate_ethics_text | latest: 027a_sovereign_control_and_social_chat_schema.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public._evaluate_ethics_text(p_text TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_raw TEXT := LOWER(BTRIM(COALESCE(p_text, '')));
    v_clean TEXT;
    v_clean_no_wl TEXT;
    v_compact TEXT;
    v_compact_dedup TEXT;
    v_words TEXT[];
    v_tok TEXT;
    v_tok_dedup TEXT;
    v_wl RECORD;
    v_wl_norm TEXT;
    v_rule RECORD;
    v_rule_norm TEXT;
    v_rule_dedup TEXT;
BEGIN
    IF v_raw = '' THEN
        RETURN jsonb_build_object('blocked', FALSE, 'matched_word', NULL, 'match_mode', NULL);
    END IF;

    v_clean := public._normalize_arabic_ethics(v_raw);

    -- 1. Evaluate regex_guard rules on raw & normalized text (safe against malformed admin regex)
    FOR v_rule IN
        SELECT ebw.word, ebw.match_mode
        FROM public.ethics_banned_words ebw
        WHERE ebw.is_active = TRUE
          AND ebw.match_mode = 'regex_guard'
    LOOP
        BEGIN
            IF v_raw ~* v_rule.word OR v_clean ~* v_rule.word THEN
                RETURN jsonb_build_object(
                    'blocked', TRUE,
                    'matched_word', v_rule.word,
                    'match_mode', 'regex_guard'
                );
            END IF;
        EXCEPTION WHEN invalid_regular_expression THEN
            CONTINUE;
        END;
    END LOOP;

    -- 2. Strip whitelisted innocent words before word/substring checks
    v_clean_no_wl := v_clean;
    FOR v_wl IN
        SELECT eww.word
        FROM public.ethics_whitelist_words eww
    LOOP
        v_wl_norm := public._normalize_arabic_ethics(v_wl.word);
        IF v_wl_norm <> '' AND position(v_wl_norm IN v_clean_no_wl) > 0 THEN
            v_clean_no_wl := replace(v_clean_no_wl, v_wl_norm, ' ');
        END IF;
    END LOOP;

    -- 3. Standalone exact_word match (ideal for 2-3 char roots; prevents false positives)
    v_words := regexp_split_to_array(v_clean_no_wl, E'[^a-z0-9\u0621-\u064A]+');
    FOREACH v_tok IN ARRAY v_words LOOP
        IF v_tok IS NULL OR v_tok = '' THEN
            CONTINUE;
        END IF;
        v_tok_dedup := regexp_replace(v_tok, '(.)\1+', '\1', 'g');

        SELECT ebw.word INTO v_rule_norm
        FROM public.ethics_banned_words ebw
        WHERE ebw.is_active = TRUE
          AND ebw.match_mode = 'exact_word'
          AND (
              public._normalize_arabic_ethics(ebw.word) = v_tok
              OR public._normalize_arabic_ethics(ebw.word) = v_tok_dedup
          )
        LIMIT 1;

        IF FOUND THEN
            RETURN jsonb_build_object(
                'blocked', TRUE,
                'matched_word', v_rule_norm,
                'match_mode', 'exact_word'
            );
        END IF;
    END LOOP;

    -- 4. Substring & anti-evasion match for explicit root_substring entries
    v_compact := regexp_replace(v_clean_no_wl, E'[\\s._*|\\-/]+', '', 'g');
    v_compact_dedup := regexp_replace(v_compact, '(.)\1+', '\1', 'g');

    FOR v_rule IN
        SELECT ebw.word
        FROM public.ethics_banned_words ebw
        WHERE ebw.is_active = TRUE
          AND ebw.match_mode = 'root_substring'
    LOOP
        v_rule_norm := public._normalize_arabic_ethics(v_rule.word);
        IF v_rule_norm = '' THEN
            CONTINUE;
        END IF;
        v_rule_dedup := regexp_replace(v_rule_norm, '(.)\1+', '\1', 'g');

        IF position(v_rule_norm IN v_clean_no_wl) > 0
           OR position(v_rule_norm IN v_compact) > 0
           OR position(v_rule_dedup IN v_compact_dedup) > 0 THEN
            RETURN jsonb_build_object(
                'blocked', TRUE,
                'matched_word', v_rule.word,
                'match_mode', 'root_substring'
            );
        END IF;
    END LOOP;

    RETURN jsonb_build_object('blocked', FALSE, 'matched_word', NULL, 'match_mode', NULL);
END;
$$;
-- Effective permission history for public._evaluate_ethics_text:
--   [027a_sovereign_control_and_social_chat_schema.sql] REVOKE ALL ON FUNCTION public._evaluate_ethics_text(TEXT) FROM PUBLIC, anon, authenticated;
--   [027a_sovereign_control_and_social_chat_schema.sql] GRANT EXECUTE ON FUNCTION public._evaluate_ethics_text(TEXT) TO service_role;

-- Function: public._normalize_arabic_ethics | latest: 027a_sovereign_control_and_social_chat_schema.sql | redefinitions: 1 | security_definer: False | search_path: True
CREATE OR REPLACE FUNCTION public._normalize_arabic_ethics(p_text TEXT)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v TEXT := LOWER(BTRIM(COALESCE(p_text, '')));
BEGIN
    IF v = '' THEN
        RETURN '';
    END IF;
    -- Strip tatweel (\u0640), Arabic diacritics (\u064B-\u065F), superscript alef (\u0670)
    v := regexp_replace(v, E'[\u0640\u064B-\u065F\u0670]', '', 'g');
    -- Normalize alef forms, alef maksura, and ta marbuta
    v := translate(v, 'أإآىة', 'ااايه');
    RETURN v;
END;
$$;
-- Effective permission history for public._normalize_arabic_ethics:
--   [027a_sovereign_control_and_social_chat_schema.sql] REVOKE ALL ON FUNCTION public._normalize_arabic_ethics(TEXT) FROM PUBLIC, anon, authenticated;
--   [027a_sovereign_control_and_social_chat_schema.sql] GRANT EXECUTE ON FUNCTION public._normalize_arabic_ethics(TEXT) TO service_role;

-- Function: public._recompute_private_conversation_summary | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public._recompute_private_conversation_summary(p_conversation_key TEXT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_latest RECORD;
    v_cnt INTEGER := 0;
    v_has_open_reports BOOLEAN := FALSE;
BEGIN
    SELECT COUNT(*)::integer
    INTO v_cnt
    FROM public.private_messages pm
    WHERE pm.conversation_key = p_conversation_key
      AND pm.is_deleted_by_admin = FALSE
      AND (pm.expires_at > NOW() OR (pm.preserved_until IS NOT NULL AND pm.preserved_until > NOW()));

    SELECT
        pm.sender_id,
        LEFT(pm.content, 80) AS preview,
        pm.created_at
    INTO v_latest
    FROM public.private_messages pm
    WHERE pm.conversation_key = p_conversation_key
      AND pm.is_deleted_by_admin = FALSE
      AND (pm.expires_at > NOW() OR (pm.preserved_until IS NOT NULL AND pm.preserved_until > NOW()))
    ORDER BY pm.created_at DESC
    LIMIT 1;

    SELECT EXISTS (
        SELECT 1
        FROM public.private_message_reports pmr
        WHERE pmr.conversation_key = p_conversation_key
          AND pmr.status = 'open'
    ) INTO v_has_open_reports;

    UPDATE public.private_conversations pc
    SET message_count = v_cnt,
        last_message_preview = COALESCE(v_latest.preview, ''),
        last_message_sender_id = v_latest.sender_id,
        last_message_at = COALESCE(v_latest.created_at, pc.created_at),
        has_active_reports = v_has_open_reports,
        updated_at = NOW()
    WHERE pc.conversation_key = p_conversation_key;
END;
$$;
-- Effective permission history for public._recompute_private_conversation_summary:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public._recompute_private_conversation_summary(TEXT) FROM PUBLIC, anon, authenticated;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public._recompute_private_conversation_summary(TEXT) TO service_role;

-- Function: public.contribute_guild_score | latest: 019_guilds_and_live_arenas.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.contribute_guild_score(
    p_points INTEGER
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_pts INTEGER := LEAST(GREATEST(COALESCE(p_points, 0), 0), 500);
    v_guild_id UUID;
BEGIN
    IF v_uid IS NULL OR v_pts = 0 THEN
        RETURN jsonb_build_object('ok', TRUE, 'added', 0);
    END IF;

    UPDATE public.guild_members gm
    SET weekly_contribution = gm.weekly_contribution + v_pts
    WHERE gm.user_id = v_uid
    RETURNING gm.guild_id INTO v_guild_id;

    IF v_guild_id IS NOT NULL THEN
        UPDATE public.guilds g
        SET weekly_score = g.weekly_score + v_pts,
            total_score = g.total_score + v_pts
        WHERE g.id = v_guild_id;
    END IF;

    RETURN jsonb_build_object('ok', TRUE, 'guild_id', v_guild_id, 'added', v_pts);
END;
$$;
-- Effective permission history for public.contribute_guild_score:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.contribute_guild_score(INTEGER) FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.contribute_guild_score(INTEGER) TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.contribute_guild_score(integer) FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.contribute_guild_score(integer) TO authenticated, service_role;

-- Function: public.create_guild | latest: 021_admin_moderation_permissions_and_guards.sql | redefinitions: 2 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.create_guild(
    p_name TEXT,
    p_description TEXT DEFAULT '',
    p_banner_icon INTEGER DEFAULT 0,
    p_leader_name TEXT DEFAULT 'قائد الكتيبة',
    p_avatar_index INTEGER DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_name TEXT := BTRIM(COALESCE(p_name, ''));
    v_desc TEXT := LEFT(BTRIM(COALESCE(p_description, '')), 120);
    v_icon INTEGER := LEAST(GREATEST(COALESCE(p_banner_icon, 0), 0), 12);
    v_leader_name TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_leader_name), ''), 'قائد الكتيبة'), 40);
    v_avatar INTEGER := GREATEST(COALESCE(p_avatar_index, 0), 0);
    v_guild public.guilds%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول بحساب Google لتأسيس كتيبة';
    END IF;

    PERFORM public._assert_player_allowed(v_uid, 'guilds');

    IF char_length(v_name) < 3 OR char_length(v_name) > 30 THEN
        RAISE EXCEPTION 'يجب أن يكون اسم الكتيبة بين 3 و 30 حرفاً';
    END IF;

    IF public._diwan_contains_profanity(v_name) OR public._diwan_contains_profanity(v_desc) THEN
        RAISE EXCEPTION 'يرجى اختيار اسم ووصف لائقين للكتيبة';
    END IF;

    IF EXISTS (SELECT 1 FROM public.guild_members gm WHERE gm.user_id = v_uid) THEN
        RAISE EXCEPTION 'أنت منضم بالفعل لكتيبة أخرى؛ غادرها أولاً لتأسيس راية جديدة';
    END IF;

    INSERT INTO public.guilds (name, description, banner_icon, leader_id)
    VALUES (v_name, v_desc, v_icon, v_uid)
    RETURNING * INTO v_guild;

    INSERT INTO public.guild_members (guild_id, user_id, display_name, avatar_index, role)
    VALUES (v_guild.id, v_uid, v_leader_name, v_avatar, 'قائد');

    RETURN to_jsonb(v_guild);
END;
$$;
-- Effective permission history for public.create_guild:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.create_guild(TEXT, TEXT, INTEGER, TEXT, INTEGER) FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.create_guild(TEXT, TEXT, INTEGER, TEXT, INTEGER) TO authenticated, service_role;
--   [021_admin_moderation_permissions_and_guards.sql] REVOKE ALL ON FUNCTION public.create_guild(TEXT, TEXT, INTEGER, TEXT, INTEGER) FROM PUBLIC;
--   [021_admin_moderation_permissions_and_guards.sql] GRANT EXECUTE ON FUNCTION public.create_guild(TEXT, TEXT, INTEGER, TEXT, INTEGER) TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.create_guild(text, text, integer, text, integer) FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.create_guild(text, text, integer, text, integer) TO authenticated, service_role;

-- Function: public.create_live_quiz_session | latest: 021_admin_moderation_permissions_and_guards.sql | redefinitions: 2 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.create_live_quiz_session(
    p_title TEXT,
    p_category_id TEXT DEFAULT 'quran',
    p_question_ids JSONB DEFAULT '[]'::jsonb
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_title TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_title), ''), 'بطولة الفرسان الحية'), 60);
    v_cat TEXT := COALESCE(NULLIF(BTRIM(p_category_id), ''), 'quran');
    v_pin TEXT;
    v_attempts INTEGER := 0;
    v_session public.live_quiz_sessions%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول بحساب Google لإنشاء بطولة حية';
    END IF;

    PERFORM public._assert_player_allowed(v_uid, 'host_live_arena');

    LOOP
        v_attempts := v_attempts + 1;
        v_pin := LPAD((FLOOR(RANDOM() * 90000) + 10000)::integer::text, 5, '0');
        EXIT WHEN NOT EXISTS (
            SELECT 1 FROM public.live_quiz_sessions s WHERE s.pin_code = v_pin
        ) OR v_attempts >= 15;
    END LOOP;

    INSERT INTO public.live_quiz_sessions (
        pin_code, title, category_id, host_id, question_ids, status
    )
    VALUES (
        v_pin,
        v_title,
        v_cat,
        v_uid,
        COALESCE(p_question_ids, '[]'::jsonb),
        'waiting'
    )
    RETURNING * INTO v_session;

    RETURN to_jsonb(v_session);
END;
$$;
-- Effective permission history for public.create_live_quiz_session:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.create_live_quiz_session(TEXT, TEXT, JSONB) FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.create_live_quiz_session(TEXT, TEXT, JSONB) TO authenticated, service_role;
--   [021_admin_moderation_permissions_and_guards.sql] REVOKE ALL ON FUNCTION public.create_live_quiz_session(TEXT, TEXT, JSONB) FROM PUBLIC;
--   [021_admin_moderation_permissions_and_guards.sql] GRANT EXECUTE ON FUNCTION public.create_live_quiz_session(TEXT, TEXT, JSONB) TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.create_live_quiz_session(text, text, jsonb) FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.create_live_quiz_session(text, text, jsonb) TO authenticated, service_role;

-- Function: public.delete_own_social_data | latest: 027c_social_cleanup_and_delete_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.delete_own_social_data()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_affected_convs TEXT[];
    v_k TEXT;
    v_deleted_friends INTEGER := 0;
    v_deleted_msgs INTEGER := 0;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Unauthorized';
    END IF;

    DELETE FROM public.user_blocks ub
    WHERE ub.blocker_id = v_uid OR ub.blocked_id = v_uid;

    DELETE FROM public.friendships f
    WHERE f.requester_id = v_uid OR f.addressee_id = v_uid;
    GET DIAGNOSTICS v_deleted_friends = ROW_COUNT;

    DELETE FROM public.private_message_reports pmr
    WHERE pmr.reporter_id = v_uid;

    WITH del_msgs AS (
        DELETE FROM public.private_messages pm
        WHERE pm.sender_id = v_uid OR pm.receiver_id = v_uid
        RETURNING pm.conversation_key
    )
    SELECT COUNT(*)::integer, ARRAY_AGG(DISTINCT dm.conversation_key)
    INTO v_deleted_msgs, v_affected_convs
    FROM del_msgs dm;

    DELETE FROM public.private_conversations pc
    WHERE pc.user_a_id = v_uid OR pc.user_b_id = v_uid;

    IF v_affected_convs IS NOT NULL THEN
        FOREACH v_k IN ARRAY v_affected_convs LOOP
            PERFORM public._recompute_private_conversation_summary(v_k);
        END LOOP;
    END IF;

    UPDATE public.user_progress up
    SET daily_habit_summary = '{}'::jsonb,
        updated_at = NOW()
    WHERE up.user_id = v_uid;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'deleted_friendships', v_deleted_friends,
        'deleted_private_messages', v_deleted_msgs
    );
END;
$$;
-- Effective permission history for public.delete_own_social_data:
--   [027c_social_cleanup_and_delete_rpcs.sql] REVOKE ALL ON FUNCTION public.delete_own_social_data() FROM PUBLIC, anon;
--   [027c_social_cleanup_and_delete_rpcs.sql] GRANT EXECUTE ON FUNCTION public.delete_own_social_data() TO authenticated, service_role;

-- Function: public.get_diwan_messages | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 2 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.get_diwan_messages(
    p_channel TEXT DEFAULT 'global',
    p_limit INTEGER DEFAULT 40
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_channel TEXT := LOWER(BTRIM(COALESCE(p_channel, 'global')));
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 40), 1), 80);
    v_guild_uuid UUID;
    v_rows JSONB := '[]'::jsonb;
BEGIN
    IF v_channel = '' THEN
        v_channel := 'global';
    END IF;

    -- Enforce strict guild membership (or Owner) for guild_<uuid> channels
    IF v_channel LIKE 'guild_%' THEN
        IF v_uid IS NULL THEN
            RAISE EXCEPTION 'يلزم تسجيل الدخول لدخول ديوان الكتيبة';
        END IF;
        BEGIN
            v_guild_uuid := SUBSTRING(v_channel FROM 7)::uuid;
        EXCEPTION WHEN invalid_text_representation THEN
            RAISE EXCEPTION 'قناة كتيبة غير صالحة';
        END;

        IF NOT public._is_user_owner(v_uid) THEN
            PERFORM public._assert_player_allowed(v_uid, 'guild_chat');
            IF NOT EXISTS (
                SELECT 1
                FROM public.guild_members gm
                WHERE gm.guild_id = v_guild_uuid
                  AND gm.user_id = v_uid
            ) THEN
                RAISE EXCEPTION 'دردشة الكتيبة مخصصة لأعضاء الكتيبة فقط';
            END IF;
        END IF;
    END IF;

    SELECT COALESCE(
        jsonb_agg(to_jsonb(t) ORDER BY t.created_at ASC),
        '[]'::jsonb
    )
    INTO v_rows
    FROM (
        SELECT
            cm.id,
            cm.user_id,
            cm.player_code,
            cm.display_name,
            cm.avatar_index,
            cm.user_rank,
            cm.content,
            cm.channel,
            cm.message_kind,
            cm.invite_room_code,
            cm.reply_to_id,
            cm.reply_preview,
            cm.guild_invite_id,
            cm.expires_at,
            cm.reactions_summary,
            cm.created_at
        FROM public.chat_messages cm
        WHERE cm.channel = v_channel
          AND cm.created_at >= NOW() - INTERVAL '24 hours'
          AND (
              v_uid IS NULL
              OR NOT EXISTS (
                  SELECT 1
                  FROM public.user_blocks ub
                  WHERE ub.blocker_id = v_uid
                    AND ub.blocked_id = cm.user_id
              )
          )
        ORDER BY cm.created_at DESC
        LIMIT v_limit
    ) t;

    RETURN v_rows;
END;
$$;
-- Effective permission history for public.get_diwan_messages:
--   [018_diwan_live_chat.sql] REVOKE ALL ON FUNCTION public.get_diwan_messages(TEXT, INTEGER) FROM PUBLIC;
--   [018_diwan_live_chat.sql] GRANT EXECUTE ON FUNCTION public.get_diwan_messages(TEXT, INTEGER) TO anon, authenticated, service_role;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.get_diwan_messages(TEXT, INTEGER) FROM PUBLIC;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.get_diwan_messages(TEXT, INTEGER) TO anon, authenticated, service_role;

-- Function: public.get_ethics_dictionary_delta | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.get_ethics_dictionary_delta(
    p_client_version BIGINT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_ver BIGINT := 1;
    v_banned JSONB := '[]'::jsonb;
    v_whitelist JSONB := '[]'::jsonb;
BEGIN
    SELECT COALESCE(cfg.ethics_version, 1)
    INTO v_ver
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;

    IF COALESCE(p_client_version, 0) >= v_ver THEN
        RETURN jsonb_build_object('changed', FALSE, 'ethics_version', v_ver);
    END IF;

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'word', ebw.word,
                'match_mode', ebw.match_mode,
                'dialect_tag', ebw.dialect_tag
            )
            ORDER BY ebw.id ASC
        ),
        '[]'::jsonb
    )
    INTO v_banned
    FROM public.ethics_banned_words ebw
    WHERE ebw.is_active = TRUE;

    SELECT COALESCE(jsonb_agg(eww.word ORDER BY eww.id ASC), '[]'::jsonb)
    INTO v_whitelist
    FROM public.ethics_whitelist_words eww;

    RETURN jsonb_build_object(
        'changed', TRUE,
        'ethics_version', v_ver,
        'banned_words', v_banned,
        'whitelist_words', v_whitelist
    );
END;
$$;
-- Effective permission history for public.get_ethics_dictionary_delta:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.get_ethics_dictionary_delta(BIGINT) FROM PUBLIC;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.get_ethics_dictionary_delta(BIGINT) TO anon, authenticated, service_role;

-- Function: public.get_guilds_overview | latest: 019_guilds_and_live_arenas.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.get_guilds_overview(
    p_limit INTEGER DEFAULT 25
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 25), 1), 50);
    v_my_guild_id UUID := NULL;
    v_my_guild JSONB := NULL;
    v_my_members JSONB := '[]'::jsonb;
    v_leaderboard JSONB := '[]'::jsonb;
BEGIN
    IF v_uid IS NOT NULL THEN
        SELECT gm.guild_id INTO v_my_guild_id
        FROM public.guild_members gm
        WHERE gm.user_id = v_uid
        LIMIT 1;
    END IF;

    IF v_my_guild_id IS NOT NULL THEN
        SELECT jsonb_build_object(
            'id', g.id,
            'name', g.name,
            'description', g.description,
            'banner_icon', g.banner_icon,
            'weekly_score', g.weekly_score,
            'total_score', g.total_score,
            'max_members', g.max_members,
            'leader_id', g.leader_id,
            'created_at', g.created_at,
            'members_count', (SELECT COUNT(*) FROM public.guild_members gm2 WHERE gm2.guild_id = g.id)
        )
        INTO v_my_guild
        FROM public.guilds g
        WHERE g.id = v_my_guild_id;

        SELECT COALESCE(
            jsonb_agg(
                jsonb_build_object(
                    'guild_id', gm.guild_id,
                    'user_id', gm.user_id,
                    'display_name', gm.display_name,
                    'avatar_index', gm.avatar_index,
                    'role', gm.role,
                    'weekly_contribution', gm.weekly_contribution,
                    'joined_at', gm.joined_at
                )
                ORDER BY gm.weekly_contribution DESC, gm.joined_at ASC
            ),
            '[]'::jsonb
        )
        INTO v_my_members
        FROM public.guild_members gm
        WHERE gm.guild_id = v_my_guild_id;
    END IF;

    SELECT COALESCE(
        jsonb_agg(to_jsonb(t) ORDER BY t.weekly_score DESC, t.total_score DESC),
        '[]'::jsonb
    )
    INTO v_leaderboard
    FROM (
        SELECT
            g.id,
            g.name,
            g.description,
            g.banner_icon,
            g.weekly_score,
            g.total_score,
            g.max_members,
            g.leader_id,
            g.created_at,
            COUNT(gm.user_id)::integer AS members_count
        FROM public.guilds g
        LEFT JOIN public.guild_members gm ON gm.guild_id = g.id
        GROUP BY g.id
        ORDER BY g.weekly_score DESC, g.total_score DESC
        LIMIT v_limit
    ) t;

    RETURN jsonb_build_object(
        'my_guild', v_my_guild,
        'my_members', v_my_members,
        'leaderboard', v_leaderboard
    );
END;
$$;
-- Effective permission history for public.get_guilds_overview:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.get_guilds_overview(INTEGER) FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.get_guilds_overview(INTEGER) TO anon, authenticated, service_role;

-- Function: public.get_private_conversation_messages | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.get_private_conversation_messages(
    p_other_user_id UUID,
    p_limit INTEGER DEFAULT 40
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 40), 1), 80);
    v_conv_key TEXT;
    v_conv RECORD;
    v_is_friend BOOLEAN := FALSE;
    v_is_blocked BOOLEAN := FALSE;
    v_can_free_text BOOLEAN := TRUE;
    v_msgs JSONB := '[]'::jsonb;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول';
    END IF;
    IF p_other_user_id IS NULL OR p_other_user_id = v_uid THEN
        RAISE EXCEPTION 'معرّف الطرف الآخر غير صالح';
    END IF;

    PERFORM public._assert_player_allowed(v_uid, 'private_chat');
    v_conv_key := public._conversation_key_for(v_uid, p_other_user_id);

    SELECT EXISTS (
        SELECT 1 FROM public.friendships f
        WHERE f.status = 'accepted'
          AND LEAST(f.requester_id, f.addressee_id) = LEAST(v_uid, p_other_user_id)
          AND GREATEST(f.requester_id, f.addressee_id) = GREATEST(v_uid, p_other_user_id)
    ) INTO v_is_friend;

    SELECT EXISTS (
        SELECT 1 FROM public.user_blocks ub
        WHERE (ub.blocker_id = v_uid AND ub.blocked_id = p_other_user_id)
           OR (ub.blocker_id = p_other_user_id AND ub.blocked_id = v_uid)
    ) INTO v_is_blocked;

    v_can_free_text := public._is_feature_effectively_enabled(v_uid, 'private_chat_free_text', TRUE);

    SELECT pc.is_frozen, pc.frozen_reason
    INTO v_conv
    FROM public.private_conversations pc
    WHERE pc.conversation_key = v_conv_key
    LIMIT 1;

    SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at ASC), '[]'::jsonb)
    INTO v_msgs
    FROM (
        SELECT
            pm.id,
            pm.conversation_key,
            pm.sender_id,
            pm.receiver_id,
            pm.message_kind,
            pm.content,
            pm.metadata,
            pm.is_read,
            pm.is_reported,
            pm.expires_at,
            pm.created_at
        FROM public.private_messages pm
        WHERE pm.conversation_key = v_conv_key
          AND pm.is_deleted_by_admin = FALSE
          AND (pm.expires_at > NOW() OR (pm.preserved_until IS NOT NULL AND pm.preserved_until > NOW()))
        ORDER BY pm.created_at DESC
        LIMIT v_limit
    ) m;

    RETURN jsonb_build_object(
        'conversation_key', v_conv_key,
        'is_friend', v_is_friend,
        'is_blocked', v_is_blocked,
        'is_frozen', COALESCE(v_conv.is_frozen, FALSE),
        'frozen_reason', COALESCE(v_conv.frozen_reason, ''),
        'can_send_free_text', v_can_free_text,
        'messages', v_msgs
    );
END;
$$;
-- Effective permission history for public.get_private_conversation_messages:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.get_private_conversation_messages(UUID, INTEGER) FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.get_private_conversation_messages(UUID, INTEGER) TO authenticated, service_role;

-- Function: public.join_guild | latest: 021_admin_moderation_permissions_and_guards.sql | redefinitions: 2 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.join_guild(
    p_guild_id UUID,
    p_display_name TEXT DEFAULT 'فارس',
    p_avatar_index INTEGER DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_name TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_display_name), ''), 'فارس'), 40);
    v_avatar INTEGER := GREATEST(COALESCE(p_avatar_index, 0), 0);
    v_guild public.guilds%ROWTYPE;
    v_count INTEGER := 0;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول بحساب Google للانضمام لكتيبة';
    END IF;

    PERFORM public._assert_player_allowed(v_uid, 'guilds');

    IF EXISTS (SELECT 1 FROM public.guild_members gm WHERE gm.user_id = v_uid) THEN
        RAISE EXCEPTION 'أنت عضو في كتيبة حالياً؛ غادرها أولاً قبل الانضمام لغيرها';
    END IF;

    SELECT * INTO v_guild
    FROM public.guilds g
    WHERE g.id = p_guild_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'الكتيبة غير موجودة';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM public.guild_members gm
    WHERE gm.guild_id = p_guild_id;

    IF v_count >= v_guild.max_members THEN
        RAISE EXCEPTION 'اكتمل عدد أعضاء الكتيبة (% أعضاء)', v_guild.max_members;
    END IF;

    INSERT INTO public.guild_members (guild_id, user_id, display_name, avatar_index, role)
    VALUES (p_guild_id, v_uid, v_name, v_avatar, 'عضو');

    RETURN jsonb_build_object('ok', TRUE, 'guild_id', p_guild_id, 'members_count', v_count + 1);
END;
$$;
-- Effective permission history for public.join_guild:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.join_guild(UUID, TEXT, INTEGER) FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.join_guild(UUID, TEXT, INTEGER) TO authenticated, service_role;
--   [021_admin_moderation_permissions_and_guards.sql] REVOKE ALL ON FUNCTION public.join_guild(UUID, TEXT, INTEGER) FROM PUBLIC;
--   [021_admin_moderation_permissions_and_guards.sql] GRANT EXECUTE ON FUNCTION public.join_guild(UUID, TEXT, INTEGER) TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.join_guild(uuid, text, integer) FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.join_guild(uuid, text, integer) TO authenticated, service_role;

-- Function: public.join_live_quiz_session | latest: 027d_hotfix_private_rooms_and_invite_codes.sql | redefinitions: 3 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.join_live_quiz_session(
    p_pin_code text,
    p_display_name text DEFAULT 'متسابق'::text,
    p_avatar_index integer DEFAULT 0
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_pin TEXT := REGEXP_REPLACE(
        TRANSLATE(
            COALESCE(p_pin_code, ''),
            '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹',
            '01234567890123456789'
        ),
        '[^0-9]',
        '',
        'g'
    );
    v_name TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_display_name), ''), 'متسابق'), 40);
    v_avatar INTEGER := GREATEST(COALESCE(p_avatar_index, 0), 0);
    v_session public.live_quiz_sessions%ROWTYPE;
    v_count INTEGER := 0;
    v_participants JSONB := '[]'::jsonb;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول بحساب Google للمشاركة في البطولة الحية';
    END IF;

    PERFORM public._assert_player_allowed(v_uid, 'live_arena_join');

    IF LENGTH(v_pin) < 5 THEN
        RAISE EXCEPTION 'أدخل رمز البطولة المكون من 5 أرقام';
    END IF;

    SELECT * INTO v_session
    FROM public.live_quiz_sessions s
    WHERE s.pin_code = v_pin
      AND s.status IN ('waiting', 'active')
      AND s.expires_at > NOW()
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'لم يتم العثور على بطولة نشطة بهذا الرمز';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM public.live_quiz_participants p
    WHERE p.session_id = v_session.id;

    IF v_count >= 100 AND NOT EXISTS (
        SELECT 1 FROM public.live_quiz_participants p
        WHERE p.session_id = v_session.id AND p.user_id = v_uid
    ) THEN
        RAISE EXCEPTION 'اكتمل الحد الأقصى للبطولة (100 مشارك)';
    END IF;

    INSERT INTO public.live_quiz_participants (session_id, user_id, display_name, avatar_index)
    VALUES (v_session.id, v_uid, v_name, v_avatar)
    ON CONFLICT (session_id, user_id) DO UPDATE
    SET display_name = EXCLUDED.display_name,
        avatar_index = EXCLUDED.avatar_index;

    SELECT COUNT(*) INTO v_count
    FROM public.live_quiz_participants p
    WHERE p.session_id = v_session.id;

    UPDATE public.live_quiz_sessions s
    SET participants_count = v_count
    WHERE s.id = v_session.id
    RETURNING * INTO v_session;

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'session_id', p.session_id,
                'user_id', p.user_id,
                'display_name', p.display_name,
                'avatar_index', p.avatar_index,
                'score', p.score,
                'correct_count', p.correct_count
            )
            ORDER BY p.score DESC, p.joined_at ASC
        ),
        '[]'::jsonb
    )
    INTO v_participants
    FROM public.live_quiz_participants p
    WHERE p.session_id = v_session.id;

    RETURN jsonb_build_object(
        'session', to_jsonb(v_session),
        'participants', v_participants
    );
END;
$function$;
-- Effective permission history for public.join_live_quiz_session:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.join_live_quiz_session(TEXT, TEXT, INTEGER) FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.join_live_quiz_session(TEXT, TEXT, INTEGER) TO authenticated, service_role;
--   [021_admin_moderation_permissions_and_guards.sql] REVOKE ALL ON FUNCTION public.join_live_quiz_session(TEXT, TEXT, INTEGER) FROM PUBLIC;
--   [021_admin_moderation_permissions_and_guards.sql] GRANT EXECUTE ON FUNCTION public.join_live_quiz_session(TEXT, TEXT, INTEGER) TO authenticated, service_role;
--   [027d_hotfix_private_rooms_and_invite_codes.sql] REVOKE ALL ON FUNCTION public.join_live_quiz_session(text, text, integer) FROM PUBLIC, anon;
--   [027d_hotfix_private_rooms_and_invite_codes.sql] GRANT EXECUTE ON FUNCTION public.join_live_quiz_session(text, text, integer) TO authenticated, service_role;

-- Function: public.leave_guild | latest: 019_guilds_and_live_arenas.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.leave_guild()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_member public.guild_members%ROWTYPE;
    v_next_leader UUID;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول';
    END IF;

    SELECT * INTO v_member
    FROM public.guild_members gm
    WHERE gm.user_id = v_uid
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('ok', TRUE, 'left', FALSE);
    END IF;

    DELETE FROM public.guild_members gm WHERE gm.user_id = v_uid;

    IF v_member.role = 'قائد' THEN
        SELECT gm.user_id INTO v_next_leader
        FROM public.guild_members gm
        WHERE gm.guild_id = v_member.guild_id
        ORDER BY gm.weekly_contribution DESC, gm.joined_at ASC
        LIMIT 1;

        IF v_next_leader IS NOT NULL THEN
            UPDATE public.guild_members gm
            SET role = 'قائد'
            WHERE gm.user_id = v_next_leader;

            UPDATE public.guilds g
            SET leader_id = v_next_leader
            WHERE g.id = v_member.guild_id;
        ELSE
            DELETE FROM public.guilds g WHERE g.id = v_member.guild_id;
        END IF;
    END IF;

    RETURN jsonb_build_object('ok', TRUE, 'left', TRUE, 'guild_id', v_member.guild_id);
END;
$$;
-- Effective permission history for public.leave_guild:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.leave_guild() FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.leave_guild() TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.leave_guild() FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.leave_guild() TO authenticated, service_role;

-- Function: public.list_friends_and_requests | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.list_friends_and_requests()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_friends JSONB := '[]'::jsonb;
    v_incoming JSONB := '[]'::jsonb;
    v_outgoing JSONB := '[]'::jsonb;
    v_blocked JSONB := '[]'::jsonb;
    v_allow_dm BOOLEAN := TRUE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول';
    END IF;

    SELECT COALESCE(pp.allow_private_messages_from_friends, TRUE)
    INTO v_allow_dm
    FROM public.player_permissions pp
    WHERE pp.user_id = v_uid
    LIMIT 1;
    v_allow_dm := COALESCE(v_allow_dm, TRUE);

    -- Accepted mutual friends
    SELECT COALESCE(jsonb_agg(to_jsonb(fr) ORDER BY fr.last_seen_at DESC NULLS LAST), '[]'::jsonb)
    INTO v_friends
    FROM (
        SELECT
            f.id AS friendship_id,
            CASE WHEN f.requester_id = v_uid THEN f.addressee_id ELSE f.requester_id END AS friend_user_id,
            COALESCE(pd.display_name, lb.display_name, 'فارس') AS display_name,
            pd.player_code,
            COALESCE(lb.trophies, pd.trophies, 1000) AS trophies,
            COALESCE(lb.player_level, pd.player_level, 1) AS player_level,
            pd.last_seen_at,
            f.updated_at AS friends_since
        FROM public.friendships f
        LEFT JOIN LATERAL (
            SELECT pd0.display_name, pd0.player_code, pd0.trophies, pd0.player_level, pd0.last_seen_at
            FROM public.player_directory pd0
            WHERE pd0.user_id = (CASE WHEN f.requester_id = v_uid THEN f.addressee_id ELSE f.requester_id END)
            ORDER BY pd0.last_seen_at DESC NULLS LAST
            LIMIT 1
        ) pd ON TRUE
        LEFT JOIN public.leaderboard lb
          ON lb.user_id = (CASE WHEN f.requester_id = v_uid THEN f.addressee_id ELSE f.requester_id END)
        WHERE f.status = 'accepted'
          AND (f.requester_id = v_uid OR f.addressee_id = v_uid)
        LIMIT 200
    ) fr;

    -- Incoming pending requests
    SELECT COALESCE(jsonb_agg(to_jsonb(inc) ORDER BY inc.created_at DESC), '[]'::jsonb)
    INTO v_incoming
    FROM (
        SELECT
            f.id AS friendship_id,
            f.requester_id AS friend_user_id,
            COALESCE(pd.display_name, lb.display_name, 'فارس') AS display_name,
            pd.player_code,
            COALESCE(lb.trophies, pd.trophies, 1000) AS trophies,
            COALESCE(lb.player_level, pd.player_level, 1) AS player_level,
            f.created_at
        FROM public.friendships f
        LEFT JOIN LATERAL (
            SELECT pd0.display_name, pd0.player_code, pd0.trophies, pd0.player_level
            FROM public.player_directory pd0
            WHERE pd0.user_id = f.requester_id
            ORDER BY pd0.last_seen_at DESC NULLS LAST
            LIMIT 1
        ) pd ON TRUE
        LEFT JOIN public.leaderboard lb ON lb.user_id = f.requester_id
        WHERE f.status = 'pending' AND f.addressee_id = v_uid
        LIMIT 50
    ) inc;

    -- Outgoing pending requests
    SELECT COALESCE(jsonb_agg(to_jsonb(outg) ORDER BY outg.created_at DESC), '[]'::jsonb)
    INTO v_outgoing
    FROM (
        SELECT
            f.id AS friendship_id,
            f.addressee_id AS friend_user_id,
            COALESCE(pd.display_name, lb.display_name, 'فارس') AS display_name,
            pd.player_code,
            COALESCE(lb.trophies, pd.trophies, 1000) AS trophies,
            COALESCE(lb.player_level, pd.player_level, 1) AS player_level,
            f.created_at
        FROM public.friendships f
        LEFT JOIN LATERAL (
            SELECT pd0.display_name, pd0.player_code, pd0.trophies, pd0.player_level
            FROM public.player_directory pd0
            WHERE pd0.user_id = f.addressee_id
            ORDER BY pd0.last_seen_at DESC NULLS LAST
            LIMIT 1
        ) pd ON TRUE
        LEFT JOIN public.leaderboard lb ON lb.user_id = f.addressee_id
        WHERE f.status = 'pending' AND f.requester_id = v_uid
        LIMIT 50
    ) outg;

    -- Blocked users
    SELECT COALESCE(jsonb_agg(to_jsonb(bl) ORDER BY bl.created_at DESC), '[]'::jsonb)
    INTO v_blocked
    FROM (
        SELECT
            ub.blocked_id AS user_id,
            COALESCE(pd.display_name, 'لاعب') AS display_name,
            pd.player_code,
            ub.created_at
        FROM public.user_blocks ub
        LEFT JOIN LATERAL (
            SELECT pd0.display_name, pd0.player_code
            FROM public.player_directory pd0
            WHERE pd0.user_id = ub.blocked_id
            ORDER BY pd0.last_seen_at DESC NULLS LAST
            LIMIT 1
        ) pd ON TRUE
        WHERE ub.blocker_id = v_uid
        LIMIT 50
    ) bl;

    RETURN jsonb_build_object(
        'friends', v_friends,
        'incoming_requests', v_incoming,
        'outgoing_requests', v_outgoing,
        'blocked_users', v_blocked,
        'allow_private_messages_from_friends', v_allow_dm
    );
END;
$$;
-- Effective permission history for public.list_friends_and_requests:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.list_friends_and_requests() FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.list_friends_and_requests() TO authenticated, service_role;

-- Function: public.list_my_private_conversations | latest: 027c_social_cleanup_and_delete_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.list_my_private_conversations(
    p_limit INTEGER DEFAULT 30
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 30), 1), 60);
    v_rows JSONB := '[]'::jsonb;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول';
    END IF;

    PERFORM public._assert_player_allowed(v_uid, 'private_chat');
    PERFORM public.cleanup_expired_private_messages(FALSE);

    SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.last_message_at DESC), '[]'::jsonb)
    INTO v_rows
    FROM (
        SELECT
            pc.conversation_key,
            CASE WHEN pc.user_a_id = v_uid THEN pc.user_b_id ELSE pc.user_a_id END AS other_user_id,
            COALESCE(pd.display_name, lb.display_name, 'فارس') AS other_display_name,
            pd.player_code AS other_player_code,
            COALESCE(lb.trophies, pd.trophies, 1000) AS other_trophies,
            COALESCE(lb.player_level, pd.player_level, 1) AS other_level,
            pc.last_message_preview,
            pc.last_message_sender_id,
            pc.last_message_at,
            pc.message_count,
            pc.is_frozen,
            (
                SELECT COUNT(*)::integer
                FROM public.private_messages pm
                WHERE pm.conversation_key = pc.conversation_key
                  AND pm.receiver_id = v_uid
                  AND pm.is_read = FALSE
                  AND pm.is_deleted_by_admin = FALSE
                  AND (pm.expires_at > NOW() OR (pm.preserved_until IS NOT NULL AND pm.preserved_until > NOW()))
            ) AS unread_count
        FROM public.private_conversations pc
        LEFT JOIN LATERAL (
            SELECT pd0.display_name, pd0.player_code, pd0.trophies, pd0.player_level
            FROM public.player_directory pd0
            WHERE pd0.user_id = (CASE WHEN pc.user_a_id = v_uid THEN pc.user_b_id ELSE pc.user_a_id END)
            ORDER BY pd0.last_seen_at DESC NULLS LAST
            LIMIT 1
        ) pd ON TRUE
        LEFT JOIN public.leaderboard lb
          ON lb.user_id = (CASE WHEN pc.user_a_id = v_uid THEN pc.user_b_id ELSE pc.user_a_id END)
        WHERE (pc.user_a_id = v_uid OR pc.user_b_id = v_uid)
          AND NOT EXISTS (
              SELECT 1 FROM public.user_blocks ub
              WHERE ub.blocker_id = v_uid
                AND ub.blocked_id = (CASE WHEN pc.user_a_id = v_uid THEN pc.user_b_id ELSE pc.user_a_id END)
          )
        ORDER BY pc.last_message_at DESC
        LIMIT v_limit
    ) t;

    RETURN v_rows;
END;
$$;
-- Effective permission history for public.list_my_private_conversations:
--   [027c_social_cleanup_and_delete_rpcs.sql] REVOKE ALL ON FUNCTION public.list_my_private_conversations(INTEGER) FROM PUBLIC, anon;
--   [027c_social_cleanup_and_delete_rpcs.sql] GRANT EXECUTE ON FUNCTION public.list_my_private_conversations(INTEGER) TO authenticated, service_role;

-- Function: public.mark_private_conversation_read | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.mark_private_conversation_read(p_other_user_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_conv_key TEXT;
    v_updated INTEGER := 0;
BEGIN
    IF v_uid IS NULL OR p_other_user_id IS NULL THEN
        RETURN jsonb_build_object('ok', TRUE, 'marked', 0);
    END IF;

    v_conv_key := public._conversation_key_for(v_uid, p_other_user_id);

    UPDATE public.private_messages pm
    SET is_read = TRUE
    WHERE pm.conversation_key = v_conv_key
      AND pm.receiver_id = v_uid
      AND pm.is_read = FALSE;
    GET DIAGNOSTICS v_updated = ROW_COUNT;

    RETURN jsonb_build_object('ok', TRUE, 'marked', v_updated);
END;
$$;
-- Effective permission history for public.mark_private_conversation_read:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.mark_private_conversation_read(UUID) FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.mark_private_conversation_read(UUID) TO authenticated, service_role;

-- Function: public.report_diwan_message | latest: 018_diwan_live_chat.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.report_diwan_message(
    p_message_id UUID,
    p_reason TEXT DEFAULT 'مخالفة آداب الديوان'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_reason TEXT := COALESCE(NULLIF(BTRIM(p_reason), ''), 'مخالفة آداب الديوان');
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول للإبلاغ';
    END IF;

    INSERT INTO public.diwan_reports (message_id, reporter_id, reason)
    VALUES (p_message_id, v_uid, LEFT(v_reason, 120))
    ON CONFLICT (message_id, reporter_id) DO NOTHING;

    RETURN jsonb_build_object('ok', TRUE, 'message_id', p_message_id);
END;
$$;
-- Effective permission history for public.report_diwan_message:
--   [018_diwan_live_chat.sql] REVOKE ALL ON FUNCTION public.report_diwan_message(UUID, TEXT) FROM PUBLIC;
--   [018_diwan_live_chat.sql] GRANT EXECUTE ON FUNCTION public.report_diwan_message(UUID, TEXT) TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.report_diwan_message(uuid, text) FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.report_diwan_message(uuid, text) TO authenticated, service_role;

-- Function: public.report_private_message | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.report_private_message(
    p_message_id UUID,
    p_reason TEXT DEFAULT 'مخالفة آداب المحادثة الخاصة'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_reason TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_reason), ''), 'مخالفة آداب المحادثة الخاصة'), 160);
    v_msg RECORD;
    v_freeze_days INTEGER := 30;
    v_until TIMESTAMPTZ;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول للإبلاغ';
    END IF;

    SELECT pm.id, pm.conversation_key, pm.sender_id, pm.receiver_id, pm.created_at
    INTO v_msg
    FROM public.private_messages pm
    WHERE pm.id = p_message_id
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'الرسالة غير موجودة';
    END IF;

    IF v_msg.sender_id <> v_uid AND v_msg.receiver_id <> v_uid THEN
        RAISE EXCEPTION 'غير مصرح بالإبلاغ عن هذه الرسالة';
    END IF;

    SELECT LEAST(GREATEST(COALESCE((cfg.dynamic_settings->>'dm_report_freeze_days')::integer, 30), 7), 180)
    INTO v_freeze_days
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;

    v_until := NOW() + make_interval(days => v_freeze_days);

    INSERT INTO public.private_message_reports (
        message_id, conversation_key, reporter_id, reported_user_id, reason, status
    )
    VALUES (
        v_msg.id,
        v_msg.conversation_key,
        v_uid,
        CASE WHEN v_msg.sender_id = v_uid THEN v_msg.receiver_id ELSE v_msg.sender_id END,
        v_reason,
        'open'
    )
    ON CONFLICT (message_id, reporter_id) DO NOTHING;

    -- Preserve reported message + immediate 10-message surrounding context for 30 days
    UPDATE public.private_messages pm
    SET is_reported = (pm.id = v_msg.id OR pm.is_reported),
        preserved_until = GREATEST(COALESCE(pm.preserved_until, v_until), v_until)
    WHERE pm.id IN (
        SELECT ctx.id
        FROM public.private_messages ctx
        WHERE ctx.conversation_key = v_msg.conversation_key
          AND ctx.created_at BETWEEN v_msg.created_at - INTERVAL '1 hour' AND v_msg.created_at + INTERVAL '1 hour'
        ORDER BY ctx.created_at DESC
        LIMIT 20
    );

    UPDATE public.private_conversations pc
    SET has_active_reports = TRUE,
        updated_at = NOW()
    WHERE pc.conversation_key = v_msg.conversation_key;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'message_id', v_msg.id,
        'preserved_until', v_until
    );
END;
$$;
-- Effective permission history for public.report_private_message:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.report_private_message(UUID, TEXT) FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.report_private_message(UUID, TEXT) TO authenticated, service_role;

-- Function: public.respond_friend_request | latest: 027c_social_cleanup_and_delete_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.respond_friend_request(
    p_friendship_id UUID,
    p_action TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_act TEXT := LOWER(BTRIM(COALESCE(p_action, '')));
    v_row public.friendships%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول';
    END IF;

    SELECT * INTO v_row
    FROM public.friendships f
    WHERE f.id = p_friendship_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'الطلب غير موجود';
    END IF;

    IF v_act = 'accept' THEN
        IF v_row.addressee_id <> v_uid OR v_row.status <> 'pending' THEN
            RAISE EXCEPTION 'غير مصرح بقبول هذا الطلب';
        END IF;
        UPDATE public.friendships f
        SET status = 'accepted', updated_at = NOW()
        WHERE f.id = p_friendship_id;
        RETURN jsonb_build_object('ok', TRUE, 'status', 'accepted');

    ELSIF v_act IN ('decline', 'cancel', 'remove') THEN
        IF v_row.requester_id <> v_uid AND v_row.addressee_id <> v_uid THEN
            RAISE EXCEPTION 'غير مصرح بهذا الإجراء';
        END IF;
        DELETE FROM public.friendships f WHERE f.id = p_friendship_id;
        RETURN jsonb_build_object('ok', TRUE, 'status', 'removed');
    ELSE
        RAISE EXCEPTION 'إجراء غير مدعوم: %', v_act;
    END IF;
END;
$$;
-- Effective permission history for public.respond_friend_request:
--   [027c_social_cleanup_and_delete_rpcs.sql] REVOKE ALL ON FUNCTION public.respond_friend_request(UUID, TEXT) FROM PUBLIC, anon;
--   [027c_social_cleanup_and_delete_rpcs.sql] GRANT EXECUTE ON FUNCTION public.respond_friend_request(UUID, TEXT) TO authenticated, service_role;

-- Function: public.send_diwan_message | latest: 027c_social_cleanup_and_delete_rpcs.sql | redefinitions: 3 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.send_diwan_message(
    p_content TEXT,
    p_channel TEXT DEFAULT 'global',
    p_display_name TEXT DEFAULT 'فارس',
    p_avatar_index INTEGER DEFAULT 0,
    p_user_rank TEXT DEFAULT 'فارس',
    p_player_code TEXT DEFAULT NULL,
    p_message_kind TEXT DEFAULT 'text',
    p_invite_room_code TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
BEGIN
    RETURN public.send_diwan_message_v2(
        p_content => p_content,
        p_channel => 'global',
        p_display_name => p_display_name,
        p_avatar_index => p_avatar_index,
        p_user_rank => p_user_rank,
        p_player_code => p_player_code,
        p_message_kind => CASE WHEN p_message_kind = 'challenge_invite' THEN 'challenge_invite' ELSE 'text' END,
        p_invite_room_code => p_invite_room_code,
        p_reply_to_id => NULL,
        p_guild_invite_id => NULL
    );
END;
$$;
-- Effective permission history for public.send_diwan_message:
--   [018_diwan_live_chat.sql] REVOKE ALL ON FUNCTION public.send_diwan_message(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC;
--   [018_diwan_live_chat.sql] GRANT EXECUTE ON FUNCTION public.send_diwan_message(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) TO authenticated, service_role;
--   [021_admin_moderation_permissions_and_guards.sql] REVOKE ALL ON FUNCTION public.send_diwan_message(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC;
--   [021_admin_moderation_permissions_and_guards.sql] GRANT EXECUTE ON FUNCTION public.send_diwan_message(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) TO authenticated, service_role;
--   [027c_social_cleanup_and_delete_rpcs.sql] REVOKE ALL ON FUNCTION public.send_diwan_message(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
--   [027c_social_cleanup_and_delete_rpcs.sql] GRANT EXECUTE ON FUNCTION public.send_diwan_message(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) TO authenticated, service_role;

-- Function: public.send_diwan_message_v2 | latest: 027c_social_cleanup_and_delete_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.send_diwan_message_v2(
    p_content TEXT,
    p_channel TEXT DEFAULT 'global',
    p_display_name TEXT DEFAULT 'فارس',
    p_avatar_index INTEGER DEFAULT 0,
    p_user_rank TEXT DEFAULT 'فارس',
    p_player_code TEXT DEFAULT NULL,
    p_message_kind TEXT DEFAULT 'text',
    p_invite_room_code TEXT DEFAULT NULL,
    p_reply_to_id UUID DEFAULT NULL,
    p_guild_invite_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_channel TEXT := LOWER(BTRIM(COALESCE(p_channel, 'global')));
    v_content TEXT := BTRIM(COALESCE(p_content, ''));
    v_display_name TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_display_name), ''), 'فارس'), 50);
    v_avatar INTEGER := GREATEST(COALESCE(p_avatar_index, 0), 0);
    v_rank TEXT := COALESCE(NULLIF(BTRIM(p_user_rank), ''), 'فارس');
    v_code TEXT := NULLIF(UPPER(BTRIM(COALESCE(p_player_code, ''))), '');
    v_kind TEXT := LOWER(BTRIM(COALESCE(p_message_kind, 'text')));
    v_room_code TEXT := NULLIF(BTRIM(COALESCE(p_invite_room_code, '')), '');
    v_guild_uuid UUID := NULL;
    v_reply_preview TEXT := NULL;
    v_expires TIMESTAMPTZ := NULL;
    v_last_sent TIMESTAMPTZ;
    v_inserted public.chat_messages%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول بحساب Google للمشاركة في الدردشة';
    END IF;

    IF v_channel = '' THEN
        v_channel := 'global';
    END IF;

    IF v_channel LIKE 'guild_%' THEN
        PERFORM public._assert_player_allowed(v_uid, 'guild_chat');
        BEGIN
            v_guild_uuid := SUBSTRING(v_channel FROM 7)::uuid;
        EXCEPTION WHEN invalid_text_representation THEN
            RAISE EXCEPTION 'قناة كتيبة غير صالحة';
        END;
        IF NOT EXISTS (
            SELECT 1 FROM public.guild_members gm
            WHERE gm.guild_id = v_guild_uuid AND gm.user_id = v_uid
        ) THEN
            RAISE EXCEPTION 'لا يمكنك الكتابة إلا في ديوان كتيبتك الحالية';
        END IF;
    ELSE
        v_channel := 'global';
        PERFORM public._assert_player_allowed(v_uid, 'diwan');
    END IF;

    IF v_kind NOT IN ('text', 'challenge_invite', 'guild_recruit', 'victory_share') THEN
        v_kind := 'text';
    END IF;

    IF char_length(v_content) < 1 OR char_length(v_content) > 250 THEN
        RAISE EXCEPTION 'يجب أن يكون نص الرسالة بين 1 و 250 حرفاً';
    END IF;

    IF public._diwan_contains_profanity(v_content) OR public._diwan_contains_profanity(v_display_name) THEN
        RAISE EXCEPTION 'يرجى الالتزام بالآداب الإسلامية والابتعاد عن الألفاظ أو الروابط المخالفة';
    END IF;

    IF v_kind = 'challenge_invite' THEN
        IF v_room_code IS NULL OR v_room_code !~ '^[0-9]{6}$' THEN
            RAISE EXCEPTION 'رمز غرفة التحدي غير صالح';
        END IF;
        v_expires := NOW() + INTERVAL '3 minutes';
    ELSIF v_kind = 'guild_recruit' THEN
        IF p_guild_invite_id IS NULL OR NOT EXISTS (
            SELECT 1 FROM public.guild_members gm
            WHERE gm.guild_id = p_guild_invite_id AND gm.user_id = v_uid
        ) THEN
            RAISE EXCEPTION 'بطاقة التجنيد متاحة لأعضاء الكتيبة فقط';
        END IF;
    END IF;

    IF v_code IS NOT NULL AND v_code !~ '^SAH-[A-Z0-9]{4,8}$' THEN
        v_code := NULL;
    END IF;

    IF p_reply_to_id IS NOT NULL THEN
        SELECT LEFT(cm.display_name || ': ' || cm.content, 80)
        INTO v_reply_preview
        FROM public.chat_messages cm
        WHERE cm.id = p_reply_to_id
          AND cm.channel = v_channel
        LIMIT 1;
    END IF;

    SELECT MAX(cm.created_at)
    INTO v_last_sent
    FROM public.chat_messages cm
    WHERE cm.user_id = v_uid
      AND cm.created_at > NOW() - INTERVAL '3 seconds';

    IF v_last_sent IS NOT NULL THEN
        RAISE EXCEPTION 'انتظر 3 ثوانٍ قبل إرسال رسالة جديدة';
    END IF;

    DELETE FROM public.chat_messages cm
    WHERE cm.id IN (
        SELECT old_cm.id
        FROM public.chat_messages old_cm
        WHERE old_cm.created_at < NOW() - INTERVAL '24 hours'
        LIMIT 25
    );

    INSERT INTO public.chat_messages (
        user_id, player_code, display_name, avatar_index,
        user_rank, content, channel, message_kind, invite_room_code,
        reply_to_id, reply_preview, guild_invite_id, expires_at
    )
    VALUES (
        v_uid, v_code, v_display_name, v_avatar,
        v_rank, v_content, v_channel, v_kind, v_room_code,
        p_reply_to_id, v_reply_preview, p_guild_invite_id, v_expires
    )
    RETURNING * INTO v_inserted;

    RETURN to_jsonb(v_inserted);
END;
$$;
-- Effective permission history for public.send_diwan_message_v2:
--   [027c_social_cleanup_and_delete_rpcs.sql] REVOKE ALL ON FUNCTION public.send_diwan_message_v2(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, UUID, UUID) FROM PUBLIC, anon;
--   [027c_social_cleanup_and_delete_rpcs.sql] GRANT EXECUTE ON FUNCTION public.send_diwan_message_v2(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, UUID, UUID) TO authenticated, service_role;

-- Function: public.send_friend_request | latest: 027d_hotfix_private_rooms_and_invite_codes.sql | redefinitions: 2 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.send_friend_request(
    p_target_code text DEFAULT NULL::text,
    p_target_user_id uuid DEFAULT NULL::uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_code TEXT := UPPER(
        REGEXP_REPLACE(
            TRANSLATE(
                COALESCE(p_target_code, ''),
                '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹',
                '01234567890123456789'
            ),
            '\s+',
            '',
            'g'
        )
    );
    v_target UUID := p_target_user_id;
    v_max_friends INTEGER := 50;
    v_my_count INTEGER := 0;
    v_existing public.friendships%ROWTYPE;
    v_inserted public.friendships%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول بحساب Google لإرسال طلب صداقة';
    END IF;

    PERFORM public._assert_player_allowed(v_uid, 'friendships');

    IF v_target IS NULL AND v_code <> '' THEN
        SELECT pd.user_id INTO v_target
        FROM public.player_directory pd
        WHERE UPPER(pd.player_code) = v_code
          AND pd.user_id IS NOT NULL
        ORDER BY pd.last_seen_at DESC NULLS LAST
        LIMIT 1;
    END IF;

    IF v_target IS NULL THEN
        RAISE EXCEPTION 'لم يتم العثور على لاعب مسجّل بهذا الكود';
    END IF;

    IF v_target = v_uid THEN
        RAISE EXCEPTION 'لا يمكنك إضافة نفسك كصديق';
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.user_blocks ub
        WHERE (ub.blocker_id = v_uid AND ub.blocked_id = v_target)
           OR (ub.blocker_id = v_target AND ub.blocked_id = v_uid)
    ) THEN
        RAISE EXCEPTION 'تعذر إرسال طلب الصداقة لهذا الحساب';
    END IF;

    SELECT LEAST(GREATEST(COALESCE((cfg.dynamic_settings->>'max_friends_limit')::integer, 50), 5), 200)
    INTO v_max_friends
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;

    SELECT COUNT(*)::integer INTO v_my_count
    FROM public.friendships f
    WHERE f.status = 'accepted'
      AND (f.requester_id = v_uid OR f.addressee_id = v_uid);

    IF v_my_count >= v_max_friends THEN
        RAISE EXCEPTION 'وصلت إلى الحد الأقصى لقائمة الأصدقاء (%)', v_max_friends;
    END IF;

    SELECT * INTO v_existing
    FROM public.friendships f
    WHERE LEAST(f.requester_id, f.addressee_id) = LEAST(v_uid, v_target)
      AND GREATEST(f.requester_id, f.addressee_id) = GREATEST(v_uid, v_target)
    LIMIT 1;

    IF FOUND THEN
        IF v_existing.status = 'accepted' THEN
            RETURN jsonb_build_object('ok', TRUE, 'status', 'accepted', 'friendship_id', v_existing.id, 'already_friends', TRUE);
        ELSIF v_existing.status = 'pending' AND v_existing.addressee_id = v_uid THEN
            UPDATE public.friendships f
            SET status = 'accepted', updated_at = NOW()
            WHERE f.id = v_existing.id;
            RETURN jsonb_build_object('ok', TRUE, 'status', 'accepted', 'friendship_id', v_existing.id, 'auto_accepted', TRUE);
        ELSIF v_existing.status = 'pending' THEN
            RETURN jsonb_build_object('ok', TRUE, 'status', 'pending', 'friendship_id', v_existing.id, 'already_pending', TRUE);
        ELSE
            RAISE EXCEPTION 'تعذر إرسال طلب الصداقة لهذا الحساب';
        END IF;
    END IF;

    INSERT INTO public.friendships (requester_id, addressee_id, status)
    VALUES (v_uid, v_target, 'pending')
    RETURNING * INTO v_inserted;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'status', v_inserted.status,
        'friendship_id', v_inserted.id,
        'target_user_id', v_target
    );
END;
$function$;
-- Effective permission history for public.send_friend_request:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.send_friend_request(TEXT, UUID) FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.send_friend_request(TEXT, UUID) TO authenticated, service_role;
--   [027d_hotfix_private_rooms_and_invite_codes.sql] REVOKE ALL ON FUNCTION public.send_friend_request(text, uuid) FROM PUBLIC, anon;
--   [027d_hotfix_private_rooms_and_invite_codes.sql] GRANT EXECUTE ON FUNCTION public.send_friend_request(text, uuid) TO authenticated, service_role;

-- Function: public.send_private_message | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.send_private_message(
    p_receiver_id UUID,
    p_content TEXT,
    p_message_kind TEXT DEFAULT 'text',
    p_metadata JSONB DEFAULT '{}'::jsonb
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_content TEXT := BTRIM(COALESCE(p_content, ''));
    v_kind TEXT := LOWER(BTRIM(COALESCE(p_message_kind, 'text')));
    v_meta JSONB := COALESCE(p_metadata, '{}'::jsonb);
    v_conv_key TEXT;
    v_u_a UUID;
    v_u_b UUID;
    v_dyn JSONB := '{}'::jsonb;
    v_ttl_days INTEGER := 14;
    v_rate_secs INTEGER := 2;
    v_max_chars INTEGER := 300;
    v_my_allow_dm BOOLEAN := TRUE;
    v_other_allow_dm BOOLEAN := TRUE;
    v_is_frozen BOOLEAN := FALSE;
    v_last_sent TIMESTAMPTZ;
    v_guild_id UUID;
    v_ethics JSONB;
    v_inserted public.private_messages%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول بحساب Google لإرسال رسالة خاصة';
    END IF;
    IF p_receiver_id IS NULL OR p_receiver_id = v_uid THEN
        RAISE EXCEPTION 'معرّف المستلم غير صالح';
    END IF;

    PERFORM public._assert_player_allowed(v_uid, 'private_chat');

    IF v_kind NOT IN ('text', 'quick_phrase', 'challenge_invite', 'guild_invite') THEN
        v_kind := 'text';
    END IF;

    IF v_kind = 'text' THEN
        PERFORM public._assert_player_allowed(v_uid, 'private_chat_free_text');
    END IF;

    -- Must be mutual accepted friends
    IF NOT EXISTS (
        SELECT 1 FROM public.friendships f
        WHERE f.status = 'accepted'
          AND LEAST(f.requester_id, f.addressee_id) = LEAST(v_uid, p_receiver_id)
          AND GREATEST(f.requester_id, f.addressee_id) = GREATEST(v_uid, p_receiver_id)
    ) THEN
        RAISE EXCEPTION 'المحادثات الخاصة متاحة بين الأصدقاء المتبادلين فقط';
    END IF;

    -- Respect mutual user blocks
    IF EXISTS (
        SELECT 1 FROM public.user_blocks ub
        WHERE (ub.blocker_id = v_uid AND ub.blocked_id = p_receiver_id)
           OR (ub.blocker_id = p_receiver_id AND ub.blocked_id = v_uid)
    ) THEN
        RAISE EXCEPTION 'تعذر إرسال الرسالة بسبب الحظر';
    END IF;

    -- Respect both users' DM opt-out setting
    SELECT COALESCE(pp.allow_private_messages_from_friends, TRUE) INTO v_my_allow_dm
    FROM public.player_permissions pp WHERE pp.user_id = v_uid LIMIT 1;
    IF NOT COALESCE(v_my_allow_dm, TRUE) THEN
        RAISE EXCEPTION 'الرسائل الخاصة مغلقة في إعداداتك؛ فعّلها أولاً للمراسلة';
    END IF;

    SELECT COALESCE(pp.allow_private_messages_from_friends, TRUE) INTO v_other_allow_dm
    FROM public.player_permissions pp WHERE pp.user_id = p_receiver_id LIMIT 1;
    IF NOT COALESCE(v_other_allow_dm, TRUE) THEN
        RAISE EXCEPTION 'أغلق هذا الصديق استقبال الرسائل الخاصة في إعداداته';
    END IF;

    -- Load dynamic operational settings
    SELECT COALESCE(cfg.dynamic_settings, '{}'::jsonb)
    INTO v_dyn
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;

    v_ttl_days := LEAST(GREATEST(COALESCE((v_dyn->>'dm_ttl_days')::integer, 14), 3), 90);
    v_rate_secs := LEAST(GREATEST(COALESCE((v_dyn->>'dm_rate_limit_seconds')::integer, 2), 1), 30);
    v_max_chars := LEAST(GREATEST(COALESCE((v_dyn->>'dm_max_chars')::integer, 300), 50), 500);

    IF char_length(v_content) < 1 OR char_length(v_content) > v_max_chars THEN
        RAISE EXCEPTION 'يجب أن يكون نص الرسالة بين 1 و % حرفاً', v_max_chars;
    END IF;

    -- Validate structured invite metadata
    IF v_kind = 'challenge_invite' THEN
        IF COALESCE(v_meta->>'room_code', '') !~ '^[0-9]{6}$' THEN
            RAISE EXCEPTION 'رمز غرفة التحدي الخاص غير صالح';
        END IF;
        v_meta := jsonb_build_object('room_code', v_meta->>'room_code');
    ELSIF v_kind = 'guild_invite' THEN
        BEGIN
            v_guild_id := (v_meta->>'guild_id')::uuid;
        EXCEPTION WHEN OTHERS THEN
            RAISE EXCEPTION 'معرّف الكتيبة غير صالح';
        END;
        IF NOT EXISTS (
            SELECT 1 FROM public.guild_members gm
            WHERE gm.guild_id = v_guild_id AND gm.user_id = v_uid
        ) THEN
            RAISE EXCEPTION 'لا يمكنك إرسال دعوة إلا لكتيبتك الحالية';
        END IF;
        v_meta := jsonb_build_object(
            'guild_id', v_guild_id::text,
            'guild_name', LEFT(COALESCE(v_meta->>'guild_name', 'كتيبة'), 40)
        );
    ELSE
        v_meta := '{}'::jsonb;
    END IF;

    v_conv_key := public._conversation_key_for(v_uid, p_receiver_id);
    v_u_a := LEAST(v_uid, p_receiver_id);
    v_u_b := GREATEST(v_uid, p_receiver_id);

    SELECT pc.is_frozen INTO v_is_frozen
    FROM public.private_conversations pc
    WHERE pc.conversation_key = v_conv_key
    LIMIT 1;

    IF COALESCE(v_is_frozen, FALSE) THEN
        RAISE EXCEPTION 'تم تجميد هذه المحادثة من الإدارة';
    END IF;

    -- Dynamic anti-spam rate limit
    SELECT MAX(pm.created_at)
    INTO v_last_sent
    FROM public.private_messages pm
    WHERE pm.sender_id = v_uid
      AND pm.created_at > NOW() - make_interval(secs => v_rate_secs);

    IF v_last_sent IS NOT NULL THEN
        RAISE EXCEPTION 'انتظر % ثوانٍ قبل إرسال رسالة جديدة', v_rate_secs;
    END IF;

    -- Mandatory dynamic ethics check
    v_ethics := public._evaluate_ethics_text(v_content);
    IF COALESCE((v_ethics->>'blocked')::boolean, FALSE) THEN
        UPDATE public.private_conversations pc
        SET ethics_flag_count = pc.ethics_flag_count + 1,
            updated_at = NOW()
        WHERE pc.conversation_key = v_conv_key;
        RAISE EXCEPTION 'يرجى الالتزام بالآداب الإسلامية والابتعاد عن الألفاظ أو الروابط المخالفة';
    END IF;

    -- Upsert O(1) conversation directory row
    INSERT INTO public.private_conversations (
        conversation_key, user_a_id, user_b_id,
        last_message_preview, last_message_sender_id, last_message_at, message_count, updated_at
    )
    VALUES (
        v_conv_key, v_u_a, v_u_b,
        LEFT(v_content, 80), v_uid, NOW(), 1, NOW()
    )
    ON CONFLICT (conversation_key) DO UPDATE
    SET last_message_preview = EXCLUDED.last_message_preview,
        last_message_sender_id = EXCLUDED.last_message_sender_id,
        last_message_at = EXCLUDED.last_message_at,
        message_count = public.private_conversations.message_count + 1,
        updated_at = NOW();

    INSERT INTO public.private_messages (
        conversation_key, sender_id, receiver_id, message_kind,
        content, metadata, expires_at
    )
    VALUES (
        v_conv_key, v_uid, p_receiver_id, v_kind,
        v_content, v_meta, NOW() + make_interval(days => v_ttl_days)
    )
    RETURNING * INTO v_inserted;

    RETURN to_jsonb(v_inserted);
END;
$$;
-- Effective permission history for public.send_private_message:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.send_private_message(UUID, TEXT, TEXT, JSONB) FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.send_private_message(UUID, TEXT, TEXT, JSONB) TO authenticated, service_role;

-- Function: public.set_private_messages_preference | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.set_private_messages_preference(p_allow BOOLEAN)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_allow BOOLEAN := COALESCE(p_allow, TRUE);
    v_code TEXT := NULL;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول';
    END IF;

    SELECT pd.player_code INTO v_code
    FROM public.player_directory pd
    WHERE pd.user_id = v_uid
    ORDER BY pd.last_seen_at DESC NULLS LAST
    LIMIT 1;

    INSERT INTO public.player_permissions (user_id, player_code, allow_private_messages_from_friends, updated_at)
    VALUES (v_uid, v_code, v_allow, NOW())
    ON CONFLICT (user_id) DO UPDATE
    SET allow_private_messages_from_friends = EXCLUDED.allow_private_messages_from_friends,
        updated_at = NOW();

    RETURN jsonb_build_object('ok', TRUE, 'allow_private_messages_from_friends', v_allow);
END;
$$;
-- Effective permission history for public.set_private_messages_preference:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.set_private_messages_preference(BOOLEAN) FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.set_private_messages_preference(BOOLEAN) TO authenticated, service_role;

-- Function: public.submit_live_quiz_answer | latest: 019_guilds_and_live_arenas.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.submit_live_quiz_answer(
    p_session_id UUID,
    p_points_delta INTEGER,
    p_is_correct BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_pts INTEGER := LEAST(GREATEST(COALESCE(p_points_delta, 0), 0), 150);
    v_correct_inc INTEGER := CASE WHEN COALESCE(p_is_correct, FALSE) THEN 1 ELSE 0 END;
    v_row public.live_quiz_participants%ROWTYPE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Unauthorized';
    END IF;

    UPDATE public.live_quiz_participants p
    SET score = p.score + v_pts,
        correct_count = p.correct_count + v_correct_inc
    WHERE p.session_id = p_session_id
      AND p.user_id = v_uid
    RETURNING * INTO v_row;

    RETURN to_jsonb(v_row);
END;
$$;
-- Effective permission history for public.submit_live_quiz_answer:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.submit_live_quiz_answer(UUID, INTEGER, BOOLEAN) FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.submit_live_quiz_answer(UUID, INTEGER, BOOLEAN) TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.submit_live_quiz_answer(uuid, integer, boolean) FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.submit_live_quiz_answer(uuid, integer, boolean) TO authenticated, service_role;

-- Function: public.toggle_diwan_reaction | latest: 027b_sovereign_control_and_social_chat_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.toggle_diwan_reaction(
    p_message_id UUID,
    p_emoji TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_emoji TEXT := BTRIM(COALESCE(p_emoji, ''));
    v_uid_text TEXT;
    v_msg RECORD;
    v_summary JSONB;
    v_list JSONB;
    v_new_list JSONB;
    v_exists BOOLEAN := FALSE;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول للتفاعل';
    END IF;
    IF v_emoji NOT IN ('👍', '⚔️', '🤲', '🌟') THEN
        RAISE EXCEPTION 'تفاعل غير مدعوم';
    END IF;

    SELECT cm.id, cm.channel, COALESCE(cm.reactions_summary, '{}'::jsonb) AS reactions_summary
    INTO v_msg
    FROM public.chat_messages cm
    WHERE cm.id = p_message_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'الرسالة غير موجودة';
    END IF;

    IF v_msg.channel LIKE 'guild_%' THEN
        PERFORM public._assert_player_allowed(v_uid, 'guild_chat');
    ELSE
        PERFORM public._assert_player_allowed(v_uid, 'diwan');
    END IF;

    v_uid_text := v_uid::text;
    v_summary := v_msg.reactions_summary;
    v_list := COALESCE(v_summary->v_emoji, '[]'::jsonb);

    SELECT EXISTS (
        SELECT 1 FROM jsonb_array_elements_text(v_list) elem WHERE elem = v_uid_text
    ) INTO v_exists;

    IF v_exists THEN
        SELECT COALESCE(jsonb_agg(elem), '[]'::jsonb)
        INTO v_new_list
        FROM jsonb_array_elements_text(v_list) elem
        WHERE elem <> v_uid_text;
    ELSE
        IF jsonb_array_length(v_list) >= 50 THEN
            v_new_list := v_list;
        ELSE
            v_new_list := v_list || to_jsonb(v_uid_text);
        END IF;
    END IF;

    IF jsonb_array_length(v_new_list) = 0 THEN
        v_summary := v_summary - v_emoji;
    ELSE
        v_summary := jsonb_set(v_summary, ARRAY[v_emoji], v_new_list, TRUE);
    END IF;

    UPDATE public.chat_messages cm
    SET reactions_summary = v_summary
    WHERE cm.id = p_message_id;

    RETURN jsonb_build_object('ok', TRUE, 'message_id', p_message_id, 'reactions_summary', v_summary);
END;
$$;
-- Effective permission history for public.toggle_diwan_reaction:
--   [027b_sovereign_control_and_social_chat_rpcs.sql] REVOKE ALL ON FUNCTION public.toggle_diwan_reaction(UUID, TEXT) FROM PUBLIC, anon;
--   [027b_sovereign_control_and_social_chat_rpcs.sql] GRANT EXECUTE ON FUNCTION public.toggle_diwan_reaction(UUID, TEXT) TO authenticated, service_role;

-- Function: public.toggle_user_block | latest: 027c_social_cleanup_and_delete_rpcs.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.toggle_user_block(
    p_target_user_id UUID,
    p_block BOOLEAN DEFAULT TRUE,
    p_reason TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_block BOOLEAN := COALESCE(p_block, TRUE);
    v_reason TEXT := LEFT(BTRIM(COALESCE(p_reason, '')), 120);
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'يلزم تسجيل الدخول';
    END IF;
    IF p_target_user_id IS NULL OR p_target_user_id = v_uid THEN
        RAISE EXCEPTION 'معرّف المستخدم غير صالح';
    END IF;

    IF v_block THEN
        INSERT INTO public.user_blocks (blocker_id, blocked_id, reason)
        VALUES (v_uid, p_target_user_id, v_reason)
        ON CONFLICT (blocker_id, blocked_id) DO UPDATE
        SET reason = EXCLUDED.reason, created_at = NOW();

        DELETE FROM public.friendships f
        WHERE LEAST(f.requester_id, f.addressee_id) = LEAST(v_uid, p_target_user_id)
          AND GREATEST(f.requester_id, f.addressee_id) = GREATEST(v_uid, p_target_user_id);
    ELSE
        DELETE FROM public.user_blocks ub
        WHERE ub.blocker_id = v_uid
          AND ub.blocked_id = p_target_user_id;
    END IF;

    RETURN jsonb_build_object('ok', TRUE, 'blocked', v_block, 'target_user_id', p_target_user_id);
END;
$$;
-- Effective permission history for public.toggle_user_block:
--   [027c_social_cleanup_and_delete_rpcs.sql] REVOKE ALL ON FUNCTION public.toggle_user_block(UUID, BOOLEAN, TEXT) FROM PUBLIC, anon;
--   [027c_social_cleanup_and_delete_rpcs.sql] GRANT EXECUTE ON FUNCTION public.toggle_user_block(UUID, BOOLEAN, TEXT) TO authenticated, service_role;

-- Function: public.update_live_quiz_session_state | latest: 019_guilds_and_live_arenas.sql | redefinitions: 1 | security_definer: True | search_path: True
CREATE OR REPLACE FUNCTION public.update_live_quiz_session_state(
    p_session_id UUID,
    p_status TEXT,
    p_question_index INTEGER DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_status TEXT := CASE WHEN p_status IN ('waiting', 'active', 'finished') THEN p_status ELSE 'active' END;
    v_session public.live_quiz_sessions%ROWTYPE;
BEGIN
    UPDATE public.live_quiz_sessions s
    SET status = v_status,
        current_question_index = GREATEST(COALESCE(p_question_index, 0), 0)
    WHERE s.id = p_session_id
      AND s.host_id = v_uid
    RETURNING * INTO v_session;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'غير مصرح أو الجلسة غير موجودة';
    END IF;

    RETURN to_jsonb(v_session);
END;
$$;
-- Effective permission history for public.update_live_quiz_session_state:
--   [019_guilds_and_live_arenas.sql] REVOKE ALL ON FUNCTION public.update_live_quiz_session_state(UUID, TEXT, INTEGER) FROM PUBLIC;
--   [019_guilds_and_live_arenas.sql] GRANT EXECUTE ON FUNCTION public.update_live_quiz_session_state(UUID, TEXT, INTEGER) TO authenticated, service_role;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] REVOKE ALL ON FUNCTION public.update_live_quiz_session_state(uuid, text, integer) FROM PUBLIC, anon;
--   [027f_security_hardening_anon_and_ghost_cleanup.sql] GRANT EXECUTE ON FUNCTION public.update_live_quiz_session_state(uuid, text, integer) TO authenticated, service_role;

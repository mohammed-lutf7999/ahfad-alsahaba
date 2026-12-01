-- ============================================================================
-- Migration 027a: Sovereign Granular Control Matrix + Dynamic Ethics Filter
--                 + Diwan v2 + Guild Chat + Friendships + Private Messages
-- 100% Additive-Only & Backward-Compatible with v1.3.0+24 & v1.3.1+25 clients.
-- Zero Overloads | Strict RLS InitPlan (SELECT auth.uid()) | Zero anon leaks
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. OWNER HELPER (Strict role = 'owner' check in public.app_admins)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._is_user_owner(p_uid UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
BEGIN
    IF p_uid IS NULL THEN
        RETURN FALSE;
    END IF;

    RETURN EXISTS (
        SELECT 1
        FROM auth.users au
        JOIN public.app_admins aa
          ON LOWER(aa.email) = LOWER(BTRIM(au.email))
        WHERE au.id = p_uid
          AND LOWER(aa.role) = 'owner'
    );
END;
$$;

REVOKE ALL ON FUNCTION public._is_user_owner(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._is_user_owner(UUID) TO service_role;

-- ----------------------------------------------------------------------------
-- 2. ADDITIVE COLUMNS ON EXISTING TABLES
-- ----------------------------------------------------------------------------

-- 2a. app_release_config: ethics_version, dynamic_settings, pinned_diwan_notice, cleanup throttle
ALTER TABLE public.app_release_config
    ADD COLUMN IF NOT EXISTS ethics_version BIGINT NOT NULL DEFAULT 1
        CHECK (ethics_version >= 1);

ALTER TABLE public.app_release_config
    ADD COLUMN IF NOT EXISTS dynamic_settings JSONB NOT NULL DEFAULT '{
        "dm_ttl_days": 14,
        "dm_report_freeze_days": 30,
        "dm_rate_limit_seconds": 2,
        "dm_max_chars": 300,
        "max_friends_limit": 50
    }'::jsonb;

ALTER TABLE public.app_release_config
    ADD COLUMN IF NOT EXISTS pinned_diwan_notice TEXT NOT NULL DEFAULT '';

ALTER TABLE public.app_release_config
    ADD COLUMN IF NOT EXISTS last_private_cleanup_at TIMESTAMPTZ;

-- Non-destructively fill any newly introduced feature flag defaults on existing rows
-- (`defaults || existing` guarantees existing admin toggles are NEVER overwritten!)
UPDATE public.app_release_config cfg
SET feature_flags = (
    '{
        "online_multiplayer": true,
        "ghost_matches": true,
        "private_rooms": true,
        "knights_store": true,
        "show_event_banner": true,
        "daily_challenges": true,
        "royal_inbox": true,
        "live_announcement_ping": true,
        "wise_teacher_mode": true,
        "diwan_chat": true,
        "guilds_arenas": true,
        "quick_phrases": true,
        "live_arena_host_restricted": true,
        "conquest_map": true,
        "islamic_library": true,
        "viral_share_cards": true,
        "floating_zikr_capsule": true,
        "home_widget": true,
        "local_multiplayer": true,
        "global_leaderboard": true,
        "friendships": true,
        "guild_chat": true,
        "private_chat": true,
        "private_chat_free_text": true
    }'::jsonb || COALESCE(cfg.feature_flags, '{}'::jsonb)
),
dynamic_settings = (
    '{
        "dm_ttl_days": 14,
        "dm_report_freeze_days": 30,
        "dm_rate_limit_seconds": 2,
        "dm_max_chars": 300,
        "max_friends_limit": 50
    }'::jsonb || COALESCE(cfg.dynamic_settings, '{}'::jsonb)
)
WHERE cfg.platform IN ('android', 'ios', 'web', 'all');

-- 2b. player_permissions: tri-state per-player feature_overrides + player DM opt-out
ALTER TABLE public.player_permissions
    ADD COLUMN IF NOT EXISTS feature_overrides JSONB NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE public.player_permissions
    ADD COLUMN IF NOT EXISTS allow_private_messages_from_friends BOOLEAN NOT NULL DEFAULT TRUE;

-- 2c. user_progress: lightweight ~120B cloud backup + dossier summary for Daily Challenge & Weekly Quests
ALTER TABLE public.user_progress
    ADD COLUMN IF NOT EXISTS daily_habit_summary JSONB NOT NULL DEFAULT '{}'::jsonb;

-- 2d. chat_messages: Diwan v2 columns (reply, guild invite, expires_at, reactions) + widened kind check
ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS reply_to_id UUID REFERENCES public.chat_messages(id) ON DELETE SET NULL;

ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS reply_preview TEXT;

ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS guild_invite_id UUID;

ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;

ALTER TABLE public.chat_messages
    ADD COLUMN IF NOT EXISTS reactions_summary JSONB NOT NULL DEFAULT '{}'::jsonb;

DO $$
DECLARE
    v_con_name TEXT;
BEGIN
    SELECT c.conname INTO v_con_name
    FROM pg_constraint c
    WHERE c.conrelid = 'public.chat_messages'::regclass
      AND c.contype = 'c'
      AND pg_get_constraintdef(c.oid) ILIKE '%message_kind%';

    IF v_con_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.chat_messages DROP CONSTRAINT %I', v_con_name);
    END IF;
END $$;

ALTER TABLE public.chat_messages
    ADD CONSTRAINT chat_messages_message_kind_check
    CHECK (message_kind IN ('text', 'challenge_invite', 'guild_recruit', 'victory_share'));

CREATE INDEX IF NOT EXISTS idx_chat_messages_reply_to
    ON public.chat_messages (reply_to_id)
    WHERE reply_to_id IS NOT NULL;

-- Tighten RLS on chat_messages so `guild_<id>` channels are ONLY readable by members of that guild or Owner!
DROP POLICY IF EXISTS "Read diwan messages last 24h" ON public.chat_messages;
CREATE POLICY "Read diwan messages last 24h"
    ON public.chat_messages FOR SELECT
    TO anon, authenticated
    USING (
        created_at >= NOW() - INTERVAL '24 hours'
        AND (
            channel NOT LIKE 'guild_%'
            OR (
                (SELECT auth.uid()) IS NOT NULL
                AND (
                    EXISTS (
                        SELECT 1
                        FROM public.guild_members gm
                        WHERE gm.user_id = (SELECT auth.uid())
                          AND ('guild_' || gm.guild_id::text) = channel
                    )
                    OR public._is_user_owner((SELECT auth.uid()))
                )
            )
        )
    );

-- ----------------------------------------------------------------------------
-- 3. DYNAMIC ETHICS ENCYCLOPEDIA TABLES
-- ----------------------------------------------------------------------------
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

ALTER TABLE public.ethics_banned_words ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins manage ethics banned words" ON public.ethics_banned_words;
CREATE POLICY "Admins manage ethics banned words"
    ON public.ethics_banned_words FOR ALL
    TO authenticated
    USING (public.check_is_admin())
    WITH CHECK (public.check_is_admin());

CREATE INDEX IF NOT EXISTS idx_ethics_banned_active_mode
    ON public.ethics_banned_words (match_mode, is_active)
    WHERE is_active = TRUE;

CREATE INDEX IF NOT EXISTS idx_ethics_banned_created_by
    ON public.ethics_banned_words (created_by)
    WHERE created_by IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.ethics_whitelist_words (
    id BIGSERIAL PRIMARY KEY,
    word TEXT UNIQUE NOT NULL CHECK (char_length(BTRIM(word)) BETWEEN 2 AND 80),
    note TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.ethics_whitelist_words ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins manage ethics whitelist words" ON public.ethics_whitelist_words;
CREATE POLICY "Admins manage ethics whitelist words"
    ON public.ethics_whitelist_words FOR ALL
    TO authenticated
    USING (public.check_is_admin())
    WITH CHECK (public.check_is_admin());

-- Seed baseline banned words from 022_hotfix_diwan_profanity_filter.sql + safe links guard
INSERT INTO public.ethics_banned_words (word, match_mode, dialect_tag)
VALUES
    -- Short standalone words (never match as substrings inside innocent words)
    ('كس', 'exact_word', 'general'),
    ('طيز', 'exact_word', 'general'),
    ('زبي', 'exact_word', 'general'),
    ('كلب', 'exact_word', 'general'),
    ('الكلب', 'exact_word', 'general'),
    ('غبي', 'exact_word', 'general'),
    -- Long explicit roots (>= 4 chars, normalized)
    ('حمار', 'root_substring', 'general'),
    ('تافه', 'root_substring', 'general'),
    ('حقير', 'root_substring', 'general'),
    ('لعنه', 'root_substring', 'general'),
    ('يلعن', 'root_substring', 'general'),
    ('شرموط', 'root_substring', 'general'),
    ('قحبه', 'root_substring', 'general'),
    ('ابنالكلب', 'root_substring', 'general'),
    ('منيك', 'root_substring', 'general'),
    ('خنزير', 'root_substring', 'general'),
    ('سافل', 'root_substring', 'general'),
    ('منحط', 'root_substring', 'general'),
    ('fuck', 'root_substring', 'english'),
    ('shit', 'root_substring', 'english'),
    ('bitch', 'root_substring', 'english'),
    ('asshole', 'root_substring', 'english'),
    ('bastard', 'root_substring', 'english'),
    ('slut', 'root_substring', 'english'),
    ('whore', 'root_substring', 'english'),
    ('dick', 'root_substring', 'english'),
    ('pussy', 'root_substring', 'english'),
    -- Safe regex guards for external links / spam
    ('(https?://|www\.|t\.me/|wa\.me/|discord\.gg)', 'regex_guard', 'links')
ON CONFLICT (word) DO NOTHING;

-- Seed innocent whitelist terms to prevent false positives
INSERT INTO public.ethics_whitelist_words (word, note)
VALUES
    ('اكسب', 'كلمة شائعة بريئة تحتوي حروفاً قصيرة'),
    ('مكسرات', 'كلمة بريئة'),
    ('تكسير', 'كلمة بريئة'),
    ('مكتبة', 'كلمة بريئة'),
    ('تكسب', 'كلمة بريئة'),
    ('يكسب', 'كلمة بريئة'),
    ('مكسب', 'كلمة بريئة'),
    ('انكسر', 'كلمة بريئة')
ON CONFLICT (word) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 4. USER BLOCKS, FRIENDSHIPS & PRIVATE CONVERSATIONS / MESSAGES / REPORTS
-- ----------------------------------------------------------------------------

-- 4a. Personal mute/block (Google Play UGC Compliance)
CREATE TABLE IF NOT EXISTS public.user_blocks (
    blocker_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    blocked_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    reason TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (blocker_id, blocked_id),
    CHECK (blocker_id <> blocked_id)
);

ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users read own blocks" ON public.user_blocks;
CREATE POLICY "Users read own blocks"
    ON public.user_blocks FOR SELECT
    TO authenticated
    USING (blocker_id = (SELECT auth.uid()) OR public._is_user_owner((SELECT auth.uid())));

CREATE INDEX IF NOT EXISTS idx_user_blocks_blocked
    ON public.user_blocks (blocked_id);

-- 4b. Mutual friendships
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

ALTER TABLE public.friendships ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users read own friendships" ON public.friendships;
CREATE POLICY "Users read own friendships"
    ON public.friendships FOR SELECT
    TO authenticated
    USING (
        requester_id = (SELECT auth.uid())
        OR addressee_id = (SELECT auth.uid())
        OR public.check_is_admin()
    );

CREATE UNIQUE INDEX IF NOT EXISTS idx_friendships_pair_unique
    ON public.friendships (LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id));

CREATE INDEX IF NOT EXISTS idx_friendships_addressee_status
    ON public.friendships (addressee_id, status);

CREATE INDEX IF NOT EXISTS idx_friendships_requester_status
    ON public.friendships (requester_id, status);

-- 4c. Private conversations O(1) directory table (powers fast player list & Owner Audit Console)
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

ALTER TABLE public.private_conversations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Participants or owner read private conversations" ON public.private_conversations;
CREATE POLICY "Participants or owner read private conversations"
    ON public.private_conversations FOR SELECT
    TO authenticated
    USING (
        user_a_id = (SELECT auth.uid())
        OR user_b_id = (SELECT auth.uid())
        OR public._is_user_owner((SELECT auth.uid()))
    );

CREATE INDEX IF NOT EXISTS idx_priv_conv_user_a
    ON public.private_conversations (user_a_id, last_message_at DESC);

CREATE INDEX IF NOT EXISTS idx_priv_conv_user_b
    ON public.private_conversations (user_b_id, last_message_at DESC);

CREATE INDEX IF NOT EXISTS idx_priv_conv_audit_sort
    ON public.private_conversations (has_active_reports DESC, is_frozen DESC, last_message_at DESC);

CREATE INDEX IF NOT EXISTS idx_priv_conv_sender_fk
    ON public.private_conversations (last_message_sender_id)
    WHERE last_message_sender_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_priv_conv_frozen_by_fk
    ON public.private_conversations (frozen_by)
    WHERE frozen_by IS NOT NULL;

-- 4d. Private messages (14-day TTL default; 30-day preserved_until when reported)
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

ALTER TABLE public.private_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Participants or owner read active private messages" ON public.private_messages;
CREATE POLICY "Participants or owner read active private messages"
    ON public.private_messages FOR SELECT
    TO authenticated
    USING (
        (expires_at > NOW() OR (preserved_until IS NOT NULL AND preserved_until > NOW()))
        AND (
            public._is_user_owner((SELECT auth.uid()))
            OR (
                is_deleted_by_admin = FALSE
                AND (sender_id = (SELECT auth.uid()) OR receiver_id = (SELECT auth.uid()))
            )
        )
    );

CREATE INDEX IF NOT EXISTS idx_pm_conv_created
    ON public.private_messages (conversation_key, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_pm_receiver_unread
    ON public.private_messages (receiver_id, is_read, created_at DESC)
    WHERE is_read = FALSE AND is_deleted_by_admin = FALSE;

CREATE INDEX IF NOT EXISTS idx_pm_sender_created
    ON public.private_messages (sender_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_pm_expiry_cleanup
    ON public.private_messages (expires_at)
    WHERE preserved_until IS NULL;

-- Expose private_messages to Realtime ONLY for active screen subscriptions (closed on dispose)
DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.private_messages;
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

-- 4e. Private message reports (freezes evidence for 30 days for Owner review)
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

ALTER TABLE public.private_message_reports ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Reporters or owner read private reports" ON public.private_message_reports;
CREATE POLICY "Reporters or owner read private reports"
    ON public.private_message_reports FOR SELECT
    TO authenticated
    USING (
        reporter_id = (SELECT auth.uid())
        OR public._is_user_owner((SELECT auth.uid()))
    );

CREATE INDEX IF NOT EXISTS idx_pm_reports_conv_status
    ON public.private_message_reports (conversation_key, status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_pm_reports_reported_user
    ON public.private_message_reports (reported_user_id, status);

CREATE INDEX IF NOT EXISTS idx_pm_reports_reporter
    ON public.private_message_reports (reporter_id);

-- ----------------------------------------------------------------------------
-- 5. UNIFIED ARABIC NORMALIZER & DYNAMIC ETHICS EVALUATOR
-- ----------------------------------------------------------------------------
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

REVOKE ALL ON FUNCTION public._normalize_arabic_ethics(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._normalize_arabic_ethics(TEXT) TO service_role;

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

REVOKE ALL ON FUNCTION public._evaluate_ethics_text(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._evaluate_ethics_text(TEXT) TO service_role;

-- Upgrade existing `_diwan_contains_profanity` in-place (same signature, 0 overloads!)
-- so all existing RPCs (`create_guild`, `send_diwan_message`, etc.) automatically use the dynamic DB!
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

REVOKE ALL ON FUNCTION public._diwan_contains_profanity(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._diwan_contains_profanity(TEXT) TO service_role;

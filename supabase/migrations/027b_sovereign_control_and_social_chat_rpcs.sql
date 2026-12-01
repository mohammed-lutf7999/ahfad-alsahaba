-- ============================================================================
-- Migration 027b: Sovereign Control Matrix RPCs, Dynamic Ethics Engine RPCs,
--                 Diwan v2 + Guild Chat, Friendships + Mutual Private Chats,
--                 Frugal TTL Cleanup, Account Deletion & Owner Audit Console
-- Strict Rules: Zero Overloads | #variable_conflict use_column | search_path
--               _is_user_owner(auth.uid()) on all owner_* | Zero anon leaks
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. SOVEREIGN GRANULAR CONTROL MATRIX (24 Features + bypass_maintenance)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public._is_feature_effectively_enabled(
    p_uid UUID,
    p_feature_key TEXT,
    p_default BOOLEAN DEFAULT TRUE
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_key TEXT := LOWER(BTRIM(COALESCE(p_feature_key, '')));
    v_is_admin BOOLEAN := FALSE;
    v_flags JSONB := '{}'::jsonb;
    v_pp RECORD;
    v_has_pp BOOLEAN := FALSE;
    v_overrides JSONB := '{}'::jsonb;
BEGIN
    IF v_key = '' THEN
        RETURN COALESCE(p_default, TRUE);
    END IF;

    IF p_uid IS NOT NULL THEN
        v_is_admin := public._is_user_admin(p_uid);
        IF v_is_admin THEN
            RETURN TRUE;
        END IF;

        SELECT
            pp.is_banned,
            pp.banned_until,
            pp.can_use_online,
            pp.can_use_diwan,
            pp.can_use_guilds,
            COALESCE(pp.feature_overrides, '{}'::jsonb) AS feature_overrides
        INTO v_pp
        FROM public.player_permissions pp
        WHERE pp.user_id = p_uid
        LIMIT 1;
        v_has_pp := FOUND;

        IF v_has_pp THEN
            IF COALESCE(v_pp.is_banned, FALSE)
               AND (v_pp.banned_until IS NULL OR v_pp.banned_until > NOW()) THEN
                RETURN FALSE;
            END IF;

            v_overrides := v_pp.feature_overrides;
            -- Tri-state explicit per-player override takes precedence:
            -- true = Force-Allow (overrides global OFF); false = Force-Deny (overrides global ON)
            IF v_overrides ? v_key AND jsonb_typeof(v_overrides->v_key) = 'boolean' THEN
                RETURN (v_overrides->>v_key)::boolean;
            END IF;

            -- Respect legacy boolean columns when explicit override is not present
            IF v_key IN ('online_multiplayer', 'ghost_matches', 'private_rooms')
               AND NOT COALESCE(v_pp.can_use_online, TRUE) THEN
                RETURN FALSE;
            ELSIF v_key = 'diwan_chat'
               AND NOT COALESCE(v_pp.can_use_diwan, TRUE) THEN
                RETURN FALSE;
            ELSIF v_key IN ('guilds_arenas', 'guild_chat')
               AND NOT COALESCE(v_pp.can_use_guilds, TRUE) THEN
                RETURN FALSE;
            END IF;
        END IF;
    END IF;

    IF v_key = 'bypass_maintenance' THEN
        RETURN FALSE;
    END IF;

    SELECT COALESCE(cfg.feature_flags, '{}'::jsonb)
    INTO v_flags
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;

    RETURN COALESCE((v_flags->>v_key)::boolean, COALESCE(p_default, TRUE));
END;
$$;

REVOKE ALL ON FUNCTION public._is_feature_effectively_enabled(UUID, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._is_feature_effectively_enabled(UUID, TEXT, BOOLEAN) TO service_role;

-- Upgrade _get_effective_player_permissions (same signature -> 0 overloads)
CREATE OR REPLACE FUNCTION public._get_effective_player_permissions(p_uid UUID)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_is_admin BOOLEAN := FALSE;
    v_is_owner BOOLEAN := FALSE;
    v_flags JSONB := '{}'::jsonb;
    v_guilds_arenas_flag BOOLEAN := TRUE;
    v_host_restricted_flag BOOLEAN := TRUE;
    v_pp RECORD;
    v_has_pp BOOLEAN := FALSE;
    v_dm RECORD;
    v_has_dm BOOLEAN := FALSE;
    v_is_banned BOOLEAN := FALSE;
    v_is_diwan_muted BOOLEAN := FALSE;
    v_can_use_online BOOLEAN := TRUE;
    v_can_use_diwan BOOLEAN := TRUE;
    v_can_use_guilds BOOLEAN := TRUE;
    v_raw_host_override BOOLEAN := NULL;
    v_effective_host BOOLEAN := FALSE;
    v_overrides JSONB := '{}'::jsonb;
    v_allow_dm BOOLEAN := TRUE;
    v_bypass_maint BOOLEAN := FALSE;
BEGIN
    IF p_uid IS NULL THEN
        RETURN jsonb_build_object(
            'is_banned', FALSE,
            'banned_until', NULL,
            'ban_reason', '',
            'is_diwan_muted', FALSE,
            'diwan_muted_until', NULL,
            'diwan_mute_reason', '',
            'can_use_online', TRUE,
            'can_use_diwan', FALSE,
            'can_use_guilds', FALSE,
            'can_host_live_arenas', NULL,
            'effective_can_host_live_arenas', FALSE,
            'feature_overrides', '{}'::jsonb,
            'allow_private_messages_from_friends', TRUE,
            'bypass_maintenance', FALSE,
            'is_owner', FALSE,
            'notes', ''
        );
    END IF;

    SELECT COALESCE(cfg.feature_flags, '{}'::jsonb)
    INTO v_flags
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;

    v_guilds_arenas_flag := COALESCE((v_flags->>'guilds_arenas')::boolean, TRUE);
    v_host_restricted_flag := COALESCE((v_flags->>'live_arena_host_restricted')::boolean, TRUE);
    v_is_admin := public._is_user_admin(p_uid);
    v_is_owner := public._is_user_owner(p_uid);

    SELECT
        pp.is_banned,
        pp.banned_until,
        pp.ban_reason,
        pp.can_use_online,
        pp.can_use_diwan,
        pp.can_use_guilds,
        pp.can_host_live_arenas,
        COALESCE(pp.feature_overrides, '{}'::jsonb) AS feature_overrides,
        COALESCE(pp.allow_private_messages_from_friends, TRUE) AS allow_private_messages_from_friends,
        pp.notes
    INTO v_pp
    FROM public.player_permissions pp
    WHERE pp.user_id = p_uid
    LIMIT 1;
    v_has_pp := FOUND;

    SELECT dm.muted_until, dm.reason
    INTO v_dm
    FROM public.diwan_moderation dm
    WHERE dm.user_id = p_uid
    LIMIT 1;
    v_has_dm := FOUND;

    IF v_has_pp THEN
        v_is_banned := (NOT v_is_admin)
            AND COALESCE(v_pp.is_banned, FALSE)
            AND (v_pp.banned_until IS NULL OR v_pp.banned_until > NOW());
        v_overrides := v_pp.feature_overrides;
        v_allow_dm := v_pp.allow_private_messages_from_friends;
        v_can_use_online := v_is_admin OR (
            COALESCE(v_pp.can_use_online, TRUE)
            AND COALESCE((v_overrides->>'online_multiplayer')::boolean, TRUE)
        );
        v_can_use_diwan := v_is_admin OR (
            COALESCE(v_pp.can_use_diwan, TRUE)
            AND COALESCE((v_overrides->>'diwan_chat')::boolean, TRUE)
        );
        v_can_use_guilds := v_is_admin OR (
            COALESCE(v_pp.can_use_guilds, TRUE)
            AND COALESCE((v_overrides->>'guilds_arenas')::boolean, TRUE)
        );
        v_raw_host_override := v_pp.can_host_live_arenas;
        v_bypass_maint := v_is_admin OR COALESCE((v_overrides->>'bypass_maintenance')::boolean, FALSE);
    ELSE
        v_bypass_maint := v_is_admin;
    END IF;

    IF v_has_dm THEN
        v_is_diwan_muted := (NOT v_is_admin)
            AND (v_dm.muted_until IS NOT NULL AND v_dm.muted_until > NOW());
    END IF;

    -- Host Live Arena truth table (supports per-player force-allow on guilds_arenas too)
    IF v_is_banned THEN
        v_effective_host := FALSE;
    ELSIF v_is_admin THEN
        v_effective_host := TRUE;
    ELSIF NOT public._is_feature_effectively_enabled(p_uid, 'guilds_arenas', v_guilds_arenas_flag) THEN
        v_effective_host := FALSE;
    ELSE
        v_effective_host := COALESCE(v_raw_host_override, NOT v_host_restricted_flag);
    END IF;

    RETURN jsonb_build_object(
        'is_banned', v_is_banned,
        'banned_until', CASE WHEN v_is_banned THEN v_pp.banned_until ELSE NULL END,
        'ban_reason', CASE WHEN v_is_banned THEN COALESCE(v_pp.ban_reason, '') ELSE '' END,
        'is_diwan_muted', v_is_diwan_muted,
        'diwan_muted_until', CASE WHEN v_is_diwan_muted THEN v_dm.muted_until ELSE NULL END,
        'diwan_mute_reason', CASE WHEN v_is_diwan_muted THEN COALESCE(v_dm.reason, '') ELSE '' END,
        'can_use_online', v_can_use_online,
        'can_use_diwan', v_can_use_diwan,
        'can_use_guilds', v_can_use_guilds,
        'can_host_live_arenas', v_raw_host_override,
        'effective_can_host_live_arenas', v_effective_host,
        'feature_overrides', v_overrides,
        'allow_private_messages_from_friends', v_allow_dm,
        'bypass_maintenance', v_bypass_maint,
        'is_owner', v_is_owner,
        'notes', CASE WHEN v_has_pp THEN COALESCE(v_pp.notes, '') ELSE '' END
    );
END;
$$;

REVOKE ALL ON FUNCTION public._get_effective_player_permissions(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._get_effective_player_permissions(UUID) TO service_role;

-- Upgrade _assert_player_allowed (same signature -> 0 overloads)
CREATE OR REPLACE FUNCTION public._assert_player_allowed(
    p_uid UUID,
    p_scope TEXT
)
RETURNS VOID
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_scope TEXT := LOWER(BTRIM(COALESCE(p_scope, '')));
    v_perms JSONB := public._get_effective_player_permissions(p_uid);
    v_ban_reason TEXT := BTRIM(COALESCE(v_perms->>'ban_reason', ''));
BEGIN
    IF COALESCE((v_perms->>'is_banned')::boolean, FALSE) THEN
        IF v_ban_reason <> '' THEN
            RAISE EXCEPTION 'تم حظر حسابك من الإدارة: %', v_ban_reason;
        ELSE
            RAISE EXCEPTION 'تم حظر حسابك مؤقتاً أو دائماً من الإدارة';
        END IF;
    END IF;

    IF v_scope = 'online' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'online_multiplayer', TRUE) THEN
            RAISE EXCEPTION 'المباريات الأونلاين متوقفة أو غير متاحة لحسابك حالياً';
        END IF;

    ELSIF v_scope = 'ghost_match' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'online_multiplayer', TRUE)
           OR NOT public._is_feature_effectively_enabled(p_uid, 'ghost_matches', TRUE) THEN
            RAISE EXCEPTION 'معارك الأشباح غير متاحة حالياً من الإدارة';
        END IF;

    ELSIF v_scope = 'private_room' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'private_rooms', TRUE) THEN
            RAISE EXCEPTION 'غرف التحدي الخاصة غير متاحة حالياً من الإدارة';
        END IF;

    ELSIF v_scope = 'diwan' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'diwan_chat', TRUE) THEN
            RAISE EXCEPTION 'ديوان الأحفاد متوقف أو غير متاح لحسابك حالياً';
        END IF;
        IF COALESCE((v_perms->>'is_diwan_muted')::boolean, FALSE) THEN
            RAISE EXCEPTION 'تم كتم مشاركتك في الديوان مؤقتاً بسبب مخالفة الآداب';
        END IF;

    ELSIF v_scope = 'guilds' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'guilds_arenas', TRUE) THEN
            RAISE EXCEPTION 'نظام الكتائب والبطولات الجماعية غير متاح لحسابك حالياً';
        END IF;

    ELSIF v_scope = 'guild_chat' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'guilds_arenas', TRUE)
           OR NOT public._is_feature_effectively_enabled(p_uid, 'guild_chat', TRUE) THEN
            RAISE EXCEPTION 'دردشة الكتيبة غير متاحة لحسابك حالياً';
        END IF;
        IF COALESCE((v_perms->>'is_diwan_muted')::boolean, FALSE) THEN
            RAISE EXCEPTION 'تم كتم مشاركتك في المحادثات مؤقتاً بسبب مخالفة الآداب';
        END IF;

    ELSIF v_scope = 'friendships' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'friendships', TRUE) THEN
            RAISE EXCEPTION 'نظام الصداقة غير متاح لحسابك حالياً';
        END IF;

    ELSIF v_scope = 'private_chat' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'private_chat', TRUE) THEN
            RAISE EXCEPTION 'المحادثات الخاصة غير متاحة لحسابك حالياً';
        END IF;

    ELSIF v_scope = 'private_chat_free_text' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'private_chat_free_text', TRUE) THEN
            RAISE EXCEPTION 'الكتابة الحرة في الخاص مقيّدة حالياً؛ يمكنك استخدام العبارات الجاهزة والدعوات';
        END IF;

    ELSIF v_scope = 'conquest_map' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'conquest_map', TRUE) THEN
            RAISE EXCEPTION 'خريطة الفتوحات غير متاحة لحسابك حالياً';
        END IF;

    ELSIF v_scope = 'daily_challenges' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'daily_challenges', TRUE) THEN
            RAISE EXCEPTION 'تحدي اليوم غير متاح لحسابك حالياً';
        END IF;

    ELSIF v_scope = 'knights_store' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'knights_store', TRUE) THEN
            RAISE EXCEPTION 'سوق الفرسان غير متاح لحسابك حالياً';
        END IF;

    ELSIF v_scope = 'live_arena_join' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'guilds_arenas', TRUE) THEN
            RAISE EXCEPTION 'نظام الكتائب والبطولات الجماعية غير متاح لحسابك حالياً';
        END IF;

    ELSIF v_scope = 'host_live_arena' THEN
        IF NOT public._is_feature_effectively_enabled(p_uid, 'guilds_arenas', TRUE) THEN
            RAISE EXCEPTION 'نظام الكتائب والبطولات الجماعية غير متاح لحسابك حالياً';
        END IF;
        IF NOT COALESCE((v_perms->>'effective_can_host_live_arenas')::boolean, FALSE) THEN
            IF v_perms->>'can_host_live_arenas' = 'false' THEN
                RAISE EXCEPTION 'تم منعك فردياً من إنشاء البطولات الحية من الإدارة';
            ELSE
                RAISE EXCEPTION 'إنشاء البطولات الحية محصور حالياً بالمعلمين والمشرفين المعتمدين';
            END IF;
        END IF;
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public._assert_player_allowed(UUID, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._assert_player_allowed(UUID, TEXT) TO service_role;

-- Upgrade get_app_control_state (same signature -> 0 overloads, additive JSON keys)
CREATE OR REPLACE FUNCTION public.get_app_control_state(
    p_platform TEXT DEFAULT 'android',
    p_version_code INTEGER DEFAULT 0,
    p_client_config_version BIGINT DEFAULT 0,
    p_player_code TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_platform TEXT := COALESCE(NULLIF(LOWER(BTRIM(p_platform)), ''), 'android');
    v_uid UUID := auth.uid();
    v_is_admin BOOLEAN := public.check_is_admin();
    v_is_owner BOOLEAN := public._is_user_owner(v_uid);
    v_perms JSONB := public._get_effective_player_permissions(v_uid);
    v_raw_code TEXT := UPPER(BTRIM(COALESCE(p_player_code, '')));
    v_valid_code TEXT := NULL;
    v_config RECORD;
    v_active_event JSONB := NULL;
    v_personal_announcements JSONB := '[]'::jsonb;
    v_all_announcements JSONB := '[]'::jsonb;
    v_force_update BOOLEAN := FALSE;
    v_optional_update BOOLEAN := FALSE;
BEGIN
    IF v_raw_code ~ '^SAH-[A-Z0-9]{4,8}$' AND LENGTH(v_raw_code) BETWEEN 8 AND 12 THEN
        v_valid_code := v_raw_code;
    END IF;

    SELECT
        cfg.platform,
        cfg.min_version_code,
        cfg.latest_version_code,
        cfg.latest_version_name,
        cfg.update_title,
        cfg.update_message,
        cfg.update_url,
        cfg.maintenance_mode,
        cfg.maintenance_title,
        cfg.maintenance_message,
        cfg.feature_flags,
        cfg.dynamic_settings,
        cfg.pinned_diwan_notice,
        cfg.config_version,
        cfg.cms_version,
        cfg.ethics_version,
        cfg.updated_at
    INTO v_config
    FROM public.app_release_config cfg
    WHERE cfg.platform = v_platform
    LIMIT 1;

    IF NOT FOUND THEN
        SELECT
            cfg.platform,
            cfg.min_version_code,
            cfg.latest_version_code,
            cfg.latest_version_name,
            cfg.update_title,
            cfg.update_message,
            cfg.update_url,
            cfg.maintenance_mode,
            cfg.maintenance_title,
            cfg.maintenance_message,
            cfg.feature_flags,
            cfg.dynamic_settings,
            cfg.pinned_diwan_notice,
            cfg.config_version,
            cfg.cms_version,
            cfg.ethics_version,
            cfg.updated_at
        INTO v_config
        FROM public.app_release_config cfg
        WHERE cfg.platform = 'android'
        LIMIT 1;
    END IF;

    SELECT COALESCE(
        jsonb_agg(to_jsonb(t) ORDER BY t.is_mandatory_rank ASC, t.created_at DESC),
        '[]'::jsonb
    )
    INTO v_personal_announcements
    FROM (
        SELECT
            ann.id,
            ann.title,
            ann.body,
            ann.message_type,
            ann.target_scope,
            ann.target_user_id,
            ann.target_player_code,
            ann.cta_label,
            ann.cta_route,
            ann.is_dismissible,
            ann.min_version_code,
            ann.max_version_code,
            ann.expires_at,
            ann.created_at,
            CASE WHEN ann.message_type = 'mandatory' THEN 0 ELSE 1 END AS is_mandatory_rank
        FROM public.admin_announcements ann
        WHERE ann.is_active = TRUE
          AND ann.target_scope = 'single_user'
          AND (ann.starts_at IS NULL OR ann.starts_at <= NOW())
          AND (ann.expires_at IS NULL OR ann.expires_at > NOW())
          AND (
              COALESCE(p_version_code, 0) <= 0
              OR (
                  (ann.min_version_code IS NULL OR p_version_code >= ann.min_version_code)
                  AND (ann.max_version_code IS NULL OR p_version_code <= ann.max_version_code)
              )
          )
          AND (
              (v_uid IS NOT NULL AND ann.target_user_id = v_uid)
              OR (v_valid_code IS NOT NULL AND ann.target_player_code = v_valid_code)
          )
          AND NOT EXISTS (
              SELECT 1
              FROM public.user_announcement_receipts rec
              WHERE rec.announcement_id = ann.id
                AND (
                    (v_uid IS NOT NULL AND (rec.recipient_key = ('uid:' || v_uid::text) OR rec.user_id = v_uid))
                    OR (v_valid_code IS NOT NULL AND (rec.recipient_key = ('code:' || v_valid_code) OR rec.player_code = v_valid_code))
                )
          )
        ORDER BY CASE WHEN ann.message_type = 'mandatory' THEN 0 ELSE 1 END ASC, ann.created_at DESC
        LIMIT 5
    ) t;

    -- Fast short-circuit path (ultra-frugal <350B payload when global config unchanged)
    IF COALESCE(p_client_config_version, 0) > 0
       AND COALESCE(v_config.config_version, 1) = p_client_config_version
       AND jsonb_array_length(v_personal_announcements) = 0 THEN
        RETURN jsonb_build_object(
            'changed', FALSE,
            'config_version', COALESCE(v_config.config_version, 1),
            'cms_version', COALESCE(v_config.cms_version, 1),
            'ethics_version', COALESCE(v_config.ethics_version, 1),
            'is_admin', v_is_admin,
            'is_owner', v_is_owner,
            'player_permissions', (v_perms - 'notes'),
            'server_time', NOW()
        );
    END IF;

    IF COALESCE(p_version_code, 0) > 0 AND v_config IS NOT NULL THEN
        v_force_update := (p_version_code < v_config.min_version_code);
        v_optional_update := (NOT v_force_update AND p_version_code < v_config.latest_version_code);
    END IF;

    SELECT jsonb_build_object(
        'id', ev.id,
        'badge_text', ev.badge_text,
        'title', ev.title,
        'subtitle', ev.subtitle,
        'body', ev.body,
        'cta_label', ev.cta_label,
        'action_type', ev.action_type,
        'action_target', ev.action_target,
        'theme_color_hex', ev.theme_color_hex,
        'icon_name', ev.icon_name,
        'priority', ev.priority,
        'starts_at', ev.starts_at,
        'ends_at', ev.ends_at,
        'updated_at', ev.updated_at
    )
    INTO v_active_event
    FROM public.app_dynamic_events ev
    WHERE ev.is_active = TRUE
      AND (ev.ends_at IS NULL OR ev.ends_at > NOW())
    ORDER BY
        CASE WHEN ev.starts_at IS NULL OR ev.starts_at <= NOW() THEN 0 ELSE 1 END ASC,
        ev.priority DESC,
        ev.updated_at DESC
    LIMIT 1;

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id', comb.id,
                'title', comb.title,
                'body', comb.body,
                'message_type', comb.message_type,
                'target_scope', comb.target_scope,
                'target_user_id', comb.target_user_id,
                'target_player_code', comb.target_player_code,
                'cta_label', comb.cta_label,
                'cta_route', comb.cta_route,
                'is_dismissible', comb.is_dismissible,
                'min_version_code', comb.min_version_code,
                'max_version_code', comb.max_version_code,
                'expires_at', comb.expires_at,
                'created_at', comb.created_at
            )
            ORDER BY comb.scope_rank ASC, comb.mandatory_rank ASC, comb.created_at DESC
        ),
        '[]'::jsonb
    )
    INTO v_all_announcements
    FROM (
        SELECT
            ann.id,
            ann.title,
            ann.body,
            ann.message_type,
            ann.target_scope,
            ann.target_user_id,
            ann.target_player_code,
            ann.cta_label,
            ann.cta_route,
            ann.is_dismissible,
            ann.min_version_code,
            ann.max_version_code,
            ann.expires_at,
            ann.created_at,
            CASE WHEN ann.target_scope = 'single_user' THEN 0 ELSE 1 END AS scope_rank,
            CASE WHEN ann.message_type = 'mandatory' THEN 0 ELSE 1 END AS mandatory_rank
        FROM public.admin_announcements ann
        WHERE ann.is_active = TRUE
          AND (ann.starts_at IS NULL OR ann.starts_at <= NOW())
          AND (ann.expires_at IS NULL OR ann.expires_at > NOW())
          AND (
              COALESCE(p_version_code, 0) <= 0
              OR (
                  (ann.min_version_code IS NULL OR p_version_code >= ann.min_version_code)
                  AND (ann.max_version_code IS NULL OR p_version_code <= ann.max_version_code)
              )
          )
          AND (
              ann.target_scope = 'all'
              OR (
                  ann.target_scope = 'single_user'
                  AND (
                      (v_uid IS NOT NULL AND ann.target_user_id = v_uid)
                      OR (v_valid_code IS NOT NULL AND ann.target_player_code = v_valid_code)
                  )
              )
          )
          AND NOT EXISTS (
              SELECT 1
              FROM public.user_announcement_receipts rec
              WHERE rec.announcement_id = ann.id
                AND (
                    (v_uid IS NOT NULL AND (rec.recipient_key = ('uid:' || v_uid::text) OR rec.user_id = v_uid))
                    OR (v_valid_code IS NOT NULL AND (rec.recipient_key = ('code:' || v_valid_code) OR rec.player_code = v_valid_code))
                )
          )
        ORDER BY
            CASE WHEN ann.target_scope = 'single_user' THEN 0 ELSE 1 END ASC,
            CASE WHEN ann.message_type = 'mandatory' THEN 0 ELSE 1 END ASC,
            ann.created_at DESC
        LIMIT 10
    ) comb;

    RETURN jsonb_build_object(
        'changed', TRUE,
        'config_version', COALESCE(v_config.config_version, 1),
        'cms_version', COALESCE(v_config.cms_version, 1),
        'ethics_version', COALESCE(v_config.ethics_version, 1),
        'is_admin', v_is_admin,
        'is_owner', v_is_owner,
        'player_permissions', (v_perms - 'notes'),
        'server_time', NOW(),
        'release_config', jsonb_build_object(
            'platform', COALESCE(v_config.platform, 'android'),
            'min_version_code', COALESCE(v_config.min_version_code, 1),
            'latest_version_code', COALESCE(v_config.latest_version_code, 25),
            'latest_version_name', COALESCE(v_config.latest_version_name, '1.3.1'),
            'update_title', COALESCE(v_config.update_title, 'تحديث جديد متاح'),
            'update_message', COALESCE(v_config.update_message, ''),
            'update_url', COALESCE(v_config.update_url, 'https://play.google.com/store/apps/details?id=com.ahfad.alsahaba.battle'),
            'maintenance_mode', COALESCE(v_config.maintenance_mode, FALSE),
            'maintenance_title', COALESCE(v_config.maintenance_title, 'صيانة وتحسينات مؤقتة'),
            'maintenance_message', COALESCE(v_config.maintenance_message, ''),
            'feature_flags', COALESCE(v_config.feature_flags, '{}'::jsonb),
            'dynamic_settings', COALESCE(v_config.dynamic_settings, '{}'::jsonb),
            'pinned_diwan_notice', COALESCE(v_config.pinned_diwan_notice, ''),
            'config_version', COALESCE(v_config.config_version, 1),
            'cms_version', COALESCE(v_config.cms_version, 1),
            'ethics_version', COALESCE(v_config.ethics_version, 1),
            'force_update', v_force_update,
            'optional_update', v_optional_update,
            'updated_at', v_config.updated_at
        ),
        'active_event', v_active_event,
        'announcements', v_all_announcements
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_app_control_state(TEXT, INTEGER, BIGINT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_app_control_state(TEXT, INTEGER, BIGINT, TEXT) TO anon, authenticated, service_role;

-- Upgrade admin_upsert_release_config in-place (exact 11-arg signature -> 0 Overloads, 0 DROP!)
CREATE OR REPLACE FUNCTION public.admin_upsert_release_config(
    p_platform TEXT DEFAULT 'android',
    p_min_version_code INTEGER DEFAULT 1,
    p_latest_version_code INTEGER DEFAULT 25,
    p_latest_version_name TEXT DEFAULT '1.3.1',
    p_update_title TEXT DEFAULT 'تحديث جديد متاح',
    p_update_message TEXT DEFAULT '',
    p_update_url TEXT DEFAULT 'https://play.google.com/store/apps/details?id=com.ahfad.alsahaba.battle',
    p_maintenance_mode BOOLEAN DEFAULT FALSE,
    p_maintenance_title TEXT DEFAULT 'صيانة وتحسينات مؤقتة',
    p_maintenance_message TEXT DEFAULT '',
    p_feature_flags JSONB DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_platform TEXT := COALESCE(NULLIF(LOWER(BTRIM(p_platform)), ''), 'android');
    v_min_code INTEGER := GREATEST(1, COALESCE(p_min_version_code, 1));
    v_latest_code INTEGER := GREATEST(v_min_code, COALESCE(p_latest_version_code, 25));
    v_row RECORD;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    INSERT INTO public.app_release_config (
        platform, min_version_code, latest_version_code, latest_version_name,
        update_title, update_message, update_url,
        maintenance_mode, maintenance_title, maintenance_message,
        feature_flags, config_version, updated_by, updated_at
    )
    VALUES (
        v_platform, v_min_code, v_latest_code,
        COALESCE(NULLIF(BTRIM(p_latest_version_name), ''), '1.3.1'),
        COALESCE(NULLIF(BTRIM(p_update_title), ''), 'تحديث جديد متاح'),
        COALESCE(BTRIM(p_update_message), ''),
        COALESCE(NULLIF(BTRIM(p_update_url), ''), 'https://play.google.com/store/apps/details?id=com.ahfad.alsahaba.battle'),
        COALESCE(p_maintenance_mode, FALSE),
        COALESCE(NULLIF(BTRIM(p_maintenance_title), ''), 'صيانة وتحسينات مؤقتة'),
        COALESCE(BTRIM(p_maintenance_message), ''),
        COALESCE(p_feature_flags, '{}'::jsonb),
        1, v_uid, NOW()
    )
    ON CONFLICT (platform) DO UPDATE
    SET min_version_code = EXCLUDED.min_version_code,
        latest_version_code = EXCLUDED.latest_version_code,
        latest_version_name = EXCLUDED.latest_version_name,
        update_title = EXCLUDED.update_title,
        update_message = EXCLUDED.update_message,
        update_url = EXCLUDED.update_url,
        maintenance_mode = EXCLUDED.maintenance_mode,
        maintenance_title = EXCLUDED.maintenance_title,
        maintenance_message = EXCLUDED.maintenance_message,
        feature_flags = CASE
            WHEN p_feature_flags IS NOT NULL THEN COALESCE(app_release_config.feature_flags, '{}'::jsonb) || p_feature_flags
            ELSE app_release_config.feature_flags
        END,
        config_version = app_release_config.config_version + 1,
        updated_by = v_uid,
        updated_at = NOW()
    RETURNING * INTO v_row;

    RETURN to_jsonb(v_row);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_upsert_release_config(TEXT, INTEGER, INTEGER, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_release_config(TEXT, INTEGER, INTEGER, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, JSONB) TO authenticated, service_role;

-- Dedicated additive RPC for dynamic operational limits & pinned Diwan notice (0 Overloads)
CREATE OR REPLACE FUNCTION public.admin_update_dynamic_settings(
    p_dynamic_settings JSONB DEFAULT NULL,
    p_pinned_diwan_notice TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_clean_settings JSONB := NULL;
    v_row RECORD;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF p_dynamic_settings IS NOT NULL AND jsonb_typeof(p_dynamic_settings) = 'object' THEN
        v_clean_settings := jsonb_build_object(
            'dm_ttl_days', LEAST(GREATEST(COALESCE((p_dynamic_settings->>'dm_ttl_days')::integer, 14), 3), 90),
            'dm_report_freeze_days', LEAST(GREATEST(COALESCE((p_dynamic_settings->>'dm_report_freeze_days')::integer, 30), 7), 180),
            'dm_rate_limit_seconds', LEAST(GREATEST(COALESCE((p_dynamic_settings->>'dm_rate_limit_seconds')::integer, 2), 1), 30),
            'dm_max_chars', LEAST(GREATEST(COALESCE((p_dynamic_settings->>'dm_max_chars')::integer, 300), 50), 500),
            'max_friends_limit', LEAST(GREATEST(COALESCE((p_dynamic_settings->>'max_friends_limit')::integer, 50), 5), 200)
        );
    END IF;

    UPDATE public.app_release_config cfg
    SET dynamic_settings = CASE
            WHEN v_clean_settings IS NOT NULL THEN COALESCE(cfg.dynamic_settings, '{}'::jsonb) || v_clean_settings
            ELSE cfg.dynamic_settings
        END,
        pinned_diwan_notice = CASE
            WHEN p_pinned_diwan_notice IS NOT NULL THEN LEFT(BTRIM(p_pinned_diwan_notice), 180)
            ELSE cfg.pinned_diwan_notice
        END,
        config_version = cfg.config_version + 1,
        updated_by = v_uid,
        updated_at = NOW()
    WHERE cfg.platform = 'android'
    RETURNING * INTO v_row;

    PERFORM public._write_admin_audit_log(
        'update_dynamic_settings',
        'app_release_config',
        'android',
        'تحديث الإعدادات الديناميكية للتطبيق',
        jsonb_build_object('dynamic_settings', v_clean_settings, 'pinned_diwan_notice', p_pinned_diwan_notice)
    );

    RETURN to_jsonb(v_row);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_update_dynamic_settings(JSONB, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_dynamic_settings(JSONB, TEXT) TO authenticated, service_role;

-- Additive v2 RPC for tri-state per-player feature_overrides (0 Overloads, 0 DROP!)
CREATE OR REPLACE FUNCTION public.admin_upsert_player_permissions_v2(
    p_user_id UUID,
    p_is_banned BOOLEAN DEFAULT FALSE,
    p_ban_hours INTEGER DEFAULT NULL,
    p_ban_reason TEXT DEFAULT '',
    p_can_use_online BOOLEAN DEFAULT TRUE,
    p_can_use_diwan BOOLEAN DEFAULT TRUE,
    p_can_use_guilds BOOLEAN DEFAULT TRUE,
    p_can_host_live_arenas BOOLEAN DEFAULT NULL,
    p_notes TEXT DEFAULT '',
    p_feature_overrides JSONB DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_admin_uid UUID := auth.uid();
    v_is_banned BOOLEAN := COALESCE(p_is_banned, FALSE);
    v_banned_until TIMESTAMPTZ := NULL;
    v_reason TEXT := LEFT(BTRIM(COALESCE(p_ban_reason, '')), 200);
    v_notes TEXT := LEFT(BTRIM(COALESCE(p_notes, '')), 240);
    v_player_code TEXT := NULL;
    v_allowed_keys TEXT[] := ARRAY[
        'online_multiplayer', 'ghost_matches', 'private_rooms', 'knights_store',
        'show_event_banner', 'daily_challenges', 'royal_inbox', 'live_announcement_ping',
        'wise_teacher_mode', 'diwan_chat', 'guilds_arenas', 'quick_phrases',
        'conquest_map', 'islamic_library', 'viral_share_cards', 'floating_zikr_capsule',
        'home_widget', 'local_multiplayer', 'global_leaderboard',
        'friendships', 'guild_chat', 'private_chat', 'private_chat_free_text',
        'bypass_maintenance'
    ];
    v_clean_overrides JSONB := NULL;
    v_k TEXT;
    v_v JSONB;
    v_effective JSONB;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF p_user_id IS NULL THEN
        RAISE EXCEPTION 'Target user_id is required';
    END IF;

    IF v_is_banned AND public._is_user_admin(p_user_id) THEN
        RAISE EXCEPTION 'لا يمكن حظر حساب مشرف في لوحة الإدارة';
    END IF;

    IF v_is_banned THEN
        IF p_ban_hours IS NOT NULL AND p_ban_hours > 0 THEN
            v_banned_until := NOW() + make_interval(hours => LEAST(p_ban_hours, 8760));
        ELSE
            v_banned_until := NULL;
        END IF;
    ELSE
        v_banned_until := NULL;
        v_reason := '';
    END IF;

    -- Strictly sanitize feature_overrides: keep ONLY whitelisted keys with strict boolean values
    IF p_feature_overrides IS NOT NULL AND jsonb_typeof(p_feature_overrides) = 'object' THEN
        v_clean_overrides := '{}'::jsonb;
        FOR v_k, v_v IN SELECT kv.key, kv.value FROM jsonb_each(p_feature_overrides) kv LOOP
            IF v_k = ANY(v_allowed_keys) AND jsonb_typeof(v_v) = 'boolean' THEN
                v_clean_overrides := v_clean_overrides || jsonb_build_object(v_k, v_v);
            END IF;
        END LOOP;
    END IF;

    SELECT pd.player_code
    INTO v_player_code
    FROM public.player_directory pd
    WHERE pd.user_id = p_user_id
    ORDER BY pd.last_seen_at DESC NULLS LAST
    LIMIT 1;

    INSERT INTO public.player_permissions (
        user_id, player_code, is_banned, banned_until, ban_reason,
        can_use_online, can_use_diwan, can_use_guilds, can_host_live_arenas,
        feature_overrides, notes, updated_by, updated_at
    )
    VALUES (
        p_user_id, v_player_code, v_is_banned, v_banned_until, v_reason,
        COALESCE(p_can_use_online, TRUE),
        COALESCE(p_can_use_diwan, TRUE),
        COALESCE(p_can_use_guilds, TRUE),
        p_can_host_live_arenas,
        COALESCE(v_clean_overrides, '{}'::jsonb),
        v_notes, v_admin_uid, NOW()
    )
    ON CONFLICT (user_id) DO UPDATE
    SET player_code = COALESCE(EXCLUDED.player_code, public.player_permissions.player_code),
        is_banned = EXCLUDED.is_banned,
        banned_until = EXCLUDED.banned_until,
        ban_reason = EXCLUDED.ban_reason,
        can_use_online = EXCLUDED.can_use_online,
        can_use_diwan = EXCLUDED.can_use_diwan,
        can_use_guilds = EXCLUDED.can_use_guilds,
        can_host_live_arenas = EXCLUDED.can_host_live_arenas,
        feature_overrides = CASE
            WHEN v_clean_overrides IS NOT NULL THEN v_clean_overrides
            ELSE public.player_permissions.feature_overrides
        END,
        notes = EXCLUDED.notes,
        updated_by = v_admin_uid,
        updated_at = NOW();

    v_effective := public._get_effective_player_permissions(p_user_id);

    PERFORM public._write_admin_audit_log(
        'upsert_player_permissions',
        'player_permissions',
        p_user_id::text,
        COALESCE(NULLIF(v_reason, ''), NULLIF(v_notes, ''), 'تحديث صلاحيات/حظر وتخصيص ميزات لاعب'),
        jsonb_build_object(
            'player_code', v_player_code,
            'is_banned', v_is_banned,
            'ban_hours', p_ban_hours,
            'can_use_online', COALESCE(p_can_use_online, TRUE),
            'can_use_diwan', COALESCE(p_can_use_diwan, TRUE),
            'can_use_guilds', COALESCE(p_can_use_guilds, TRUE),
            'can_host_live_arenas', p_can_host_live_arenas,
            'feature_overrides', COALESCE(v_clean_overrides, v_effective->'feature_overrides')
        )
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'user_id', p_user_id,
        'player_code', v_player_code,
        'permissions', v_effective
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_upsert_player_permissions_v2(UUID, BOOLEAN, INTEGER, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_player_permissions_v2(UUID, BOOLEAN, INTEGER, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT, JSONB) TO authenticated, service_role;

-- Legacy 9-arg wrapper delegates cleanly to v2 (preserves 100% compatibility + 0 overloads)
CREATE OR REPLACE FUNCTION public.admin_upsert_player_permissions(
    p_user_id UUID,
    p_is_banned BOOLEAN DEFAULT FALSE,
    p_ban_hours INTEGER DEFAULT NULL,
    p_ban_reason TEXT DEFAULT '',
    p_can_use_online BOOLEAN DEFAULT TRUE,
    p_can_use_diwan BOOLEAN DEFAULT TRUE,
    p_can_use_guilds BOOLEAN DEFAULT TRUE,
    p_can_host_live_arenas BOOLEAN DEFAULT NULL,
    p_notes TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
BEGIN
    RETURN public.admin_upsert_player_permissions_v2(
        p_user_id => p_user_id,
        p_is_banned => p_is_banned,
        p_ban_hours => p_ban_hours,
        p_ban_reason => p_ban_reason,
        p_can_use_online => p_can_use_online,
        p_can_use_diwan => p_can_use_diwan,
        p_can_use_guilds => p_can_use_guilds,
        p_can_host_live_arenas => p_can_host_live_arenas,
        p_notes => p_notes,
        p_feature_overrides => NULL
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_upsert_player_permissions(UUID, BOOLEAN, INTEGER, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_player_permissions(UUID, BOOLEAN, INTEGER, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT) TO authenticated, service_role;

-- Lightweight daily habit summary sync (strict 5-key whitelist + <= 512 bytes guard)
CREATE OR REPLACE FUNCTION public.sync_daily_habit_summary(p_summary JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_streak INTEGER := 0;
    v_best_streak INTEGER := 0;
    v_total_days INTEGER := 0;
    v_weekly_chests INTEGER := 0;
    v_last_date TEXT := '';
    v_clean JSONB;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Unauthorized: authentication required';
    END IF;

    IF p_summary IS NULL OR jsonb_typeof(p_summary) <> 'object' THEN
        RAISE EXCEPTION 'Invalid summary payload';
    END IF;

    v_streak := LEAST(GREATEST(COALESCE((p_summary->>'streak')::integer, 0), 0), 3650);
    v_best_streak := LEAST(GREATEST(COALESCE((p_summary->>'best_streak')::integer, v_streak), v_streak), 3650);
    v_total_days := LEAST(GREATEST(COALESCE((p_summary->>'total_days')::integer, 0), 0), 3650);
    v_weekly_chests := LEAST(GREATEST(COALESCE((p_summary->>'weekly_chests')::integer, 0), 0), 1000);
    v_last_date := BTRIM(COALESCE(p_summary->>'last_date', ''));

    IF v_last_date <> '' AND v_last_date !~ '^\d{4}-\d{2}-\d{2}$' THEN
        v_last_date := '';
    END IF;

    v_clean := jsonb_build_object(
        'streak', v_streak,
        'best_streak', v_best_streak,
        'total_days', v_total_days,
        'weekly_chests', v_weekly_chests,
        'last_date', v_last_date
    );

    IF octet_length(v_clean::text) > 512 THEN
        RAISE EXCEPTION 'Summary payload exceeds 512-byte limit';
    END IF;

    UPDATE public.user_progress up
    SET daily_habit_summary = v_clean,
        updated_at = NOW()
    WHERE up.user_id = v_uid;

    RETURN jsonb_build_object('ok', TRUE, 'daily_habit_summary', v_clean);
END;
$$;

REVOKE ALL ON FUNCTION public.sync_daily_habit_summary(JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_daily_habit_summary(JSONB) TO authenticated, service_role;

-- Upgrade admin_get_player_detail (same signature -> 0 overloads, adds conquest, daily habit & social summaries)
CREATE OR REPLACE FUNCTION public.admin_get_player_detail(
    p_user_id UUID DEFAULT NULL,
    p_player_code TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_code TEXT := NULLIF(UPPER(BTRIM(COALESCE(p_player_code, ''))), '');
    v_uid UUID := p_user_id;
    v_dir JSONB := NULL;
    v_prog JSONB := NULL;
    v_lb JSONB := NULL;
    v_inventory JSONB := '[]'::jsonb;
    v_matches JSONB := '[]'::jsonb;
    v_permissions JSONB := NULL;
    v_diwan_mod JSONB := NULL;
    v_conquest JSONB := NULL;
    v_social JSONB := NULL;
    v_daily_habit JSONB := '{}'::jsonb;
    v_friends_cnt INTEGER := 0;
    v_threads_cnt INTEGER := 0;
    v_pm_sent_cnt INTEGER := 0;
    v_rep_against INTEGER := 0;
    v_rep_filed INTEGER := 0;
    v_guild_name TEXT := NULL;
    v_guild_role TEXT := NULL;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_uid IS NULL AND v_code IS NULL THEN
        RAISE EXCEPTION 'Provide p_user_id or p_player_code';
    END IF;

    IF v_uid IS NULL AND v_code IS NOT NULL THEN
        SELECT pd.user_id INTO v_uid
        FROM public.player_directory pd
        WHERE pd.player_code = v_code
        LIMIT 1;
    END IF;

    SELECT to_jsonb(pd)
    INTO v_dir
    FROM public.player_directory pd
    WHERE (v_uid IS NOT NULL AND pd.user_id = v_uid)
       OR (v_code IS NOT NULL AND pd.player_code = v_code)
    LIMIT 1;

    IF v_uid IS NOT NULL THEN
        SELECT to_jsonb(up), COALESCE(up.daily_habit_summary, '{}'::jsonb)
        INTO v_prog, v_daily_habit
        FROM public.user_progress up
        WHERE up.user_id = v_uid
        LIMIT 1;

        SELECT to_jsonb(lb)
        INTO v_lb
        FROM public.leaderboard lb
        WHERE lb.user_id = v_uid
        LIMIT 1;

        SELECT COALESCE(
            jsonb_agg(
                jsonb_build_object(
                    'item_id', ui.item_id,
                    'purchased_at', ui.purchased_at,
                    'title', COALESCE(s.title, ui.item_id),
                    'category', s.category,
                    'is_visible', COALESCE(s.is_visible, TRUE)
                )
                ORDER BY ui.purchased_at DESC
            ),
            '[]'::jsonb
        )
        INTO v_inventory
        FROM public.user_inventory ui
        LEFT JOIN public.store_items s ON s.id = ui.item_id
        WHERE ui.user_id = v_uid;

        SELECT COALESCE(jsonb_agg(to_jsonb(rm)), '[]'::jsonb)
        INTO v_matches
        FROM (
            SELECT
                m.id, m.status, m.winner_id, m.is_ghost_match, m.is_friendly,
                mp.current_score AS my_score, mp.finished_at, m.created_at
            FROM public.match_participants mp
            JOIN public.matches m ON m.id = mp.match_id
            WHERE mp.user_id = v_uid
            ORDER BY m.created_at DESC
            LIMIT 10
        ) rm;

        v_permissions := public._get_effective_player_permissions(v_uid);

        SELECT jsonb_build_object(
            'user_id', dm.user_id,
            'muted_until', dm.muted_until,
            'reason', COALESCE(dm.reason, ''),
            'is_active', (dm.muted_until IS NOT NULL AND dm.muted_until > NOW()),
            'updated_at', dm.updated_at
        )
        INTO v_diwan_mod
        FROM public.diwan_moderation dm
        WHERE dm.user_id = v_uid
        LIMIT 1;

        -- Conquest Map 2.5D summary
        SELECT jsonb_build_object(
            'highest_chapter_unlocked', COALESCE(ccp.highest_chapter_unlocked, 1),
            'total_stars', COALESCE(ccp.total_campaign_stars, 0),
            'completed_stages_count', (
                SELECT COUNT(*)::integer FROM jsonb_object_keys(COALESCE(ccp.stage_stars, '{}'::jsonb))
            ),
            'claimed_chests_count', COALESCE(array_length(ccp.claimed_chests, 1), 0),
            'unlocked_scrolls_count', COALESCE(array_length(ccp.unlocked_scrolls, 1), 0),
            'updated_at', ccp.updated_at
        )
        INTO v_conquest
        FROM public.conquest_campaign_progress ccp
        WHERE ccp.user_id = v_uid
        LIMIT 1;

        -- Social & moderation activity summary
        SELECT COUNT(*)::integer INTO v_friends_cnt
        FROM public.friendships f
        WHERE f.status = 'accepted'
          AND (f.requester_id = v_uid OR f.addressee_id = v_uid);

        SELECT COUNT(*)::integer INTO v_threads_cnt
        FROM public.private_conversations pc
        WHERE pc.user_a_id = v_uid OR pc.user_b_id = v_uid;

        SELECT COUNT(*)::integer INTO v_pm_sent_cnt
        FROM public.private_messages pm
        WHERE pm.sender_id = v_uid
          AND (pm.expires_at > NOW() OR (pm.preserved_until IS NOT NULL AND pm.preserved_until > NOW()));

        SELECT COUNT(*)::integer INTO v_rep_against
        FROM public.private_message_reports pmr
        WHERE pmr.reported_user_id = v_uid;

        SELECT COUNT(*)::integer INTO v_rep_filed
        FROM public.private_message_reports pmr
        WHERE pmr.reporter_id = v_uid;

        SELECT g.name, gm.role
        INTO v_guild_name, v_guild_role
        FROM public.guild_members gm
        JOIN public.guilds g ON g.id = gm.guild_id
        WHERE gm.user_id = v_uid
        LIMIT 1;

        v_social := jsonb_build_object(
            'friends_count', v_friends_cnt,
            'private_threads_count', v_threads_cnt,
            'private_messages_sent', v_pm_sent_cnt,
            'private_reports_against', v_rep_against,
            'private_reports_filed', v_rep_filed,
            'guild_name', v_guild_name,
            'guild_role', v_guild_role,
            'allow_private_messages_from_friends', COALESCE((v_permissions->>'allow_private_messages_from_friends')::boolean, TRUE)
        );
    END IF;

    RETURN jsonb_build_object(
        'user_id', v_uid,
        'player_code', COALESCE(v_code, v_dir->>'player_code'),
        'directory', v_dir,
        'progress', v_prog,
        'leaderboard', v_lb,
        'inventory', v_inventory,
        'recent_matches', v_matches,
        'permissions', v_permissions,
        'diwan_moderation', v_diwan_mod,
        'conquest_summary', v_conquest,
        'daily_habit_summary', v_daily_habit,
        'social_summary', v_social,
        'viewer_is_owner', public._is_user_owner(auth.uid())
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_get_player_detail(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_player_detail(UUID, TEXT) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 2. DYNAMIC ETHICS ENCYCLOPEDIA RPCs
-- ----------------------------------------------------------------------------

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

REVOKE ALL ON FUNCTION public.get_ethics_dictionary_delta(BIGINT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_ethics_dictionary_delta(BIGINT) TO anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_list_ethics_dictionary()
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
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    SELECT COALESCE(cfg.ethics_version, 1)
    INTO v_ver
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;

    SELECT COALESCE(jsonb_agg(to_jsonb(ebw) ORDER BY ebw.is_active DESC, ebw.id DESC), '[]'::jsonb)
    INTO v_banned
    FROM public.ethics_banned_words ebw;

    SELECT COALESCE(jsonb_agg(to_jsonb(eww) ORDER BY eww.id DESC), '[]'::jsonb)
    INTO v_whitelist
    FROM public.ethics_whitelist_words eww;

    RETURN jsonb_build_object(
        'ethics_version', v_ver,
        'banned_words', v_banned,
        'whitelist_words', v_whitelist
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_ethics_dictionary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_ethics_dictionary() TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_manage_ethics_word(
    p_target TEXT,
    p_action TEXT,
    p_word TEXT DEFAULT '',
    p_match_mode TEXT DEFAULT 'exact_word',
    p_dialect_tag TEXT DEFAULT 'general',
    p_note TEXT DEFAULT '',
    p_id BIGINT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_target TEXT := LOWER(BTRIM(COALESCE(p_target, 'banned')));
    v_action TEXT := LOWER(BTRIM(COALESCE(p_action, 'add')));
    v_word TEXT := BTRIM(COALESCE(p_word, ''));
    v_mode TEXT := LOWER(BTRIM(COALESCE(p_match_mode, 'exact_word')));
    v_dialect TEXT := LOWER(BTRIM(COALESCE(p_dialect_tag, 'general')));
    v_note TEXT := LEFT(BTRIM(COALESCE(p_note, '')), 140);
    v_dummy BOOLEAN;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_target = 'banned' THEN
        IF v_action = 'add' THEN
            IF char_length(v_word) < 2 OR char_length(v_word) > 80 THEN
                RAISE EXCEPTION 'يجب أن تكون الكلمة بين حرفين و80 حرفاً';
            END IF;
            IF v_mode NOT IN ('exact_word', 'root_substring', 'regex_guard') THEN
                v_mode := 'exact_word';
            END IF;
            IF v_dialect NOT IN ('general', 'yemen', 'gulf', 'levant', 'egypt', 'maghreb', 'english', 'links') THEN
                v_dialect := 'general';
            END IF;
            -- Pre-validate regex before saving so invalid regex never breaks chat
            IF v_mode = 'regex_guard' THEN
                BEGIN
                    v_dummy := ('' ~* v_word);
                EXCEPTION WHEN invalid_regular_expression THEN
                    RAISE EXCEPTION 'تعبير Regex غير صالح: %', v_word;
                END;
            END IF;

            INSERT INTO public.ethics_banned_words (word, match_mode, dialect_tag, is_active, created_by)
            VALUES (v_word, v_mode, v_dialect, TRUE, v_uid)
            ON CONFLICT (word) DO UPDATE
            SET match_mode = EXCLUDED.match_mode,
                dialect_tag = EXCLUDED.dialect_tag,
                is_active = TRUE;

        ELSIF v_action = 'toggle' AND p_id IS NOT NULL THEN
            UPDATE public.ethics_banned_words ebw
            SET is_active = NOT ebw.is_active
            WHERE ebw.id = p_id;

        ELSIF v_action = 'delete' AND p_id IS NOT NULL THEN
            DELETE FROM public.ethics_banned_words ebw
            WHERE ebw.id = p_id;
        ELSE
            RAISE EXCEPTION 'Unsupported banned ethics action';
        END IF;

    ELSIF v_target = 'whitelist' THEN
        IF v_action = 'add' THEN
            IF char_length(v_word) < 2 OR char_length(v_word) > 80 THEN
                RAISE EXCEPTION 'يجب أن تكون الكلمة المستثناة بين حرفين و80 حرفاً';
            END IF;
            INSERT INTO public.ethics_whitelist_words (word, note)
            VALUES (v_word, v_note)
            ON CONFLICT (word) DO UPDATE SET note = EXCLUDED.note;

        ELSIF v_action = 'delete' AND p_id IS NOT NULL THEN
            DELETE FROM public.ethics_whitelist_words eww
            WHERE eww.id = p_id;
        ELSE
            RAISE EXCEPTION 'Unsupported whitelist ethics action';
        END IF;
    ELSE
        RAISE EXCEPTION 'Unsupported target: % (use banned or whitelist)', v_target;
    END IF;

    UPDATE public.app_release_config cfg
    SET ethics_version = cfg.ethics_version + 1,
        config_version = cfg.config_version + 1,
        updated_by = v_uid,
        updated_at = NOW()
    WHERE cfg.platform = 'android';

    PERFORM public._write_admin_audit_log(
        'manage_ethics_dictionary',
        v_target,
        COALESCE(NULLIF(v_word, ''), COALESCE(p_id::text, '')),
        'تحديث موسوعة فلتر الأخلاق (' || v_action || ')',
        jsonb_build_object('target', v_target, 'action', v_action, 'word', v_word, 'match_mode', v_mode, 'id', p_id)
    );

    RETURN public.admin_list_ethics_dictionary();
END;
$$;

REVOKE ALL ON FUNCTION public.admin_manage_ethics_word(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_manage_ethics_word(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_test_ethics_text(p_text TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;
    RETURN public._evaluate_ethics_text(p_text);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_test_ethics_text(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_test_ethics_text(TEXT) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 3. DIWAN v2 + GUILD PRIVATE CHAT + USER BLOCKS
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.admin_set_pinned_diwan_notice(
    p_notice TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_notice TEXT := LEFT(BTRIM(COALESCE(p_notice, '')), 180);
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    UPDATE public.app_release_config cfg
    SET pinned_diwan_notice = v_notice,
        config_version = cfg.config_version + 1,
        updated_by = v_uid,
        updated_at = NOW()
    WHERE cfg.platform = 'android';

    PERFORM public._write_admin_audit_log(
        'set_pinned_diwan_notice',
        'diwan',
        'global',
        CASE WHEN v_notice = '' THEN 'إزالة الإعلان المثبّت' ELSE 'تثبيت إعلان بالديوان' END,
        jsonb_build_object('notice', v_notice)
    );

    RETURN jsonb_build_object('ok', TRUE, 'pinned_diwan_notice', v_notice);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_set_pinned_diwan_notice(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_pinned_diwan_notice(TEXT) TO authenticated, service_role;

-- Upgrade get_diwan_messages (same signature -> 0 overloads)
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

REVOKE ALL ON FUNCTION public.get_diwan_messages(TEXT, INTEGER) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_diwan_messages(TEXT, INTEGER) TO anon, authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.toggle_diwan_reaction(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.toggle_diwan_reaction(UUID, TEXT) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 4. FRIENDSHIPS & MUTUAL 1-TO-1 PRIVATE CHATS (ULTRA-FRUGAL)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public._conversation_key_for(p_u1 UUID, p_u2 UUID)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = public, auth
AS $$
    SELECT LEAST(p_u1::text, p_u2::text) || '_' || GREATEST(p_u1::text, p_u2::text);
$$;

REVOKE ALL ON FUNCTION public._conversation_key_for(UUID, UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._conversation_key_for(UUID, UUID) TO service_role;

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

REVOKE ALL ON FUNCTION public._recompute_private_conversation_summary(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._recompute_private_conversation_summary(TEXT) TO service_role;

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

REVOKE ALL ON FUNCTION public.set_private_messages_preference(BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_private_messages_preference(BOOLEAN) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.send_friend_request(
    p_target_code TEXT DEFAULT NULL,
    p_target_user_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_code TEXT := UPPER(BTRIM(COALESCE(p_target_code, '')));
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

    -- Respect blocks in both directions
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
            -- Auto-accept mutual pending request!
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
$$;

REVOKE ALL ON FUNCTION public.send_friend_request(TEXT, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_friend_request(TEXT, UUID) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.list_friends_and_requests() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_friends_and_requests() TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.get_private_conversation_messages(UUID, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_private_conversation_messages(UUID, INTEGER) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.send_private_message(UUID, TEXT, TEXT, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_private_message(UUID, TEXT, TEXT, JSONB) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.mark_private_conversation_read(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_private_conversation_read(UUID) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.report_private_message(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.report_private_message(UUID, TEXT) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 5. OWNER-ONLY AUDIT CONSOLE (PRIVATE CHATS + GUILD CHATS)
-- Strictly guarded by public._is_user_owner(auth.uid()) + full audit logging!
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.owner_list_private_conversations(
    p_query TEXT DEFAULT '',
    p_filter TEXT DEFAULT 'all',
    p_user_id UUID DEFAULT NULL,
    p_limit INTEGER DEFAULT 30,
    p_offset INTEGER DEFAULT 0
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
    v_q TEXT := BTRIM(COALESCE(p_query, ''));
    v_escaped TEXT;
    v_filter TEXT := LOWER(BTRIM(COALESCE(p_filter, 'all')));
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 30), 1), 60);
    v_offset INTEGER := GREATEST(COALESCE(p_offset, 0), 0);
    v_rows JSONB := '[]'::jsonb;
BEGIN
    IF NOT public._is_user_owner(v_uid) THEN
        RAISE EXCEPTION 'Forbidden: owner role required to audit private conversations';
    END IF;

    v_escaped := replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_');

    SELECT COALESCE(jsonb_agg(to_jsonb(r)), '[]'::jsonb)
    INTO v_rows
    FROM (
        SELECT
            pc.conversation_key,
            pc.user_a_id,
            COALESCE(pda.display_name, lba.display_name, 'لاعب') AS user_a_name,
            pda.player_code AS user_a_code,
            pc.user_b_id,
            COALESCE(pdb.display_name, lbb.display_name, 'لاعب') AS user_b_name,
            pdb.player_code AS user_b_code,
            pc.last_message_preview,
            pc.last_message_sender_id,
            pc.last_message_at,
            pc.message_count,
            pc.is_frozen,
            pc.frozen_reason,
            pc.has_active_reports,
            pc.ethics_flag_count,
            (
                SELECT COUNT(*)::integer
                FROM public.private_message_reports pmr
                WHERE pmr.conversation_key = pc.conversation_key
                  AND pmr.status = 'open'
            ) AS open_reports_count
        FROM public.private_conversations pc
        LEFT JOIN LATERAL (
            SELECT pd0.display_name, pd0.player_code
            FROM public.player_directory pd0
            WHERE pd0.user_id = pc.user_a_id
            ORDER BY pd0.last_seen_at DESC NULLS LAST LIMIT 1
        ) pda ON TRUE
        LEFT JOIN public.leaderboard lba ON lba.user_id = pc.user_a_id
        LEFT JOIN LATERAL (
            SELECT pd0.display_name, pd0.player_code
            FROM public.player_directory pd0
            WHERE pd0.user_id = pc.user_b_id
            ORDER BY pd0.last_seen_at DESC NULLS LAST LIMIT 1
        ) pdb ON TRUE
        LEFT JOIN public.leaderboard lbb ON lbb.user_id = pc.user_b_id
        WHERE (p_user_id IS NULL OR pc.user_a_id = p_user_id OR pc.user_b_id = p_user_id)
          AND (
              v_filter = 'all'
              OR (v_filter = 'reported' AND pc.has_active_reports = TRUE)
              OR (v_filter = 'frozen' AND pc.is_frozen = TRUE)
              OR (v_filter = 'flagged' AND pc.ethics_flag_count > 0)
          )
          AND (
              v_q = ''
              OR COALESCE(pda.display_name, lba.display_name, '') ILIKE ('%' || v_escaped || '%') ESCAPE '\'
              OR COALESCE(pda.player_code, '') ILIKE ('%' || v_escaped || '%') ESCAPE '\'
              OR COALESCE(pdb.display_name, lbb.display_name, '') ILIKE ('%' || v_escaped || '%') ESCAPE '\'
              OR COALESCE(pdb.player_code, '') ILIKE ('%' || v_escaped || '%') ESCAPE '\'
              OR COALESCE(pc.last_message_preview, '') ILIKE ('%' || v_escaped || '%') ESCAPE '\'
          )
        ORDER BY pc.has_active_reports DESC, pc.is_frozen DESC, pc.last_message_at DESC
        LIMIT v_limit OFFSET v_offset
    ) r;

    RETURN v_rows;
END;
$$;

REVOKE ALL ON FUNCTION public.owner_list_private_conversations(TEXT, TEXT, UUID, INTEGER, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_list_private_conversations(TEXT, TEXT, UUID, INTEGER, INTEGER) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.owner_inspect_private_conversation(
    p_conversation_key TEXT,
    p_search TEXT DEFAULT '',
    p_limit INTEGER DEFAULT 60,
    p_offset INTEGER DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_key TEXT := BTRIM(COALESCE(p_conversation_key, ''));
    v_q TEXT := BTRIM(COALESCE(p_search, ''));
    v_escaped TEXT;
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 60), 1), 120);
    v_offset INTEGER := GREATEST(COALESCE(p_offset, 0), 0);
    v_conv JSONB;
    v_msgs JSONB := '[]'::jsonb;
    v_reports JSONB := '[]'::jsonb;
BEGIN
    IF NOT public._is_user_owner(v_uid) THEN
        RAISE EXCEPTION 'Forbidden: owner role required to inspect private conversations';
    END IF;

    SELECT jsonb_build_object(
        'conversation_key', pc.conversation_key,
        'user_a_id', pc.user_a_id,
        'user_a_name', COALESCE(pda.display_name, lba.display_name, 'لاعب'),
        'user_a_code', pda.player_code,
        'user_b_id', pc.user_b_id,
        'user_b_name', COALESCE(pdb.display_name, lbb.display_name, 'لاعب'),
        'user_b_code', pdb.player_code,
        'last_message_preview', pc.last_message_preview,
        'last_message_at', pc.last_message_at,
        'message_count', pc.message_count,
        'is_frozen', pc.is_frozen,
        'frozen_reason', pc.frozen_reason,
        'has_active_reports', pc.has_active_reports,
        'ethics_flag_count', pc.ethics_flag_count
    )
    INTO v_conv
    FROM public.private_conversations pc
    LEFT JOIN LATERAL (
        SELECT pd0.display_name, pd0.player_code
        FROM public.player_directory pd0 WHERE pd0.user_id = pc.user_a_id
        ORDER BY pd0.last_seen_at DESC NULLS LAST LIMIT 1
    ) pda ON TRUE
    LEFT JOIN public.leaderboard lba ON lba.user_id = pc.user_a_id
    LEFT JOIN LATERAL (
        SELECT pd0.display_name, pd0.player_code
        FROM public.player_directory pd0 WHERE pd0.user_id = pc.user_b_id
        ORDER BY pd0.last_seen_at DESC NULLS LAST LIMIT 1
    ) pdb ON TRUE
    LEFT JOIN public.leaderboard lbb ON lbb.user_id = pc.user_b_id
    WHERE pc.conversation_key = v_key
    LIMIT 1;

    IF v_conv IS NULL THEN
        RAISE EXCEPTION 'المحادثة غير موجودة';
    END IF;

    v_escaped := replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_');

    SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at ASC), '[]'::jsonb)
    INTO v_msgs
    FROM (
        SELECT
            pm.id,
            pm.sender_id,
            pm.receiver_id,
            pm.message_kind,
            pm.content,
            pm.metadata,
            pm.is_read,
            pm.is_deleted_by_admin,
            pm.is_reported,
            pm.expires_at,
            pm.preserved_until,
            pm.created_at
        FROM public.private_messages pm
        WHERE pm.conversation_key = v_key
          AND (pm.expires_at > NOW() OR (pm.preserved_until IS NOT NULL AND pm.preserved_until > NOW()))
          AND (
              v_q = ''
              OR pm.content ILIKE ('%' || v_escaped || '%') ESCAPE '\'
          )
        ORDER BY pm.created_at DESC
        LIMIT v_limit OFFSET v_offset
    ) m;

    SELECT COALESCE(jsonb_agg(to_jsonb(rep) ORDER BY rep.created_at DESC), '[]'::jsonb)
    INTO v_reports
    FROM (
        SELECT
            pmr.id,
            pmr.message_id,
            pmr.reporter_id,
            pmr.reported_user_id,
            pmr.reason,
            pmr.status,
            pmr.created_at
        FROM public.private_message_reports pmr
        WHERE pmr.conversation_key = v_key
        ORDER BY pmr.created_at DESC
        LIMIT 30
    ) rep;

    -- Log every inspection automatically in admin_audit_logs (on first page)
    IF v_offset = 0 THEN
        PERFORM public._write_admin_audit_log(
            'inspect_private_conversation',
            'private_conversation',
            v_key,
            'فحص رقابي لمحادثة خاصة من المالك',
            jsonb_build_object(
                'user_a_id', v_conv->>'user_a_id',
                'user_b_id', v_conv->>'user_b_id',
                'search', v_q
            )
        );
    END IF;

    RETURN jsonb_build_object(
        'conversation', v_conv,
        'messages', v_msgs,
        'reports', v_reports
    );
END;
$$;

REVOKE ALL ON FUNCTION public.owner_inspect_private_conversation(TEXT, TEXT, INTEGER, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_inspect_private_conversation(TEXT, TEXT, INTEGER, INTEGER) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.owner_moderate_private_conversation(
    p_action TEXT,
    p_conversation_key TEXT,
    p_message_id UUID DEFAULT NULL,
    p_target_user_id UUID DEFAULT NULL,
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
    v_act TEXT := LOWER(BTRIM(COALESCE(p_action, '')));
    v_key TEXT := BTRIM(COALESCE(p_conversation_key, ''));
    v_reason TEXT := LEFT(COALESCE(NULLIF(BTRIM(p_reason), ''), 'إجراء رقابي من المالك'), 180);
    v_code TEXT := NULL;
BEGIN
    IF NOT public._is_user_owner(v_uid) THEN
        RAISE EXCEPTION 'Forbidden: owner role required to moderate private conversations';
    END IF;

    IF v_act = 'delete_message' THEN
        IF p_message_id IS NULL THEN
            RAISE EXCEPTION 'معرّف الرسالة مطلوب للحذف';
        END IF;

        UPDATE public.private_messages pm
        SET is_deleted_by_admin = TRUE,
            content = '[تم حذف الرسالة من الإدارة]'
        WHERE pm.id = p_message_id
          AND pm.conversation_key = v_key;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'الرسالة غير موجودة في هذه المحادثة';
        END IF;

        -- Immediately recalculate last_message_preview & count so ZERO trace of deleted text remains!
        PERFORM public._recompute_private_conversation_summary(v_key);

    ELSIF v_act = 'freeze_thread' THEN
        UPDATE public.private_conversations pc
        SET is_frozen = TRUE,
            frozen_reason = v_reason,
            frozen_by = v_uid,
            updated_at = NOW()
        WHERE pc.conversation_key = v_key;

    ELSIF v_act = 'unfreeze_thread' THEN
        UPDATE public.private_conversations pc
        SET is_frozen = FALSE,
            frozen_reason = '',
            frozen_by = NULL,
            updated_at = NOW()
        WHERE pc.conversation_key = v_key;

    ELSIF v_act = 'deny_user_private_chat' THEN
        IF p_target_user_id IS NULL THEN
            RAISE EXCEPTION 'معرّف اللاعب مطلوب';
        END IF;
        IF public._is_user_admin(p_target_user_id) THEN
            RAISE EXCEPTION 'لا يمكن تقييد حساب مشرف';
        END IF;

        SELECT pd.player_code INTO v_code
        FROM public.player_directory pd WHERE pd.user_id = p_target_user_id
        ORDER BY pd.last_seen_at DESC NULLS LAST LIMIT 1;

        INSERT INTO public.player_permissions (user_id, player_code, feature_overrides, updated_by, updated_at)
        VALUES (p_target_user_id, v_code, '{"private_chat": false}'::jsonb, v_uid, NOW())
        ON CONFLICT (user_id) DO UPDATE
        SET feature_overrides = COALESCE(public.player_permissions.feature_overrides, '{}'::jsonb) || '{"private_chat": false}'::jsonb,
            updated_by = v_uid,
            updated_at = NOW();

    ELSIF v_act = 'resolve_reports' THEN
        UPDATE public.private_message_reports pmr
        SET status = 'reviewed'
        WHERE pmr.conversation_key = v_key
          AND pmr.status = 'open';

        PERFORM public._recompute_private_conversation_summary(v_key);
    ELSE
        RAISE EXCEPTION 'إجراء رقابي غير مدعوم: %', v_act;
    END IF;

    PERFORM public._write_admin_audit_log(
        'owner_moderate_private_chat_' || v_act,
        'private_conversation',
        v_key,
        v_reason,
        jsonb_build_object(
            'action', v_act,
            'message_id', p_message_id,
            'target_user_id', p_target_user_id
        )
    );

    RETURN jsonb_build_object('ok', TRUE, 'action', v_act, 'conversation_key', v_key);
END;
$$;

REVOKE ALL ON FUNCTION public.owner_moderate_private_conversation(TEXT, TEXT, UUID, UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_moderate_private_conversation(TEXT, TEXT, UUID, UUID, TEXT) TO authenticated, service_role;

-- Owner-only Guild/Tribe Chats Audit Console RPCs
CREATE OR REPLACE FUNCTION public.owner_list_guild_chats(
    p_query TEXT DEFAULT '',
    p_limit INTEGER DEFAULT 30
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
    v_q TEXT := BTRIM(COALESCE(p_query, ''));
    v_escaped TEXT;
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 30), 1), 60);
    v_rows JSONB := '[]'::jsonb;
BEGIN
    IF NOT public._is_user_owner(v_uid) THEN
        RAISE EXCEPTION 'Forbidden: owner role required to audit guild chats';
    END IF;

    v_escaped := replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_');

    SELECT COALESCE(jsonb_agg(to_jsonb(gt) ORDER BY gt.last_message_at DESC NULLS LAST, gt.members_count DESC), '[]'::jsonb)
    INTO v_rows
    FROM (
        SELECT
            g.id AS guild_id,
            g.name AS guild_name,
            g.banner_icon,
            (SELECT COUNT(*)::integer FROM public.guild_members gm WHERE gm.guild_id = g.id) AS members_count,
            COALESCE(stats.msg_count_24h, 0) AS messages_24h,
            COALESCE(stats.last_preview, '') AS last_message_preview,
            stats.last_at AS last_message_at
        FROM public.guilds g
        LEFT JOIN LATERAL (
            SELECT
                COUNT(*)::integer AS msg_count_24h,
                MAX(cm.created_at) AS last_at,
                (ARRAY_AGG(LEFT(cm.display_name || ': ' || cm.content, 80) ORDER BY cm.created_at DESC))[1] AS last_preview
            FROM public.chat_messages cm
            WHERE cm.channel = ('guild_' || g.id::text)
              AND cm.created_at >= NOW() - INTERVAL '24 hours'
        ) stats ON TRUE
        WHERE v_q = ''
           OR g.name ILIKE ('%' || v_escaped || '%') ESCAPE '\'
        ORDER BY stats.last_at DESC NULLS LAST, g.weekly_score DESC
        LIMIT v_limit
    ) gt;

    RETURN v_rows;
END;
$$;

REVOKE ALL ON FUNCTION public.owner_list_guild_chats(TEXT, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_list_guild_chats(TEXT, INTEGER) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.owner_inspect_guild_chat(
    p_guild_id UUID,
    p_limit INTEGER DEFAULT 60
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 60), 1), 100);
    v_guild JSONB;
    v_msgs JSONB := '[]'::jsonb;
BEGIN
    IF NOT public._is_user_owner(v_uid) THEN
        RAISE EXCEPTION 'Forbidden: owner role required to inspect guild chats';
    END IF;

    SELECT jsonb_build_object(
        'id', g.id,
        'name', g.name,
        'description', g.description,
        'leader_id', g.leader_id,
        'members_count', (SELECT COUNT(*)::integer FROM public.guild_members gm WHERE gm.guild_id = g.id)
    )
    INTO v_guild
    FROM public.guilds g
    WHERE g.id = p_guild_id
    LIMIT 1;

    IF v_guild IS NULL THEN
        RAISE EXCEPTION 'الكتيبة غير موجودة';
    END IF;

    SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.created_at ASC), '[]'::jsonb)
    INTO v_msgs
    FROM (
        SELECT
            cm.id, cm.user_id, cm.player_code, cm.display_name, cm.user_rank,
            cm.content, cm.message_kind, cm.reply_preview, cm.reactions_summary, cm.created_at
        FROM public.chat_messages cm
        WHERE cm.channel = ('guild_' || p_guild_id::text)
          AND cm.created_at >= NOW() - INTERVAL '24 hours'
        ORDER BY cm.created_at DESC
        LIMIT v_limit
    ) m;

    PERFORM public._write_admin_audit_log(
        'inspect_guild_chat',
        'guild_chat',
        p_guild_id::text,
        'فحص رقابي لديوان الكتيبة من المالك',
        jsonb_build_object('guild_name', v_guild->>'name')
    );

    RETURN jsonb_build_object('guild', v_guild, 'messages', v_msgs);
END;
$$;

REVOKE ALL ON FUNCTION public.owner_inspect_guild_chat(UUID, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_inspect_guild_chat(UUID, INTEGER) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 6. SECURITY HARDENING OF LEGACY DIWAN RPCs (PREVENT GUILD CHANNEL SPOOFING)
-- ----------------------------------------------------------------------------

-- Harden admin_list_diwan_moderation_queue (same signature -> 0 overloads):
-- Keep recent_messages scoped to global Diwan (guild chats are strictly Owner-only!)
CREATE OR REPLACE FUNCTION public.admin_list_diwan_moderation_queue(
    p_limit INTEGER DEFAULT 50
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_limit INTEGER := LEAST(GREATEST(COALESCE(p_limit, 50), 1), 100);
    v_is_owner BOOLEAN := public._is_user_owner(auth.uid());
    v_reports JSONB := '[]'::jsonb;
    v_muted JSONB := '[]'::jsonb;
    v_recent JSONB := '[]'::jsonb;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.latest_reported_at DESC), '[]'::jsonb)
    INTO v_reports
    FROM (
        SELECT
            dr.message_id,
            cm.user_id AS sender_id,
            cm.display_name AS sender_name,
            cm.player_code AS sender_code,
            cm.content,
            cm.channel,
            cm.created_at AS message_created_at,
            COUNT(dr.id)::integer AS reports_count,
            MAX(dr.created_at) AS latest_reported_at,
            (ARRAY_AGG(dr.reason ORDER BY dr.created_at DESC))[1] AS latest_reason
        FROM public.diwan_reports dr
        JOIN public.chat_messages cm ON cm.id = dr.message_id
        WHERE cm.channel = 'global' OR v_is_owner
        GROUP BY
            dr.message_id, cm.user_id, cm.display_name, cm.player_code,
            cm.content, cm.channel, cm.created_at
        ORDER BY MAX(dr.created_at) DESC
        LIMIT v_limit
    ) r;

    SELECT COALESCE(jsonb_agg(to_jsonb(m) ORDER BY m.muted_until DESC), '[]'::jsonb)
    INTO v_muted
    FROM (
        SELECT
            dm.user_id,
            COALESCE(pd.display_name, 'لاعب') AS display_name,
            pd.player_code,
            dm.muted_until,
            COALESCE(dm.reason, '') AS reason,
            dm.updated_at
        FROM public.diwan_moderation dm
        LEFT JOIN LATERAL (
            SELECT pd0.display_name, pd0.player_code
            FROM public.player_directory pd0
            WHERE pd0.user_id = dm.user_id
            ORDER BY pd0.last_seen_at DESC NULLS LAST
            LIMIT 1
        ) pd ON TRUE
        WHERE dm.muted_until IS NOT NULL
          AND dm.muted_until > NOW()
        ORDER BY dm.muted_until DESC
        LIMIT v_limit
    ) m;

    SELECT COALESCE(jsonb_agg(to_jsonb(cm_row) ORDER BY cm_row.created_at DESC), '[]'::jsonb)
    INTO v_recent
    FROM (
        SELECT
            cm.id,
            cm.user_id,
            cm.player_code,
            cm.display_name,
            cm.user_rank,
            cm.content,
            cm.channel,
            cm.message_kind,
            cm.created_at
        FROM public.chat_messages cm
        WHERE cm.channel = 'global'
          AND cm.created_at >= NOW() - INTERVAL '24 hours'
        ORDER BY cm.created_at DESC
        LIMIT 25
    ) cm_row;

    RETURN jsonb_build_object(
        'reports', v_reports,
        'muted_users', v_muted,
        'recent_messages', v_recent
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_diwan_moderation_queue(INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_diwan_moderation_queue(INTEGER) TO authenticated, service_role;

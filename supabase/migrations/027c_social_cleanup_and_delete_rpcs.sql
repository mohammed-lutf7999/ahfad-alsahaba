-- ============================================================================
-- Migration 027c: Social Cleanup, Block, Friend Response, Diwan v2 Sender
--                 & Google Play Account Social Data Deletion RPCs
-- 8 RPCs separated cleanly for 1-click execution in Supabase SQL Editor
-- (Zero Overloads | #variable_conflict use_column | SET search_path = public, auth)
-- ============================================================================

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

REVOKE ALL ON FUNCTION public.toggle_user_block(UUID, BOOLEAN, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.toggle_user_block(UUID, BOOLEAN, TEXT) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.send_diwan_message_v2(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_diwan_message_v2(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, UUID, UUID) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.send_diwan_message(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_diwan_message(TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.respond_friend_request(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(UUID, TEXT) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.cleanup_expired_private_messages(
    p_force BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_last_run TIMESTAMPTZ;
    v_affected_keys TEXT[];
    v_deleted_msgs INTEGER := 0;
    v_deleted_convs INTEGER := 0;
    v_k TEXT;
BEGIN
    SELECT cfg.last_private_cleanup_at
    INTO v_last_run
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;

    IF NOT COALESCE(p_force, FALSE)
       AND v_last_run IS NOT NULL
       AND v_last_run > NOW() - INTERVAL '6 hours' THEN
        RETURN jsonb_build_object('ok', TRUE, 'skipped', TRUE, 'deleted_messages', 0, 'deleted_conversations', 0);
    END IF;

    WITH deleted AS (
        DELETE FROM public.private_messages pm
        WHERE pm.expires_at <= NOW()
          AND (pm.preserved_until IS NULL OR pm.preserved_until <= NOW())
        RETURNING pm.conversation_key
    )
    SELECT COUNT(*)::integer, ARRAY_AGG(DISTINCT d.conversation_key)
    INTO v_deleted_msgs, v_affected_keys
    FROM deleted d;

    IF v_affected_keys IS NOT NULL THEN
        FOREACH v_k IN ARRAY v_affected_keys LOOP
            PERFORM public._recompute_private_conversation_summary(v_k);
        END LOOP;
    END IF;

    DELETE FROM public.private_conversations pc
    WHERE pc.is_frozen = FALSE
      AND pc.has_active_reports = FALSE
      AND NOT EXISTS (
          SELECT 1
          FROM public.private_messages pm
          WHERE pm.conversation_key = pc.conversation_key
      );
    GET DIAGNOSTICS v_deleted_convs = ROW_COUNT;

    UPDATE public.app_release_config cfg
    SET last_private_cleanup_at = NOW()
    WHERE cfg.platform = 'android';

    RETURN jsonb_build_object(
        'ok', TRUE,
        'skipped', FALSE,
        'deleted_messages', v_deleted_msgs,
        'deleted_conversations', v_deleted_convs
    );
END;
$$;

REVOKE ALL ON FUNCTION public.cleanup_expired_private_messages(BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleanup_expired_private_messages(BOOLEAN) TO service_role;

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

REVOKE ALL ON FUNCTION public.list_my_private_conversations(INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_my_private_conversations(INTEGER) TO authenticated, service_role;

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

REVOKE ALL ON FUNCTION public.delete_own_social_data() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_own_social_data() TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.admin_cleanup_stale_resources(
    p_action TEXT,
    p_older_than_days INTEGER DEFAULT 30
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_action TEXT := LOWER(BTRIM(COALESCE(p_action, '')));
    v_days INTEGER := LEAST(GREATEST(COALESCE(p_older_than_days, 30), 7), 365);
    v_deleted INTEGER := 0;
    v_cleanup_res JSONB;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_action = 'finished_matches' THEN
        DELETE FROM public.matches m
        WHERE m.status IN ('finished', 'cancelled')
          AND m.created_at < NOW() - make_interval(days => v_days)
          AND NOT EXISTS (
              SELECT 1 FROM public.ghost_recordings gr WHERE gr.source_match_id = m.id
          );
        GET DIAGNOSTICS v_deleted = ROW_COUNT;

    ELSIF v_action = 'expired_receipts' THEN
        DELETE FROM public.user_announcement_receipts rec
        USING public.admin_announcements ann
        WHERE rec.announcement_id = ann.id
          AND (
              (ann.expires_at IS NOT NULL AND ann.expires_at < NOW() - INTERVAL '7 days')
              OR (ann.is_active = FALSE AND ann.updated_at < NOW() - make_interval(days => v_days))
          );
        GET DIAGNOSTICS v_deleted = ROW_COUNT;

    ELSIF v_action = 'expired_live_sessions' THEN
        DELETE FROM public.live_quiz_sessions s
        WHERE s.status = 'finished'
           OR s.expires_at < NOW();
        GET DIAGNOSTICS v_deleted = ROW_COUNT;

    ELSIF v_action = 'old_chat_messages' THEN
        DELETE FROM public.chat_messages cm
        WHERE cm.created_at < NOW() - INTERVAL '24 hours';
        GET DIAGNOSTICS v_deleted = ROW_COUNT;

    ELSIF v_action = 'expired_private_messages' THEN
        v_cleanup_res := public.cleanup_expired_private_messages(TRUE);
        v_deleted := COALESCE((v_cleanup_res->>'deleted_messages')::integer, 0);

    ELSIF v_action = 'reset_guild_week' THEN
        UPDATE public.guilds g SET weekly_score = 0;
        UPDATE public.guild_members gm SET weekly_contribution = 0;
        GET DIAGNOSTICS v_deleted = ROW_COUNT;

    ELSIF v_action = 'old_audit_logs' THEN
        DELETE FROM public.admin_audit_logs al
        WHERE al.created_at < NOW() - make_interval(days => GREATEST(v_days, 90));
        GET DIAGNOSTICS v_deleted = ROW_COUNT;

    ELSE
        RAISE EXCEPTION 'Unsupported cleanup action: %', v_action;
    END IF;

    PERFORM public._write_admin_audit_log(
        'cleanup_stale_resources',
        'system_resources',
        v_action,
        'تنظيف دوري لمساحة قاعدة البيانات (' || v_days::text || ' يوماً)',
        jsonb_build_object('action', v_action, 'older_than_days', v_days, 'deleted_count', v_deleted)
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'action', v_action,
        'deleted_count', v_deleted,
        'db_size_bytes', pg_database_size(current_database())
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_cleanup_stale_resources(TEXT, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_cleanup_stale_resources(TEXT, INTEGER) TO authenticated, service_role;

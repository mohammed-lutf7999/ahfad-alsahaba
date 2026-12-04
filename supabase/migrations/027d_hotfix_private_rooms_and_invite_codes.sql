-- ============================================================================
-- Migration 027d: Hotfix Private Rooms Cancellation & Invite Code Normalization
-- Target: Live Supabase (khatzzpqxaiwuoodgcst) — 100% Additive-Only & Idempotent
-- Fixes:
--   1. matches_status_check: allow 'cancelled' so cancel_private_room never throws 23514.
--   2. Clean up stale expired private waiting rooms stuck in 'waiting'.
--   3. Harden cancel_private_room with auth.uid() guard and immediate expires_at closure.
--   4. Normalize Arabic-Indic (٠-٩) / Persian (۰-۹) digits, dashes, and whitespace in
--      join_private_room, join_live_quiz_session, and send_friend_request (0 Overloads).
-- ============================================================================

-- 1) Expand matches_status_check additively to include 'cancelled'
ALTER TABLE public.matches
  DROP CONSTRAINT IF EXISTS matches_status_check;

ALTER TABLE public.matches
  ADD CONSTRAINT matches_status_check
  CHECK (
    status = ANY (
      ARRAY['waiting'::text, 'matched'::text, 'ready'::text, 'playing'::text, 'finished'::text, 'cancelled'::text]
    )
  );

-- Clean up any previously stuck expired private waiting rooms
UPDATE public.matches AS m
SET status = 'cancelled'
WHERE m.is_private = TRUE
  AND m.status = 'waiting'
  AND m.expires_at IS NOT NULL
  AND m.expires_at < NOW();

-- 2) Harden cancel_private_room (exact existing signature: uuid, uuid -> boolean)
CREATE OR REPLACE FUNCTION public.cancel_private_room(
    p_match_id uuid,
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

    UPDATE public.matches AS m
    SET status = 'cancelled',
        expires_at = LEAST(COALESCE(m.expires_at, NOW()), NOW())
    WHERE m.id = p_match_id
      AND (m.player1_id = p_user_id OR m.player2_id = p_user_id)
      AND m.status = 'waiting';

    RETURN FOUND;
END;
$function$;

REVOKE ALL ON FUNCTION public.cancel_private_room(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_private_room(uuid, uuid) TO authenticated, service_role;

-- 3) Normalize Arabic/Persian digits, dashes & spaces in join_private_room (exact signature: varchar, uuid)
CREATE OR REPLACE FUNCTION public.join_private_room(
    p_room_code character varying,
    p_guest_id uuid
)
RETURNS TABLE(match_id uuid, host_id uuid, seed bigint, question_ids text[])
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
#variable_conflict use_column
DECLARE
    v_match RECORD;
    v_clean_code TEXT;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_guest_id THEN
        RAISE EXCEPTION 'Unauthorized';
    END IF;

    PERFORM public._assert_player_allowed(p_guest_id, 'private_room');

    v_clean_code := REGEXP_REPLACE(
        TRANSLATE(
            COALESCE(p_room_code::text, ''),
            '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹',
            '01234567890123456789'
        ),
        '[^0-9]',
        '',
        'g'
    );

    IF LENGTH(v_clean_code) <> 6 THEN
        RAISE EXCEPTION 'يرجى إدخال رمز الغرفة كاملاً (6 أرقام)';
    END IF;

    SELECT m.id, m.player1_id, m.seed, m.question_ids, m.player2_id
    INTO v_match
    FROM public.matches AS m
    WHERE m.room_code = v_clean_code
      AND m.status = 'waiting'
      AND m.is_private = TRUE
      AND m.expires_at > NOW()
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'الغرفة غير موجودة أو انتهت مهلتها الزمنية';
    END IF;

    IF v_match.player1_id = p_guest_id THEN
        RAISE EXCEPTION 'لا يمكنك الانضمام لغرفة أنشأتها أنت بنفسك';
    END IF;

    IF v_match.player2_id IS NOT NULL THEN
        RAISE EXCEPTION 'الغرفة مكتملة بالفعل';
    END IF;

    UPDATE public.matches AS m
    SET player2_id = p_guest_id, status = 'matched'
    WHERE m.id = v_match.id;

    INSERT INTO public.match_participants (match_id, user_id, is_ready, current_score)
    VALUES (v_match.id, p_guest_id, TRUE, 0)
    ON CONFLICT (match_id, user_id) DO UPDATE
    SET is_ready = TRUE;

    RETURN QUERY SELECT v_match.id, v_match.player1_id, v_match.seed, v_match.question_ids;
END;
$function$;

REVOKE ALL ON FUNCTION public.join_private_room(character varying, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.join_private_room(character varying, uuid) TO authenticated, service_role;

-- 4) Normalize Arabic/Persian digits & spaces in join_live_quiz_session (exact signature: text, text, integer)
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

REVOKE ALL ON FUNCTION public.join_live_quiz_session(text, text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.join_live_quiz_session(text, text, integer) TO authenticated, service_role;

-- 5) Normalize Arabic/Persian digits & whitespace in send_friend_request (exact signature: text, uuid)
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

REVOKE ALL ON FUNCTION public.send_friend_request(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_friend_request(text, uuid) TO authenticated, service_role;

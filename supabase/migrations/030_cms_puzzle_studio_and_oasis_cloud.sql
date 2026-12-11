-- ============================================================================
-- Migration 030: CMS Puzzle Studio, Cloud Oasis & Atlas Categories, and Dossier
-- Release Target: v1.5.2+31 (Plan 24 — M48..M50, 100% Additive & Safe)
-- ============================================================================
-- Guarantees:
--   1. Seeds `puzzle_oasis` and `campaign_ch1..ch10` into `public.quiz_categories`
--      idempotently (`ON CONFLICT (id) DO UPDATE`) without clobbering existing
--      pack versions, level overrides, or visibility switches.
--   2. Backward-compatibility shield for `v1.3.1–v1.5.1` (`v1.4.2+28` live):
--      `get_cms_bundle` & `get_cms_bundle_v2` exclude `puzzle_oasis` from legacy
--      `quiz_categories` / `quiz_questions` arrays (preventing `puzzle_oasis`
--      from appearing as a tile in `CategoriesScreen` or triggering `RangeError`
--      on `0`-option puzzles), while `get_cms_bundle_v2` exposes additive
--      `oasis_category` & `oasis_questions` fields for `v1.5.2+31` clients.
--   3. Extends `admin_get_player_detail` (`0` overloads) with `oasis_summary`
--      from `public.puzzle_oasis_progress`.
--   4. Extends `admin_upsert_player_permissions_v2` (`0` overloads) `v_allowed_keys`
--      with `'puzzle_oasis'` and `'multi_mode_puzzles'` (`26/26` Sovereign flags).
--   5. Zero destructive DDL, zero `app_release_config.latest_version_code` bump.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Seed `puzzle_oasis` & `campaign_ch1..ch10` into `public.quiz_categories`
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    v_new_cms BIGINT;
BEGIN
    v_new_cms := public._bump_cms_version('android', NULL);

    INSERT INTO public.quiz_categories (
        id, name, description, icon_name, color_hex,
        total_levels, questions_per_level, level_draw_mode,
        sort_order, is_visible, is_locked, availability_status,
        cms_revision, updated_at
    )
    VALUES
        (
            'puzzle_oasis',
            'واحة الألغاز والمعرفة',
            'ألغاز تفاعلية متنوعة في شتى المجالات المعرفية والإسلامية واللغوية',
            'auto_awesome_rounded',
            '#D97706',
            18, 4, 'fixed',
            400, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch1',
            'أطلس الفتوحات (1): فجر النبوة والحجاز',
            'من بعثة النبي ﷺ في مكة إلى بدر وأحد وفتح مكة وتبوك',
            'mosque_rounded',
            '#D97706',
            10, 6, 'fixed',
            501, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch2',
            'أطلس الفتوحات (2): فتوح الشام واليرموك',
            'من مؤتة وأجنادين إلى دمشق وحمص واليرموك وبيت المقدس',
            'military_tech_rounded',
            '#0D9488',
            10, 6, 'fixed',
            502, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch3',
            'أطلس الفتوحات (3): مصر والمغرب العربي',
            'من العريش والفسطاط والإسكندرية إلى القيروان وطنجة والمحيط',
            'military_tech_rounded',
            '#0284C7',
            10, 6, 'fixed',
            503, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch4',
            'أطلس الفتوحات (4): الأندلس والفردوس المشرق',
            'من جبل طارق ووادي لكة إلى قرطبة والزهراء وحواضر الأندلس',
            'mosque_rounded',
            '#15803D',
            10, 6, 'fixed',
            504, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch5',
            'أطلس الفتوحات (5): العراق وفارس وفجر المدائن',
            'من المذار والولجة والبويب إلى القادسية والمدائن ونهاوند',
            'military_tech_rounded',
            '#D97706',
            10, 6, 'fixed',
            505, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch6',
            'أطلس الفتوحات (6): ما وراء النهر وطريق الحرير',
            'من خراسان وبيكند وبخارى إلى سمرقند وفرغانة ومنارة البخاري',
            'mosque_rounded',
            '#0891B2',
            10, 6, 'fixed',
            506, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch7',
            'أطلس الفتوحات (7): بلاد السند ومشارق الهند',
            'من بحر العرب والديبل ونهر مهران إلى الملتان مدينة الذهب',
            'military_tech_rounded',
            '#EA580C',
            10, 6, 'fixed',
            507, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch8',
            'أطلس الفتوحات (8): بغداد وحواضر العلوم',
            'من المدينة المدورة وبيت الحكمة إلى الخوارزمي وابن الهيثم والجزري',
            'menu_book_rounded',
            '#6366F1',
            10, 6, 'fixed',
            508, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch9',
            'أطلس الفتوحات (9): حطين وعين جالوت وتحرير القدس',
            'من توحيد الجبهة في عهد زنكي وصلاح الدين إلى حطين والقدس وعين جالوت',
            'shield_rounded',
            '#16A34A',
            10, 6, 'fixed',
            509, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        ),
        (
            'campaign_ch10',
            'أطلس الفتوحات (10): فتح القسطنطينية وبشارة البوسفور',
            'من حصار الصحابة وأبي أيوب الأنصاري إلى السلطان محمد الفاتح 857 هـ',
            'military_tech_rounded',
            '#E11D48',
            10, 6, 'fixed',
            510, TRUE, FALSE, 'open',
            v_new_cms, NOW()
        )
    ON CONFLICT (id) DO UPDATE
    SET name = EXCLUDED.name,
        description = CASE
            WHEN BTRIM(COALESCE(public.quiz_categories.description, '')) = ''
                THEN EXCLUDED.description
            ELSE public.quiz_categories.description
        END,
        icon_name = EXCLUDED.icon_name,
        color_hex = EXCLUDED.color_hex,
        total_levels = GREATEST(public.quiz_categories.total_levels, EXCLUDED.total_levels),
        sort_order = EXCLUDED.sort_order,
        cms_revision = v_new_cms,
        updated_at = NOW();
END;
$$;

-- ----------------------------------------------------------------------------
-- 2a. Legacy `get_cms_bundle` (0 Overloads, isolates `puzzle_oasis` from old UI)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_cms_bundle(
    p_client_cms_version BIGINT DEFAULT 0,
    p_owned_item_ids TEXT[] DEFAULT ARRAY[]::TEXT[]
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
    v_cms_version BIGINT := 1;
    v_client_ver BIGINT := GREATEST(0, COALESCE(p_client_cms_version, 0));
    v_is_incremental BOOLEAN := FALSE;
    v_owned TEXT[] := COALESCE(p_owned_item_ids, ARRAY[]::TEXT[]);
    v_store_items JSONB := '[]'::jsonb;
    v_lib_sections JSONB := '[]'::jsonb;
    v_lib_items JSONB := '[]'::jsonb;
    v_quiz_cats JSONB := '[]'::jsonb;
    v_quiz_questions JSONB := '[]'::jsonb;
BEGIN
    SELECT COALESCE(cfg.cms_version, 1)
    INTO v_cms_version
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;
    v_cms_version := COALESCE(v_cms_version, 1);

    IF v_client_ver > 0 AND v_client_ver >= v_cms_version THEN
        RETURN jsonb_build_object(
            'changed', FALSE,
            'cms_version', v_cms_version,
            'server_time', NOW()
        );
    END IF;

    v_is_incremental := (v_client_ver > 0);

    SELECT COALESCE(jsonb_agg(to_jsonb(s) ORDER BY s.category, s.sort_order, s.min_level, s.id), '[]'::jsonb)
    INTO v_store_items
    FROM public.store_items s
    WHERE (
        v_is_incremental
        AND s.cms_revision > v_client_ver
    ) OR (
        NOT v_is_incremental
        AND (
            s.is_visible = TRUE
            OR s.id = ANY(v_owned)
            OR (
                v_uid IS NOT NULL
                AND EXISTS (
                    SELECT 1 FROM public.user_inventory ui
                    WHERE ui.user_id = v_uid AND ui.item_id = s.id
                )
            )
        )
    );

    SELECT COALESCE(jsonb_agg(to_jsonb(ls) ORDER BY ls.sort_order, ls.id), '[]'::jsonb)
    INTO v_lib_sections
    FROM public.library_sections ls
    WHERE (v_is_incremental AND ls.cms_revision > v_client_ver)
       OR (NOT v_is_incremental AND ls.is_visible = TRUE);

    SELECT COALESCE(jsonb_agg(to_jsonb(li) ORDER BY li.section_id, li.sort_order, li.id), '[]'::jsonb)
    INTO v_lib_items
    FROM public.library_items li
    WHERE (v_is_incremental AND li.cms_revision > v_client_ver)
       OR (NOT v_is_incremental AND li.is_visible = TRUE);

    SELECT COALESCE(jsonb_agg(to_jsonb(qc) ORDER BY qc.sort_order, qc.id), '[]'::jsonb)
    INTO v_quiz_cats
    FROM public.quiz_categories qc
    WHERE qc.id <> 'puzzle_oasis'
      AND (
          (v_is_incremental AND qc.cms_revision > v_client_ver)
          OR (NOT v_is_incremental AND qc.is_visible = TRUE)
      );

    SELECT COALESCE(jsonb_agg(to_jsonb(qq) ORDER BY qq.category_id, qq.level_number, qq.sort_order, qq.id), '[]'::jsonb)
    INTO v_quiz_questions
    FROM public.quiz_questions qq
    WHERE qq.category_id <> 'puzzle_oasis'
      AND (
          (v_is_incremental AND qq.cms_revision > v_client_ver)
          OR (NOT v_is_incremental AND qq.is_visible = TRUE)
      );

    RETURN jsonb_build_object(
        'changed', TRUE,
        'incremental', v_is_incremental,
        'cms_version', v_cms_version,
        'server_time', NOW(),
        'store_items', v_store_items,
        'library_sections', v_lib_sections,
        'library_items', v_lib_items,
        'quiz_categories', v_quiz_cats,
        'quiz_questions', v_quiz_questions
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_cms_bundle(BIGINT, TEXT[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_cms_bundle(BIGINT, TEXT[]) TO anon, authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 2b. `get_cms_bundle_v2` (0 Overloads, additive `oasis_category` & `oasis_questions`)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_cms_bundle_v2(
    p_client_cms_version BIGINT DEFAULT 0,
    p_owned_item_ids TEXT[] DEFAULT ARRAY[]::TEXT[]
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
    v_cms_version BIGINT := 1;
    v_lib_full_resync_ver BIGINT := 0;
    v_client_ver BIGINT := GREATEST(0, COALESCE(p_client_cms_version, 0));
    v_is_incremental BOOLEAN := FALSE;
    v_owned TEXT[] := COALESCE(p_owned_item_ids, ARRAY[]::TEXT[]);
    v_store_items JSONB := '[]'::jsonb;
    v_lib_sections JSONB := '[]'::jsonb;
    v_lib_items JSONB := '[]'::jsonb;
    v_deleted_lib_ids JSONB := '[]'::jsonb;
    v_quiz_cats JSONB := '[]'::jsonb;
    v_quiz_questions JSONB := '[]'::jsonb;
    v_oasis_cat JSONB := NULL;
    v_oasis_questions JSONB := '[]'::jsonb;
BEGIN
    SELECT
        COALESCE(cfg.cms_version, 1),
        COALESCE(cfg.library_full_resync_cms_version, 0)
    INTO v_cms_version, v_lib_full_resync_ver
    FROM public.app_release_config cfg
    WHERE cfg.platform = 'android'
    LIMIT 1;
    v_cms_version := COALESCE(v_cms_version, 1);
    v_lib_full_resync_ver := COALESCE(v_lib_full_resync_ver, 0);

    IF v_client_ver > 0 AND v_client_ver >= v_cms_version THEN
        RETURN jsonb_build_object(
            'changed', FALSE,
            'cms_version', v_cms_version,
            'server_time', NOW()
        );
    END IF;

    v_is_incremental := (v_client_ver > 0 AND v_client_ver >= v_lib_full_resync_ver);

    SELECT COALESCE(jsonb_agg(to_jsonb(s) ORDER BY s.category, s.sort_order, s.min_level, s.id), '[]'::jsonb)
    INTO v_store_items
    FROM public.store_items s
    WHERE (
        v_is_incremental
        AND s.cms_revision > v_client_ver
    ) OR (
        NOT v_is_incremental
        AND (
            s.is_visible = TRUE
            OR s.id = ANY(v_owned)
            OR (
                v_uid IS NOT NULL
                AND EXISTS (
                    SELECT 1 FROM public.user_inventory ui
                    WHERE ui.user_id = v_uid AND ui.item_id = s.id
                )
            )
        )
    );

    SELECT COALESCE(jsonb_agg(to_jsonb(ls) ORDER BY ls.sort_order, ls.id), '[]'::jsonb)
    INTO v_lib_sections
    FROM public.library_sections ls
    WHERE (NOT v_is_incremental)
       OR (v_is_incremental AND ls.cms_revision > v_client_ver);

    IF v_is_incremental THEN
        SELECT COALESCE(jsonb_agg(t.id ORDER BY t.id), '[]'::jsonb)
        INTO v_deleted_lib_ids
        FROM public.library_item_tombstones t
        WHERE t.cms_revision > v_client_ver
          AND NOT EXISTS (
              SELECT 1 FROM public.library_items li2 WHERE li2.id = t.id
          );

        SELECT COALESCE(
            jsonb_agg(combined.row_json ORDER BY combined.section_id, combined.sort_order, combined.id),
            '[]'::jsonb
        )
        INTO v_lib_items
        FROM (
            SELECT
                li.section_id,
                li.sort_order,
                li.id,
                CASE
                    WHEN li.is_visible = TRUE THEN to_jsonb(li)
                    ELSE jsonb_build_object(
                        'id', li.id,
                        'section_id', li.section_id,
                        'title', '',
                        'subtitle', '',
                        'content', '',
                        'source_ref', '',
                        'sort_order', li.sort_order,
                        'is_visible', FALSE,
                        'cms_revision', li.cms_revision
                    )
                END AS row_json
            FROM public.library_items li
            WHERE li.cms_revision > v_client_ver

            UNION ALL

            SELECT
                t.section_id,
                0 AS sort_order,
                t.id,
                jsonb_build_object(
                    'id', t.id,
                    'section_id', t.section_id,
                    'title', '',
                    'subtitle', '',
                    'content', '',
                    'source_ref', '',
                    'sort_order', 0,
                    'is_visible', FALSE,
                    'cms_revision', t.cms_revision
                ) AS row_json
            FROM public.library_item_tombstones t
            WHERE t.cms_revision > v_client_ver
              AND NOT EXISTS (
                  SELECT 1 FROM public.library_items li2 WHERE li2.id = t.id
              )
        ) combined;
    ELSE
        SELECT COALESCE(
            jsonb_agg(
                CASE
                    WHEN li.is_visible = TRUE THEN to_jsonb(li)
                    ELSE jsonb_build_object(
                        'id', li.id,
                        'section_id', li.section_id,
                        'title', '',
                        'subtitle', '',
                        'content', '',
                        'source_ref', '',
                        'sort_order', li.sort_order,
                        'is_visible', FALSE,
                        'cms_revision', li.cms_revision
                    )
                END
                ORDER BY li.section_id, li.sort_order, li.id
            ),
            '[]'::jsonb
        )
        INTO v_lib_items
        FROM public.library_items li;
    END IF;

    -- Non-Oasis quiz categories (safe for v1.3.1–v1.5.1 CategoriesScreen & Conquest)
    SELECT COALESCE(
        jsonb_agg(
            (
                to_jsonb(qc)
                || jsonb_build_object(
                    'is_visible', (qc.is_visible AND qc.availability_status <> 'hidden'),
                    'availability_status', CASE
                        WHEN NOT qc.is_visible THEN 'hidden'
                        ELSE qc.availability_status
                    END,
                    'is_locked', (qc.is_locked OR qc.availability_status = 'coming_soon'),
                    'pack_needs_republish', (
                        COALESCE(qc.pack_version, 0) > 0
                        AND qc.questions_updated_at IS NOT NULL
                        AND qc.questions_updated_at > COALESCE(qc.pack_published_at, 'epoch'::timestamptz)
                    ),
                    'hidden_question_ids', COALESCE(
                        (
                            SELECT to_jsonb(ARRAY(
                                SELECT DISTINCT hid
                                FROM (
                                    SELECT UNNEST(COALESCE(qc.hidden_local_question_ids, ARRAY[]::TEXT[])) AS hid
                                    UNION
                                    SELECT qq.id AS hid
                                    FROM public.quiz_questions qq
                                    WHERE qq.category_id = qc.id
                                      AND qq.is_visible = FALSE
                                ) merged_hidden
                                WHERE BTRIM(COALESCE(hid, '')) <> ''
                                ORDER BY hid
                            ))
                        ),
                        '[]'::jsonb
                    )
                )
            )
            ORDER BY qc.sort_order, qc.id
        ),
        '[]'::jsonb
    )
    INTO v_quiz_cats
    FROM public.quiz_categories qc
    WHERE qc.id <> 'puzzle_oasis'
      AND (
          (NOT v_is_incremental)
          OR (v_is_incremental AND qc.cms_revision > v_client_ver)
      );

    SELECT COALESCE(jsonb_agg(to_jsonb(qq) ORDER BY qq.category_id, qq.level_number, qq.sort_order, qq.id), '[]'::jsonb)
    INTO v_quiz_questions
    FROM public.quiz_questions qq
    LEFT JOIN public.quiz_categories qc ON qc.id = qq.category_id
    WHERE qq.category_id <> 'puzzle_oasis'
      AND COALESCE(qc.pack_version, 0) = 0
      AND (
          (NOT v_is_incremental AND qq.is_visible = TRUE)
          OR (
              v_is_incremental
              AND (
                  qq.cms_revision > v_client_ver
                  OR (qq.is_visible = TRUE AND qc.cms_revision > v_client_ver)
              )
          )
      );

    -- Dedicated additive Oasis channel for v1.5.2+31 (`PuzzleOasisService`)
    SELECT (
        to_jsonb(qc)
        || jsonb_build_object(
            'is_visible', (qc.is_visible AND qc.availability_status <> 'hidden'),
            'availability_status', CASE
                WHEN NOT qc.is_visible THEN 'hidden'
                ELSE qc.availability_status
            END,
            'is_locked', (qc.is_locked OR qc.availability_status = 'coming_soon'),
            'pack_needs_republish', (
                COALESCE(qc.pack_version, 0) > 0
                AND qc.questions_updated_at IS NOT NULL
                AND qc.questions_updated_at > COALESCE(qc.pack_published_at, 'epoch'::timestamptz)
            ),
            'hidden_question_ids', COALESCE(
                (
                    SELECT to_jsonb(ARRAY(
                        SELECT DISTINCT hid
                        FROM (
                            SELECT UNNEST(COALESCE(qc.hidden_local_question_ids, ARRAY[]::TEXT[])) AS hid
                            UNION
                            SELECT qq.id AS hid
                            FROM public.quiz_questions qq
                            WHERE qq.category_id = qc.id
                              AND qq.is_visible = FALSE
                        ) merged_hidden
                        WHERE BTRIM(COALESCE(hid, '')) <> ''
                        ORDER BY hid
                    ))
                ),
                '[]'::jsonb
            )
        )
    )
    INTO v_oasis_cat
    FROM public.quiz_categories qc
    WHERE qc.id = 'puzzle_oasis'
      AND (
          (NOT v_is_incremental)
          OR (v_is_incremental AND qc.cms_revision > v_client_ver)
      )
    LIMIT 1;

    SELECT COALESCE(jsonb_agg(to_jsonb(qq) ORDER BY qq.level_number, qq.sort_order, qq.id), '[]'::jsonb)
    INTO v_oasis_questions
    FROM public.quiz_questions qq
    LEFT JOIN public.quiz_categories qc ON qc.id = qq.category_id
    WHERE qq.category_id = 'puzzle_oasis'
      AND COALESCE(qc.pack_version, 0) = 0
      AND (
          (NOT v_is_incremental AND qq.is_visible = TRUE)
          OR (
              v_is_incremental
              AND (
                  qq.cms_revision > v_client_ver
                  OR (qq.is_visible = TRUE AND qc.cms_revision > v_client_ver)
              )
          )
      );

    RETURN jsonb_build_object(
        'changed', TRUE,
        'incremental', v_is_incremental,
        'cms_version', v_cms_version,
        'server_time', NOW(),
        'store_items', v_store_items,
        'library_sections', v_lib_sections,
        'library_items', v_lib_items,
        'deleted_library_item_ids', v_deleted_lib_ids,
        'quiz_categories', v_quiz_cats,
        'quiz_questions', v_quiz_questions,
        'oasis_category', v_oasis_cat,
        'oasis_questions', v_oasis_questions
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_cms_bundle_v2(BIGINT, TEXT[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_cms_bundle_v2(BIGINT, TEXT[]) TO anon, authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 3. Upgrade `admin_get_player_detail` (0 Overloads, adds `oasis_summary`)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_get_player_detail(
    p_user_id UUID DEFAULT NULL::UUID,
    p_player_code TEXT DEFAULT NULL::TEXT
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
    v_oasis JSONB := NULL;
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

        SELECT jsonb_build_object(
            'highest_unlocked_stage', COALESCE(pop.highest_unlocked_stage, 1),
            'total_stars', COALESCE(pop.total_stars, 0),
            'completed_stages_count', (
                SELECT COUNT(*)::integer
                FROM jsonb_each(COALESCE(pop.completed_stages, '{}'::jsonb)) kv
                WHERE jsonb_typeof(kv.value) = 'object'
                  AND COALESCE((kv.value->>'stars')::integer, 0) >= 1
            ),
            'total_puzzles_solved', COALESCE(pop.total_puzzles_solved, 0),
            'daily_puzzle_streak', COALESCE(pop.daily_puzzle_streak, 0),
            'last_daily_puzzle_date', pop.last_daily_puzzle_date,
            'updated_at', pop.updated_at
        )
        INTO v_oasis
        FROM public.puzzle_oasis_progress pop
        WHERE pop.user_id = v_uid
        LIMIT 1;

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
        'oasis_summary', v_oasis,
        'daily_habit_summary', v_daily_habit,
        'social_summary', v_social,
        'viewer_is_owner', public._is_user_owner(auth.uid())
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_get_player_detail(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_player_detail(UUID, TEXT) TO authenticated, service_role;

-- ----------------------------------------------------------------------------
-- 4. Upgrade `admin_upsert_player_permissions_v2` (0 Overloads, 26/26 flags)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_upsert_player_permissions_v2(
    p_user_id UUID,
    p_is_banned BOOLEAN DEFAULT FALSE,
    p_ban_hours INTEGER DEFAULT NULL::INTEGER,
    p_ban_reason TEXT DEFAULT ''::TEXT,
    p_can_use_online BOOLEAN DEFAULT TRUE,
    p_can_use_diwan BOOLEAN DEFAULT TRUE,
    p_can_use_guilds BOOLEAN DEFAULT TRUE,
    p_can_host_live_arenas BOOLEAN DEFAULT NULL::BOOLEAN,
    p_notes TEXT DEFAULT ''::TEXT,
    p_feature_overrides JSONB DEFAULT NULL::JSONB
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
        'bypass_maintenance', 'puzzle_oasis', 'multi_mode_puzzles'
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

REVOKE ALL ON FUNCTION public.admin_upsert_player_permissions_v2(
    UUID, BOOLEAN, INTEGER, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT, JSONB
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_player_permissions_v2(
    UUID, BOOLEAN, INTEGER, TEXT, BOOLEAN, BOOLEAN, BOOLEAN, BOOLEAN, TEXT, JSONB
) TO authenticated, service_role;
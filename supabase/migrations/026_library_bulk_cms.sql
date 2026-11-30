-- ==============================================================================
-- 026: Dynamic Library Bulk JSON CMS, Full Content Browser, Zero-Ghost Deletion
--      & 100% Player Propagation (Backward-Compatible with v1.1.0 / v1.2.0 / v1.3.0)
-- ==============================================================================
-- 100% Additive-Only & Non-Breaking:
--   * Legacy `get_cms_bundle` (v1) is untouched.
--   * `get_cms_bundle_v2` keeps its exact signature `(BIGINT, TEXT[])` (0 overloads).
--   * Existing `admin_upsert_library_item` & `admin_list_library_content` keep exact
--     signatures (0 PGRST203 overloads).
--   * All admin_* RPCs enforce `check_is_admin()`, `SECURITY DEFINER`,
--     `SET search_path = public, auth`, `#variable_conflict use_column`,
--     and `REVOKE ALL ... FROM PUBLIC, anon`.
--   * Extreme Supabase Free-Plan frugality: ONE `cms_version` bump & ONE audit log
--     per bulk batch, plus ~75-byte compact stubs for hidden/deleted library rows.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Schema Evolution (Additive & Non-Destructive)
-- ------------------------------------------------------------------------------

-- Widen `library_items.id` CHECK constraint from `{3,80}` to `{2,80}` so admins
-- can cleanly override or hide 2-char built-in items (`s1..s9`, `d1..d9`,
-- `h1..h8`, `w1..w6`, `j1..j5`, `q1`) from `assets/data/library/content.json`.
ALTER TABLE public.library_items
    DROP CONSTRAINT IF EXISTS library_items_id_check;

ALTER TABLE public.library_items
    ADD CONSTRAINT library_items_id_check
    CHECK (id ~ '^[a-zA-Z0-9_-]{2,80}$');

-- Compact tombstone ledger so hard-deleted cloud library items vanish immediately
-- on ALREADY-DEPLOYED `1.3.0+24` clients during incremental sync (zero ghosts,
-- ~75 bytes egress per deleted ID, zero full-bundle re-download).
CREATE TABLE IF NOT EXISTS public.library_item_tombstones (
    id TEXT PRIMARY KEY CHECK (id ~ '^[a-zA-Z0-9_-]{2,80}$'),
    section_id TEXT NOT NULL,
    cms_revision BIGINT NOT NULL CHECK (cms_revision >= 1),
    deleted_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.library_item_tombstones ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins read library tombstones" ON public.library_item_tombstones;
CREATE POLICY "Admins read library tombstones"
ON public.library_item_tombstones
FOR SELECT
USING (public.check_is_admin());

CREATE INDEX IF NOT EXISTS idx_library_item_tombstones_rev
    ON public.library_item_tombstones (cms_revision DESC);

-- Watermark bumped ONLY on rare destructive structural events (deleting a custom
-- section or reverting a hidden built-in item back to local asset) so older
-- incremental clients perform ONE clean full refresh automatically.
ALTER TABLE public.app_release_config
    ADD COLUMN IF NOT EXISTS library_full_resync_cms_version BIGINT NOT NULL DEFAULT 0
        CHECK (library_full_resync_cms_version >= 0);

-- ------------------------------------------------------------------------------
-- 2. Upgrade `get_cms_bundle_v2()` (Zero Signature Changes):
--    (a) Full sync returns ALL `library_sections` (including `is_visible = FALSE`)
--        so hidden built-in sections stay hidden even for brand-new installs.
--    (b) Full sync returns ALL `library_items` — visible rows in full, and hidden
--        rows as compact ~75B stubs (`content = ''`, `is_visible = FALSE`) saving
--        ~98% egress while propagating built-in item hides to brand-new installs.
--    (c) Incremental sync emits compact tombstone stubs for hard-deleted cloud
--        items AND additive `deleted_library_item_ids` so BOTH `1.3.0+24` AND
--        newer clients purge deleted items with ZERO ghosts.
--    (d) Automatically upgrades a single sync to full refresh (`incremental=false`)
--        ONLY if `v_client_ver < library_full_resync_cms_version`.
-- ------------------------------------------------------------------------------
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

    -- Return ALL library sections on full sync (including `is_visible = FALSE`)
    -- so hidden built-in sections stay hidden on brand-new installs too.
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
        -- Full sync: send visible rows in full and hidden rows as compact stubs
        -- so hidden built-in items (`s1`, `d2`, etc.) stay hidden on fresh installs
        -- without wasting bandwidth on hidden article bodies.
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

    -- Return ALL categories on full sync (including hidden ones with explicit
    -- is_visible=false & availability_status='hidden') so built-in defaults
    -- hidden by admin stay hidden on fresh installs & schema upgrades.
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
    WHERE (NOT v_is_incremental)
       OR (v_is_incremental AND qc.cms_revision > v_client_ver);

    -- For non-Gzip categories (`pack_version = 0`):
    --  * Full sync: return all visible questions.
    --  * Incremental sync: return delta questions PLUS all currently visible
    --    questions of any changed non-Gzip category (`qc.cms_revision > v_client_ver`)
    --    so hard-deleted questions are cleanly purged on client mergeBundle().
    SELECT COALESCE(jsonb_agg(to_jsonb(qq) ORDER BY qq.category_id, qq.level_number, qq.sort_order, qq.id), '[]'::jsonb)
    INTO v_quiz_questions
    FROM public.quiz_questions qq
    LEFT JOIN public.quiz_categories qc ON qc.id = qq.category_id
    WHERE COALESCE(qc.pack_version, 0) = 0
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
        'quiz_questions', v_quiz_questions
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_cms_bundle_v2(BIGINT, TEXT[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_cms_bundle_v2(BIGINT, TEXT[]) TO anon, authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 3. Upgrade `admin_upsert_library_item()` (Exact Same Signature):
--    - Supports 2-char IDs (`s1`, `d1`, `h1`, etc.) to override built-in items.
--    - Clears any stale tombstone for the same ID.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_upsert_library_item(
    p_id TEXT DEFAULT NULL,
    p_section_id TEXT DEFAULT 'stories',
    p_title TEXT DEFAULT '',
    p_subtitle TEXT DEFAULT '',
    p_content TEXT DEFAULT '',
    p_source_ref TEXT DEFAULT '',
    p_sort_order INTEGER DEFAULT 100,
    p_is_visible BOOLEAN DEFAULT TRUE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_id TEXT := NULLIF(BTRIM(COALESCE(p_id, '')), '');
    v_sec TEXT := LOWER(BTRIM(COALESCE(p_section_id, '')));
    v_title TEXT := BTRIM(COALESCE(p_title, ''));
    v_sub TEXT := BTRIM(COALESCE(p_subtitle, ''));
    v_content TEXT := BTRIM(COALESCE(p_content, ''));
    v_src TEXT := BTRIM(COALESCE(p_source_ref, ''));
    v_sort INTEGER := COALESCE(p_sort_order, 100);
    v_visible BOOLEAN := COALESCE(p_is_visible, TRUE);
    v_new_cms BIGINT;
    v_row RECORD;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_id IS NULL THEN
        v_id := 'lib_' || REPLACE(gen_random_uuid()::text, '-', '');
    ELSIF v_id !~ '^[a-zA-Z0-9_-]{2,80}$' THEN
        RAISE EXCEPTION 'Invalid library item id';
    END IF;

    IF LENGTH(v_title) < 2 OR LENGTH(v_content) < 3 THEN
        RAISE EXCEPTION 'Library item title (>=2 chars) and content (>=3 chars) are required';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.library_sections ls WHERE ls.id = v_sec) THEN
        RAISE EXCEPTION 'Library section (%) does not exist', v_sec;
    END IF;

    v_new_cms := public._bump_cms_version('android', v_uid);
    PERFORM set_config('app.cms_auto_bumped_ver', v_new_cms::TEXT, TRUE);

    DELETE FROM public.library_item_tombstones t
    WHERE t.id = v_id;

    INSERT INTO public.library_items (
        id, section_id, title, subtitle, content, source_ref, sort_order, is_visible, cms_revision, updated_at
    )
    VALUES (
        v_id, v_sec, v_title, v_sub, v_content, v_src, v_sort, v_visible, v_new_cms, NOW()
    )
    ON CONFLICT (id) DO UPDATE
    SET section_id = EXCLUDED.section_id,
        title = EXCLUDED.title,
        subtitle = EXCLUDED.subtitle,
        content = EXCLUDED.content,
        source_ref = EXCLUDED.source_ref,
        sort_order = EXCLUDED.sort_order,
        is_visible = EXCLUDED.is_visible,
        cms_revision = v_new_cms,
        updated_at = NOW()
    RETURNING * INTO v_row;

    PERFORM public._write_admin_audit_log(
        'upsert_library_item', 'library_item', v_id, 'إدارة مادة مكتبة',
        jsonb_build_object('section_id', v_sec, 'is_visible', v_visible, 'cms_revision', v_new_cms)
    );

    RETURN to_jsonb(v_row) || jsonb_build_object('cms_version', v_new_cms);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_upsert_library_item(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INTEGER, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_library_item(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INTEGER, BOOLEAN) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 4. Enhance `admin_list_library_content()` (Exact Same Signature):
--    - Adds `visible_items_count` & `hidden_items_count` per section.
--    - Caps inline `items` preview to 250 rows for crisp UI performance.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_list_library_content(
    p_section_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_sec TEXT := NULLIF(LOWER(BTRIM(COALESCE(p_section_id, ''))), '');
    v_sections JSONB := '[]'::jsonb;
    v_items JSONB := '[]'::jsonb;
    v_hidden_builtins JSONB := '[]'::jsonb;
    v_total_items INTEGER := 0;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    SELECT COALESCE(
        jsonb_agg(
            to_jsonb(ls) || jsonb_build_object(
                'items_count', (SELECT COUNT(*) FROM public.library_items li WHERE li.section_id = ls.id AND li.subtitle <> '__builtin_hidden__'),
                'visible_items_count', (SELECT COUNT(*) FROM public.library_items li WHERE li.section_id = ls.id AND li.is_visible = TRUE),
                'hidden_items_count', (SELECT COUNT(*) FROM public.library_items li WHERE li.section_id = ls.id AND li.is_visible = FALSE)
            )
            ORDER BY ls.sort_order, ls.id
        ),
        '[]'::jsonb
    )
    INTO v_sections
    FROM public.library_sections ls;

    SELECT COUNT(*)
    INTO v_total_items
    FROM public.library_items li
    WHERE (v_sec IS NULL OR li.section_id = v_sec)
      AND li.subtitle <> '__builtin_hidden__';

    SELECT COALESCE(jsonb_agg(to_jsonb(sub)), '[]'::jsonb)
    INTO v_items
    FROM (
        SELECT li.*
        FROM public.library_items li
        WHERE (v_sec IS NULL OR li.section_id = v_sec)
          AND li.subtitle <> '__builtin_hidden__'
        ORDER BY li.section_id, li.sort_order, li.created_at DESC
        LIMIT 250
    ) sub;

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id', li.id,
                'section_id', li.section_id,
                'updated_at', li.updated_at
            )
            ORDER BY li.section_id, li.id
        ),
        '[]'::jsonb
    )
    INTO v_hidden_builtins
    FROM public.library_items li
    WHERE li.subtitle = '__builtin_hidden__'
      AND li.is_visible = FALSE
      AND (v_sec IS NULL OR li.section_id = v_sec);

    RETURN jsonb_build_object(
        'sections', v_sections,
        'items', v_items,
        'total_items_count', v_total_items,
        'hidden_builtin_items', v_hidden_builtins
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_library_content(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_library_content(TEXT) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 5. NEW RPC: `admin_bulk_upsert_library_items()`
--    Imports up to 500 library articles per RPC call into an existing section
--    OR atomically creates a new section (`p_section_meta`), with `append` or
--    `replace_section` mode, deterministic ID generation, field normalization
--    (`category`/`type` -> `subtitle`, `author`/`sourceRef` -> `source_ref`),
--    ONE `cms_version` bump, and ONE audit log entry per batch.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_bulk_upsert_library_items(
    p_section_id TEXT,
    p_items JSONB,
    p_mode TEXT DEFAULT 'append',
    p_section_meta JSONB DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_sec TEXT := LOWER(BTRIM(COALESCE(p_section_id, '')));
    v_mode TEXT := LOWER(BTRIM(COALESCE(p_mode, 'append')));
    v_items_count INTEGER := 0;
    v_new_cms BIGINT;
    v_section_created BOOLEAN := FALSE;
    v_sec_exists BOOLEAN := FALSE;
    v_meta_title TEXT;
    v_meta_icon TEXT;
    v_meta_color TEXT;
    v_meta_sort INTEGER;
    v_meta_vis BOOLEAN;
    v_item JSONB;
    v_idx INTEGER := 0;
    v_id TEXT;
    v_title TEXT;
    v_subtitle TEXT;
    v_content TEXT;
    v_source TEXT;
    v_sort INTEGER;
    v_vis BOOLEAN;
    v_was_insert BOOLEAN;
    v_inserted INTEGER := 0;
    v_updated INTEGER := 0;
    v_replaced_deleted INTEGER := 0;
    v_imported_ids TEXT[] := ARRAY[]::TEXT[];
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_sec !~ '^[a-z0-9_]{2,48}$' THEN
        RAISE EXCEPTION 'Invalid library section id: % (allowed: 2-48 lowercase letters, digits, underscore)', v_sec;
    END IF;

    IF v_mode NOT IN ('append', 'replace_section') THEN
        RAISE EXCEPTION 'Invalid import mode: % (expected append or replace_section)', v_mode;
    END IF;

    IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' THEN
        RAISE EXCEPTION 'p_items must be a JSON array';
    END IF;

    v_items_count := jsonb_array_length(p_items);
    IF v_items_count < 1 OR v_items_count > 500 THEN
        RAISE EXCEPTION 'Batch size must be between 1 and 500 items (got %)', v_items_count;
    END IF;

    SELECT EXISTS (SELECT 1 FROM public.library_sections ls WHERE ls.id = v_sec)
    INTO v_sec_exists;

    v_new_cms := public._bump_cms_version('android', v_uid);
    PERFORM set_config('app.cms_auto_bumped_ver', v_new_cms::TEXT, TRUE);

    IF p_section_meta IS NOT NULL AND jsonb_typeof(p_section_meta) = 'object' THEN
        v_meta_title := BTRIM(COALESCE(p_section_meta->>'title', ''));
        v_meta_icon := NULLIF(BTRIM(COALESCE(p_section_meta->>'icon_name', p_section_meta->>'iconName', '')), '');
        v_meta_color := NULLIF(UPPER(BTRIM(COALESCE(p_section_meta->>'color_hex', p_section_meta->>'colorHex', ''))), '');
        IF v_meta_color IS NOT NULL AND v_meta_color !~ '^#[0-9A-F]{6}$' THEN
            v_meta_color := '#D4AF37';
        END IF;
        v_meta_sort := CASE
            WHEN COALESCE(p_section_meta->>'sort_order', p_section_meta->>'sortOrder', '') ~ '^-?[0-9]+$'
                THEN COALESCE(p_section_meta->>'sort_order', p_section_meta->>'sortOrder')::INTEGER
            ELSE NULL
        END;
        v_meta_vis := CASE
            WHEN jsonb_typeof(p_section_meta->'is_visible') = 'boolean' THEN (p_section_meta->>'is_visible')::BOOLEAN
            WHEN jsonb_typeof(p_section_meta->'isVisible') = 'boolean' THEN (p_section_meta->>'isVisible')::BOOLEAN
            ELSE NULL
        END;

        IF NOT v_sec_exists THEN
            IF LENGTH(v_meta_title) < 2 THEN
                RAISE EXCEPTION 'Section title (>=2 chars) is required when creating new section: %', v_sec;
            END IF;
            INSERT INTO public.library_sections (
                id, title, icon_name, color_hex, sort_order, is_visible, cms_revision, updated_at
            )
            VALUES (
                v_sec,
                v_meta_title,
                COALESCE(v_meta_icon, 'auto_stories_rounded'),
                COALESCE(v_meta_color, '#D4AF37'),
                COALESCE(v_meta_sort, 100),
                COALESCE(v_meta_vis, TRUE),
                v_new_cms,
                NOW()
            );
            v_section_created := TRUE;
        ELSE
            UPDATE public.library_sections ls
            SET title = CASE WHEN LENGTH(v_meta_title) >= 2 THEN v_meta_title ELSE ls.title END,
                icon_name = COALESCE(v_meta_icon, ls.icon_name),
                color_hex = COALESCE(v_meta_color, ls.color_hex),
                sort_order = COALESCE(v_meta_sort, ls.sort_order),
                is_visible = COALESCE(v_meta_vis, ls.is_visible),
                cms_revision = v_new_cms,
                updated_at = NOW()
            WHERE ls.id = v_sec;
        END IF;
    ELSIF NOT v_sec_exists THEN
        RAISE EXCEPTION 'Library section (%) does not exist (pass p_section_meta to create it)', v_sec;
    END IF;

    FOR v_item IN SELECT value FROM jsonb_array_elements(p_items)
    LOOP
        v_idx := v_idx + 1;
        IF jsonb_typeof(v_item) <> 'object' THEN
            RAISE EXCEPTION 'Item at index % must be a JSON object', v_idx;
        END IF;

        v_title := BTRIM(COALESCE(v_item->>'title', ''));
        IF LENGTH(v_title) < 2 THEN
            RAISE EXCEPTION 'Item at index % has title shorter than 2 characters', v_idx;
        END IF;

        v_content := BTRIM(COALESCE(v_item->>'content', ''));
        IF LENGTH(v_content) < 3 THEN
            RAISE EXCEPTION 'Item "%" (index %) has content shorter than 3 characters', v_title, v_idx;
        END IF;

        v_subtitle := BTRIM(COALESCE(
            NULLIF(BTRIM(COALESCE(v_item->>'subtitle', '')), ''),
            NULLIF(BTRIM(COALESCE(v_item->>'category', '')), ''),
            NULLIF(BTRIM(COALESCE(v_item->>'type', '')), ''),
            ''
        ));

        v_source := BTRIM(COALESCE(
            NULLIF(BTRIM(COALESCE(v_item->>'source_ref', '')), ''),
            NULLIF(BTRIM(COALESCE(v_item->>'sourceRef', '')), ''),
            NULLIF(BTRIM(COALESCE(v_item->>'author', '')), ''),
            ''
        ));

        v_id := NULLIF(BTRIM(COALESCE(v_item->>'id', '')), '');
        IF v_id IS NULL THEN
            v_id := 'lib_' || LEFT(v_sec, 16) || '_' ||
                    LEFT(md5(v_sec || '|' || LOWER(v_title) || '|' || LEFT(v_content, 120)), 12);
        ELSIF v_id !~ '^[a-zA-Z0-9_-]{2,80}$' THEN
            RAISE EXCEPTION 'Invalid library item id "%" at index %', v_id, v_idx;
        END IF;

        v_sort := CASE
            WHEN COALESCE(v_item->>'sort_order', v_item->>'sortOrder', '') ~ '^-?[0-9]+$'
                THEN COALESCE(v_item->>'sort_order', v_item->>'sortOrder')::INTEGER
            ELSE 100 + v_idx
        END;

        v_vis := CASE
            WHEN jsonb_typeof(v_item->'is_visible') = 'boolean' THEN (v_item->>'is_visible')::BOOLEAN
            WHEN jsonb_typeof(v_item->'isVisible') = 'boolean' THEN (v_item->>'isVisible')::BOOLEAN
            ELSE TRUE
        END;

        DELETE FROM public.library_item_tombstones t
        WHERE t.id = v_id;

        INSERT INTO public.library_items (
            id, section_id, title, subtitle, content, source_ref, sort_order, is_visible, cms_revision, updated_at
        )
        VALUES (
            v_id, v_sec, v_title, v_subtitle, v_content, v_source, v_sort, v_vis, v_new_cms, NOW()
        )
        ON CONFLICT (id) DO UPDATE
        SET section_id = EXCLUDED.section_id,
            title = EXCLUDED.title,
            subtitle = EXCLUDED.subtitle,
            content = EXCLUDED.content,
            source_ref = EXCLUDED.source_ref,
            sort_order = EXCLUDED.sort_order,
            is_visible = EXCLUDED.is_visible,
            cms_revision = v_new_cms,
            updated_at = NOW()
        RETURNING (xmax = 0) INTO v_was_insert;

        IF v_was_insert THEN
            v_inserted := v_inserted + 1;
        ELSE
            v_updated := v_updated + 1;
        END IF;

        v_imported_ids := array_append(v_imported_ids, v_id);
    END LOOP;

    IF v_mode = 'replace_section' THEN
        WITH deleted AS (
            DELETE FROM public.library_items li
            WHERE li.section_id = v_sec
              AND li.subtitle <> '__builtin_hidden__'
              AND NOT (li.id = ANY(v_imported_ids))
            RETURNING li.id, li.section_id
        )
        INSERT INTO public.library_item_tombstones (id, section_id, cms_revision, deleted_at)
        SELECT d.id, d.section_id, v_new_cms, NOW()
        FROM deleted d
        ON CONFLICT (id) DO UPDATE
        SET section_id = EXCLUDED.section_id,
            cms_revision = EXCLUDED.cms_revision,
            deleted_at = NOW();
        GET DIAGNOSTICS v_replaced_deleted = ROW_COUNT;
    END IF;

    PERFORM public._write_admin_audit_log(
        'bulk_upsert_library_items',
        'library_section',
        v_sec,
        'استيراد جماعي لمحتوى المكتبة (JSON)',
        jsonb_build_object(
            'mode', v_mode,
            'section_created', v_section_created,
            'inserted_count', v_inserted,
            'updated_count', v_updated,
            'replaced_deleted_count', v_replaced_deleted,
            'cms_revision', v_new_cms
        )
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'section_id', v_sec,
        'section_created', v_section_created,
        'mode', v_mode,
        'inserted_count', v_inserted,
        'updated_count', v_updated,
        'replaced_deleted_count', v_replaced_deleted,
        'total_processed', v_idx,
        'cms_version', v_new_cms
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_bulk_upsert_library_items(TEXT, JSONB, TEXT, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_bulk_upsert_library_items(TEXT, JSONB, TEXT, JSONB) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 6. NEW RPC: `admin_browse_library_items()`
--    Paginated content browser with safe escaped `ILIKE` (`\`, `%`, `_`).
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_browse_library_items(
    p_section_id TEXT DEFAULT NULL,
    p_visibility TEXT DEFAULT 'all',
    p_search TEXT DEFAULT '',
    p_page INTEGER DEFAULT 1,
    p_page_size INTEGER DEFAULT 25
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_sec TEXT := LOWER(BTRIM(COALESCE(p_section_id, '')));
    v_vis TEXT := LOWER(BTRIM(COALESCE(p_visibility, 'all')));
    v_search TEXT := BTRIM(COALESCE(p_search, ''));
    v_search_esc TEXT := '';
    v_page INTEGER := GREATEST(1, COALESCE(p_page, 1));
    v_size INTEGER := GREATEST(1, LEAST(50, COALESCE(p_page_size, 25)));
    v_offset INTEGER := (v_page - 1) * v_size;
    v_total INTEGER := 0;
    v_total_pages INTEGER := 1;
    v_rows JSONB := '[]'::jsonb;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_vis NOT IN ('all', 'visible', 'hidden') THEN
        v_vis := 'all';
    END IF;

    IF v_search <> '' THEN
        v_search_esc := replace(replace(replace(v_search, '\', '\\'), '%', '\%'), '_', '\_');
    END IF;

    SELECT COUNT(*)
    INTO v_total
    FROM public.library_items li
    WHERE (v_sec = '' OR li.section_id = v_sec)
      AND li.subtitle <> '__builtin_hidden__'
      AND (
          v_vis = 'all'
          OR (v_vis = 'visible' AND li.is_visible = TRUE)
          OR (v_vis = 'hidden' AND li.is_visible = FALSE)
      )
      AND (
          v_search_esc = ''
          OR li.title ILIKE '%' || v_search_esc || '%' ESCAPE '\'
          OR li.subtitle ILIKE '%' || v_search_esc || '%' ESCAPE '\'
          OR li.content ILIKE '%' || v_search_esc || '%' ESCAPE '\'
          OR li.source_ref ILIKE '%' || v_search_esc || '%' ESCAPE '\'
          OR li.id ILIKE '%' || v_search_esc || '%' ESCAPE '\'
      );

    v_total_pages := GREATEST(1, CEIL(v_total::NUMERIC / v_size)::INTEGER);

    SELECT COALESCE(jsonb_agg(to_jsonb(sub)), '[]'::jsonb)
    INTO v_rows
    FROM (
        SELECT li.*
        FROM public.library_items li
        WHERE (v_sec = '' OR li.section_id = v_sec)
          AND li.subtitle <> '__builtin_hidden__'
          AND (
              v_vis = 'all'
              OR (v_vis = 'visible' AND li.is_visible = TRUE)
              OR (v_vis = 'hidden' AND li.is_visible = FALSE)
          )
          AND (
              v_search_esc = ''
              OR li.title ILIKE '%' || v_search_esc || '%' ESCAPE '\'
              OR li.subtitle ILIKE '%' || v_search_esc || '%' ESCAPE '\'
              OR li.content ILIKE '%' || v_search_esc || '%' ESCAPE '\'
              OR li.source_ref ILIKE '%' || v_search_esc || '%' ESCAPE '\'
              OR li.id ILIKE '%' || v_search_esc || '%' ESCAPE '\'
          )
        ORDER BY li.section_id, li.sort_order, li.created_at DESC, li.id
        LIMIT v_size
        OFFSET v_offset
    ) sub;

    RETURN jsonb_build_object(
        'ok', TRUE,
        'total_count', v_total,
        'page', v_page,
        'page_size', v_size,
        'total_pages', v_total_pages,
        'items', v_rows
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_browse_library_items(TEXT, TEXT, TEXT, INTEGER, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_browse_library_items(TEXT, TEXT, TEXT, INTEGER, INTEGER) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 7. NEW RPC: `admin_bulk_manage_library_items()`
--    Supports `show`, `hide`, `move_section`, and `delete` (with zero-ghost
--    tombstone propagation) in ONE transaction & ONE `cms_version` bump.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_bulk_manage_library_items(
    p_action TEXT,
    p_item_ids TEXT[],
    p_target_section_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_action TEXT := LOWER(BTRIM(COALESCE(p_action, '')));
    v_target_sec TEXT := NULLIF(LOWER(BTRIM(COALESCE(p_target_section_id, ''))), '');
    v_clean_ids TEXT[] := ARRAY[]::TEXT[];
    v_affected INTEGER := 0;
    v_new_cms BIGINT;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_action NOT IN ('show', 'hide', 'move_section', 'delete') THEN
        RAISE EXCEPTION 'Invalid bulk action: % (expected show|hide|move_section|delete)', v_action;
    END IF;

    IF p_item_ids IS NOT NULL THEN
        SELECT COALESCE(ARRAY_AGG(DISTINCT trimmed_id), ARRAY[]::TEXT[])
        INTO v_clean_ids
        FROM (
            SELECT BTRIM(COALESCE(raw_id, '')) AS trimmed_id
            FROM UNNEST(p_item_ids) AS raw_id
        ) cleaned
        WHERE trimmed_id <> '';
    END IF;

    IF COALESCE(array_length(v_clean_ids, 1), 0) = 0 THEN
        RAISE EXCEPTION 'Safety guard: p_item_ids must contain at least one valid item ID';
    END IF;

    IF v_action = 'move_section' THEN
        IF v_target_sec IS NULL OR NOT EXISTS (
            SELECT 1 FROM public.library_sections ls WHERE ls.id = v_target_sec
        ) THEN
            RAISE EXCEPTION 'Target library section not found: %', COALESCE(v_target_sec, '');
        END IF;
    END IF;

    v_new_cms := public._bump_cms_version('android', v_uid);
    PERFORM set_config('app.cms_auto_bumped_ver', v_new_cms::TEXT, TRUE);

    IF v_action IN ('show', 'hide') THEN
        UPDATE public.library_items li
        SET is_visible = (v_action = 'show'),
            cms_revision = v_new_cms,
            updated_at = NOW()
        WHERE li.id = ANY(v_clean_ids);
        GET DIAGNOSTICS v_affected = ROW_COUNT;

        IF v_action = 'show' THEN
            DELETE FROM public.library_item_tombstones t
            WHERE t.id = ANY(v_clean_ids);
        END IF;
    ELSIF v_action = 'move_section' THEN
        UPDATE public.library_items li
        SET section_id = v_target_sec,
            cms_revision = v_new_cms,
            updated_at = NOW()
        WHERE li.id = ANY(v_clean_ids);
        GET DIAGNOSTICS v_affected = ROW_COUNT;
    ELSIF v_action = 'delete' THEN
        WITH deleted AS (
            DELETE FROM public.library_items li
            WHERE li.id = ANY(v_clean_ids)
            RETURNING li.id, li.section_id
        )
        INSERT INTO public.library_item_tombstones (id, section_id, cms_revision, deleted_at)
        SELECT d.id, d.section_id, v_new_cms, NOW()
        FROM deleted d
        ON CONFLICT (id) DO UPDATE
        SET section_id = EXCLUDED.section_id,
            cms_revision = EXCLUDED.cms_revision,
            deleted_at = NOW();
        GET DIAGNOSTICS v_affected = ROW_COUNT;
    END IF;

    PERFORM public._write_admin_audit_log(
        'bulk_manage_library_items',
        'library_item',
        COALESCE(v_target_sec, 'bulk'),
        'إجراء جماعي على محتوى المكتبة: ' || v_action,
        jsonb_build_object(
            'action', v_action,
            'requested_ids_count', array_length(v_clean_ids, 1),
            'affected_count', v_affected,
            'target_section_id', v_target_sec,
            'cms_revision', v_new_cms
        )
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'action', v_action,
        'affected_count', v_affected,
        'target_section_id', v_target_sec,
        'cms_version', v_new_cms
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_bulk_manage_library_items(TEXT, TEXT[], TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_bulk_manage_library_items(TEXT, TEXT[], TEXT) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 8. NEW RPC: `admin_toggle_hidden_builtin_library_item()`
--    Hides or restores ANY built-in item from `assets/data/library/content.json`
--    (`s1..s25`, `d1..d25`, `h1..h8`, `w1..w6`, `j1..j5`, `q1..`) with 1 click!
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_toggle_hidden_builtin_library_item(
    p_section_id TEXT,
    p_item_id TEXT,
    p_hide BOOLEAN DEFAULT TRUE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_sec TEXT := LOWER(BTRIM(COALESCE(p_section_id, '')));
    v_id TEXT := BTRIM(COALESCE(p_item_id, ''));
    v_hide BOOLEAN := COALESCE(p_hide, TRUE);
    v_existing_sub TEXT;
    v_row_exists BOOLEAN := FALSE;
    v_new_cms BIGINT;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_id !~ '^[a-zA-Z0-9_-]{2,80}$' THEN
        RAISE EXCEPTION 'Invalid built-in library item id: %', v_id;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.library_sections ls WHERE ls.id = v_sec) THEN
        RAISE EXCEPTION 'Library section not found: %', v_sec;
    END IF;

    v_new_cms := public._bump_cms_version('android', v_uid);
    PERFORM set_config('app.cms_auto_bumped_ver', v_new_cms::TEXT, TRUE);

    IF v_hide THEN
        DELETE FROM public.library_item_tombstones t WHERE t.id = v_id;

        INSERT INTO public.library_items (
            id, section_id, title, subtitle, content, source_ref, sort_order, is_visible, cms_revision, updated_at
        )
        VALUES (
            v_id,
            v_sec,
            'مخفي: ' || v_id,
            '__builtin_hidden__',
            'عنصر مدمج مخفي من لوحة الإدارة',
            '',
            9999,
            FALSE,
            v_new_cms,
            NOW()
        )
        ON CONFLICT (id) DO UPDATE
        SET section_id = EXCLUDED.section_id,
            is_visible = FALSE,
            cms_revision = v_new_cms,
            updated_at = NOW();
    ELSE
        SELECT li.subtitle
        INTO v_existing_sub
        FROM public.library_items li
        WHERE li.id = v_id;
        v_row_exists := FOUND;

        DELETE FROM public.library_item_tombstones t WHERE t.id = v_id;

        IF v_row_exists AND v_existing_sub = '__builtin_hidden__' THEN
            DELETE FROM public.library_items li WHERE li.id = v_id;
            UPDATE public.app_release_config cfg
            SET library_full_resync_cms_version = GREATEST(COALESCE(cfg.library_full_resync_cms_version, 0), v_new_cms)
            WHERE cfg.platform = 'android';
        ELSIF v_row_exists THEN
            UPDATE public.library_items li
            SET is_visible = TRUE,
                cms_revision = v_new_cms,
                updated_at = NOW()
            WHERE li.id = v_id;
        END IF;
    END IF;

    PERFORM public._write_admin_audit_log(
        'toggle_hidden_builtin_library_item',
        'library_item',
        v_id,
        CASE WHEN v_hide THEN 'إخفاء عنصر مكتبة مدمج: ' || v_id ELSE 'استعادة عنصر مكتبة مدمج: ' || v_id END,
        jsonb_build_object(
            'section_id', v_sec,
            'hidden', v_hide,
            'cms_revision', v_new_cms
        )
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'section_id', v_sec,
        'item_id', v_id,
        'hidden', v_hide,
        'cms_version', v_new_cms
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_toggle_hidden_builtin_library_item(TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_toggle_hidden_builtin_library_item(TEXT, TEXT, BOOLEAN) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 9. NEW RPC: `admin_delete_library_section()`
--    Deletes a custom cloud section (protects the 7 built-in sections which
--    should be hidden instead), optionally cascading its items with tombstones
--    and triggering ONE clean full resync for existing clients.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_delete_library_section(
    p_section_id TEXT,
    p_delete_items BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_uid UUID := auth.uid();
    v_sec TEXT := LOWER(BTRIM(COALESCE(p_section_id, '')));
    v_items_count INTEGER := 0;
    v_deleted_items INTEGER := 0;
    v_new_cms BIGINT;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_sec IN ('stories', 'azkar', 'duas', 'hadith', 'wisdom', 'jokes', 'quran') THEN
        RAISE EXCEPTION 'Cannot delete built-in library section (%): use visibility toggle to hide it instead', v_sec;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.library_sections ls WHERE ls.id = v_sec) THEN
        RAISE EXCEPTION 'Library section not found: %', v_sec;
    END IF;

    SELECT COUNT(*)
    INTO v_items_count
    FROM public.library_items li
    WHERE li.section_id = v_sec;

    IF v_items_count > 0 AND NOT COALESCE(p_delete_items, FALSE) THEN
        RAISE EXCEPTION 'Section (%) contains % item(s): pass p_delete_items=true to confirm deletion', v_sec, v_items_count;
    END IF;

    v_new_cms := public._bump_cms_version('android', v_uid);
    PERFORM set_config('app.cms_auto_bumped_ver', v_new_cms::TEXT, TRUE);

    IF v_items_count > 0 THEN
        WITH deleted AS (
            DELETE FROM public.library_items li
            WHERE li.section_id = v_sec
            RETURNING li.id, li.section_id
        )
        INSERT INTO public.library_item_tombstones (id, section_id, cms_revision, deleted_at)
        SELECT d.id, d.section_id, v_new_cms, NOW()
        FROM deleted d
        ON CONFLICT (id) DO UPDATE
        SET section_id = EXCLUDED.section_id,
            cms_revision = EXCLUDED.cms_revision,
            deleted_at = NOW();
        GET DIAGNOSTICS v_deleted_items = ROW_COUNT;
    END IF;

    DELETE FROM public.library_sections ls
    WHERE ls.id = v_sec;

    UPDATE public.app_release_config cfg
    SET library_full_resync_cms_version = GREATEST(COALESCE(cfg.library_full_resync_cms_version, 0), v_new_cms)
    WHERE cfg.platform = 'android';

    PERFORM public._write_admin_audit_log(
        'delete_library_section',
        'library_section',
        v_sec,
        'حذف قسم مكتبة مخصص',
        jsonb_build_object(
            'deleted_items_count', v_deleted_items,
            'cms_revision', v_new_cms
        )
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'deleted_section_id', v_sec,
        'deleted_items_count', v_deleted_items,
        'cms_version', v_new_cms
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_delete_library_section(TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_delete_library_section(TEXT, BOOLEAN) TO authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 10. NEW RPC: `admin_export_library_json()`
--     Exports a single section or the entire cloud library as clean JSON ready
--     for offline editing and re-importing.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_export_library_json(
    p_section_id TEXT DEFAULT NULL,
    p_include_hidden BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
#variable_conflict use_column
DECLARE
    v_sec TEXT := NULLIF(LOWER(BTRIM(COALESCE(p_section_id, ''))), '');
    v_inc_hidden BOOLEAN := COALESCE(p_include_hidden, FALSE);
    v_sec_row RECORD;
    v_items JSONB := '[]'::jsonb;
    v_sections JSONB := '[]'::jsonb;
    v_content JSONB := '{}'::jsonb;
    v_total INTEGER := 0;
BEGIN
    IF NOT public.check_is_admin() THEN
        RAISE EXCEPTION 'Unauthorized: admin access required';
    END IF;

    IF v_sec IS NOT NULL THEN
        SELECT ls.* INTO v_sec_row
        FROM public.library_sections ls
        WHERE ls.id = v_sec;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Library section not found: %', v_sec;
        END IF;

        SELECT COALESCE(
            jsonb_agg(
                jsonb_build_object(
                    'id', li.id,
                    'title', li.title,
                    'subtitle', li.subtitle,
                    'content', li.content,
                    'source_ref', li.source_ref,
                    'sort_order', li.sort_order,
                    'is_visible', li.is_visible
                )
                ORDER BY li.sort_order, li.id
            ),
            '[]'::jsonb
        )
        INTO v_items
        FROM public.library_items li
        WHERE li.section_id = v_sec
          AND (v_inc_hidden OR li.is_visible = TRUE)
          AND li.subtitle <> '__builtin_hidden__';

        RETURN jsonb_build_object(
            'ok', TRUE,
            'mode', 'single_section',
            'section', jsonb_build_object(
                'id', v_sec_row.id,
                'title', v_sec_row.title,
                'icon_name', v_sec_row.icon_name,
                'color_hex', v_sec_row.color_hex,
                'sort_order', v_sec_row.sort_order,
                'is_visible', v_sec_row.is_visible
            ),
            'items', v_items,
            'total_items', jsonb_array_length(v_items),
            'exported_at', NOW()
        );
    END IF;

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id', ls.id,
                'title', ls.title,
                'icon_name', ls.icon_name,
                'color_hex', ls.color_hex,
                'sort_order', ls.sort_order,
                'is_visible', ls.is_visible
            )
            ORDER BY ls.sort_order, ls.id
        ),
        '[]'::jsonb
    )
    INTO v_sections
    FROM public.library_sections ls;

    SELECT COALESCE(jsonb_object_agg(grp.section_id, grp.items), '{}'::jsonb)
    INTO v_content
    FROM (
        SELECT
            li.section_id,
            jsonb_agg(
                jsonb_build_object(
                    'id', li.id,
                    'title', li.title,
                    'subtitle', li.subtitle,
                    'content', li.content,
                    'source_ref', li.source_ref,
                    'sort_order', li.sort_order,
                    'is_visible', li.is_visible
                )
                ORDER BY li.sort_order, li.id
            ) AS items
        FROM public.library_items li
        WHERE (v_inc_hidden OR li.is_visible = TRUE)
          AND li.subtitle <> '__builtin_hidden__'
        GROUP BY li.section_id
    ) grp;

    SELECT COUNT(*)
    INTO v_total
    FROM public.library_items li
    WHERE (v_inc_hidden OR li.is_visible = TRUE)
      AND li.subtitle <> '__builtin_hidden__';

    RETURN jsonb_build_object(
        'ok', TRUE,
        'mode', 'multi_section',
        'sections', v_sections,
        'content', v_content,
        'total_items', v_total,
        'exported_at', NOW()
    );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_export_library_json(TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_export_library_json(TEXT, BOOLEAN) TO authenticated, service_role;

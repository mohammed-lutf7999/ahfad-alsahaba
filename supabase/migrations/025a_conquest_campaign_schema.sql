-- ==============================================================================
-- 025a: Conquest Campaign («خريطة الفتوحات 2.5D») Schema & Hardened RLS
-- ==============================================================================
-- LOCAL MIGRATION (Gate 2) — Do NOT apply live until Gate 4 approval.
-- Strict Security Rules:
--   - SELECT-only RLS policy for authenticated users (own row).
--   - ZERO direct client INSERT / UPDATE / DELETE policies!
--   - All writes go exclusively through Idempotent SECURITY DEFINER RPCs in 025b.
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.conquest_campaign_progress (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    highest_chapter_unlocked INTEGER NOT NULL DEFAULT 1
        CHECK (highest_chapter_unlocked BETWEEN 1 AND 10),
    stage_stars JSONB NOT NULL DEFAULT '{}'::jsonb,       -- e.g. {"ch1_s1": 3, "ch1_s2": 2}
    stage_best_scores JSONB NOT NULL DEFAULT '{}'::jsonb, -- e.g. {"ch1_s1": 600}
    claimed_chests TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    unlocked_titles TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    unlocked_frames TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    unlocked_scrolls TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    processed_event_ids TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    total_campaign_stars INTEGER NOT NULL DEFAULT 0 CHECK (total_campaign_stars >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_conquest_campaign_total_stars
    ON public.conquest_campaign_progress (total_campaign_stars DESC);

ALTER TABLE public.conquest_campaign_progress ENABLE ROW LEVEL SECURITY;

-- Drop any overly permissive write policies if recreated
DROP POLICY IF EXISTS "Users can update their own conquest progress" ON public.conquest_campaign_progress;
DROP POLICY IF EXISTS "Users can modify their own conquest progress" ON public.conquest_campaign_progress;
DROP POLICY IF EXISTS "Users can read own conquest progress" ON public.conquest_campaign_progress;

-- SELECT-only policy: authenticated players can read their own progress row;
-- all mutations MUST execute through validated SECURITY DEFINER RPCs (025b).
CREATE POLICY "Users can read own conquest progress"
    ON public.conquest_campaign_progress
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

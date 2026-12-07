-- =============================================================================
-- MIGRATION: Storage bucket for promotion banners
--
-- Public read (customers see the banners). A user writes only inside its own
-- `<auth.uid()>/` folder.
--
-- Full write-up: documentation/promotions.md
-- =============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'promotions',
  'promotions',
  true,
  5242880, -- 5 MB
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/heic']
)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Promotion banners are readable" ON storage.objects;
CREATE POLICY "Promotion banners are readable"
  ON storage.objects
  FOR SELECT
  USING (bucket_id = 'promotions');

DROP POLICY IF EXISTS "Users can upload own promotion banners" ON storage.objects;
CREATE POLICY "Users can upload own promotion banners"
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'promotions'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users can delete own promotion banners" ON storage.objects;
CREATE POLICY "Users can delete own promotion banners"
  ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'promotions'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

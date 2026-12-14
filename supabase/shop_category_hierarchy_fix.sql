-- SASTIFY category hierarchy compatibility migration
-- Adds optional parent links used by the Shop category browser.
-- Safe to run repeatedly; existing category/product records are preserved.

ALTER TABLE public.shop_categories
  ADD COLUMN IF NOT EXISTS parent_id bigint
  REFERENCES public.shop_categories(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS shop_categories_parent_sort_idx
  ON public.shop_categories(parent_id, sort_order, name);

GRANT SELECT ON public.shop_categories TO anon, authenticated;
DROP POLICY IF EXISTS shop_categories_public_read ON public.shop_categories;
CREATE POLICY shop_categories_public_read
  ON public.shop_categories
  FOR SELECT
  TO anon, authenticated
  USING (is_active = true);

NOTIFY pgrst, 'reload schema';

SELECT id, name, slug, parent_id, image_url, sort_order, is_active
FROM public.shop_categories
WHERE is_active = true
ORDER BY sort_order ASC, name ASC;

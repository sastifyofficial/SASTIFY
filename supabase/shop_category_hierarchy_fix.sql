-- SASTIFY Shop catalog repair
-- Safe to run repeatedly. Preserves existing categories, products, sellers and orders.

-- Category tree support. Older installs may have a flat category table.
ALTER TABLE public.shop_categories
  ADD COLUMN IF NOT EXISTS parent_id bigint
  REFERENCES public.shop_categories(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS shop_categories_parent_sort_idx
  ON public.shop_categories(parent_id, sort_order, name);

-- Public catalogue permissions: public can read active categories and approved products only.
GRANT SELECT ON public.shop_categories TO anon, authenticated;
GRANT SELECT ON public.shop_products TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_sastify_owner() TO anon, authenticated;

ALTER TABLE public.shop_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shop_products ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS shop_categories_public_read ON public.shop_categories;
CREATE POLICY shop_categories_public_read
  ON public.shop_categories FOR SELECT TO anon, authenticated
  USING (is_active = true);

DROP POLICY IF EXISTS shop_products_public_catalog_read ON public.shop_products;
CREATE POLICY shop_products_public_catalog_read
  ON public.shop_products FOR SELECT TO anon, authenticated
  USING (status = 'approved');

-- The public seller directory exposes only approved shops and non-sensitive shop fields.
GRANT SELECT ON public.shop_public_sellers TO anon, authenticated;

NOTIFY pgrst, 'reload schema';

-- Verify catalogue readiness.
SELECT 'active_categories' AS item, count(*) AS total
FROM public.shop_categories WHERE is_active = true
UNION ALL
SELECT 'approved_products', count(*)
FROM public.shop_products WHERE status = 'approved'
UNION ALL
SELECT 'public_seller_shops', count(*)
FROM public.shop_public_sellers;

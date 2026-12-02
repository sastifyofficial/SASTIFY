-- SASTIFY public marketplace catalog access fix
-- Safe to run more than once. Does not change or delete any shop data.

-- Public visitors must be able to read active categories and approved products.
GRANT SELECT ON public.shop_categories TO anon, authenticated;
GRANT SELECT ON public.shop_products TO anon, authenticated;

-- Existing owner-management RLS policies call this helper.
-- Granting EXECUTE only allows RLS to evaluate ownership; it does not grant admin access.
GRANT EXECUTE ON FUNCTION public.is_sastify_owner() TO anon, authenticated;

ALTER TABLE public.shop_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shop_products ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS shop_categories_public_catalog_read ON public.shop_categories;
CREATE POLICY shop_categories_public_catalog_read
ON public.shop_categories
FOR SELECT
TO anon, authenticated
USING (is_active = true);

DROP POLICY IF EXISTS shop_products_public_catalog_read ON public.shop_products;
CREATE POLICY shop_products_public_catalog_read
ON public.shop_products
FOR SELECT
TO anon, authenticated
USING (status = 'approved');

NOTIFY pgrst, 'reload schema';

-- Check public catalogue records
SELECT 'active_categories' AS item, count(*) AS total
FROM public.shop_categories WHERE is_active = true
UNION ALL
SELECT 'approved_products', count(*)
FROM public.shop_products WHERE status = 'approved';

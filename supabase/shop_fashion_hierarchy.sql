-- SASTIFY hierarchical marketplace categories (safe to rerun)
ALTER TABLE public.shop_categories
  ADD COLUMN IF NOT EXISTS parent_id bigint REFERENCES public.shop_categories(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS shop_categories_parent_id_idx ON public.shop_categories(parent_id);
GRANT SELECT ON public.shop_categories TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.shop_categories TO authenticated;
DROP POLICY IF EXISTS shop_categories_public_read ON public.shop_categories;
CREATE POLICY shop_categories_public_read ON public.shop_categories FOR SELECT TO anon, authenticated USING (is_active = true OR public.is_sastify_owner());

-- Create/refresh the Fashion parent, then its gender branches and gender-specific product groups.
INSERT INTO public.shop_categories(name,slug,sort_order,description)
VALUES ('Fashion','fashion',1,'Fashion and clothing for men and women')
ON CONFLICT (slug) DO UPDATE SET name=EXCLUDED.name, description=EXCLUDED.description, sort_order=EXCLUDED.sort_order;

WITH fashion AS (SELECT id FROM public.shop_categories WHERE slug='fashion' LIMIT 1),
seed(name,slug,sort_order,description) AS (VALUES
 ('Man','fashion-man',1,'Men’s clothing, footwear and accessories'),
 ('Woman','fashion-woman',2,'Women’s clothing, footwear and accessories')
)
INSERT INTO public.shop_categories(name,slug,sort_order,description,parent_id)
SELECT seed.name,seed.slug,seed.sort_order,seed.description,fashion.id FROM seed CROSS JOIN fashion
ON CONFLICT (slug) DO UPDATE SET name=EXCLUDED.name,description=EXCLUDED.description,sort_order=EXCLUDED.sort_order,parent_id=EXCLUDED.parent_id;

WITH branches AS (
 SELECT id,slug FROM public.shop_categories WHERE slug IN ('fashion-man','fashion-woman')
), seed(parent_slug,name,slug,sort_order,description) AS (VALUES
 ('fashion-man','T-Shirts','men-t-shirts',1,'Men’s T-shirts'),
 ('fashion-man','Shirts','men-shirts',2,'Men’s shirts'),
 ('fashion-man','Panjabi','men-panjabi',3,'Men’s panjabi and traditional wear'),
 ('fashion-man','Jeans','men-jeans',4,'Men’s jeans'),
 ('fashion-man','Trousers','men-trousers',5,'Men’s trousers'),
 ('fashion-man','Hoodies & Sweatshirts','men-hoodies',6,'Men’s hoodies and sweatshirts'),
 ('fashion-man','Jackets & Coats','men-jackets',7,'Men’s jackets and coats'),
 ('fashion-man','Shorts','men-shorts',8,'Men’s shorts'),
 ('fashion-man','Underwear','men-underwear',9,'Men’s underwear and innerwear'),
 ('fashion-man','Shoes','men-shoes',10,'Men’s shoes and footwear'),
 ('fashion-man','Watches','men-watches',11,'Men’s watches'),
 ('fashion-man','Belts & Wallets','men-belts-wallets',12,'Men’s belts and wallets'),
 ('fashion-woman','Saree','women-saree',1,'Women’s sarees'),
 ('fashion-woman','Three Piece','women-three-piece',2,'Women’s three piece sets'),
 ('fashion-woman','Kurti','women-kurti',3,'Women’s kurtis'),
 ('fashion-woman','Tops','women-tops',4,'Women’s tops'),
 ('fashion-woman','Jeans & Trousers','women-jeans-trousers',5,'Women’s jeans and trousers'),
 ('fashion-woman','Dresses & Gowns','women-dresses',6,'Women’s dresses and gowns'),
 ('fashion-woman','Salwar & Kameez','women-salwar-kameez',7,'Women’s salwar kameez'),
 ('fashion-woman','Bras & Bralettes','women-bras',8,'Women’s bras and bralettes'),
 ('fashion-woman','Panties & Underwear','women-underwear',9,'Women’s panties and underwear'),
 ('fashion-woman','Nightwear','women-nightwear',10,'Women’s nightwear and sleepwear'),
 ('fashion-woman','Shoes','women-shoes',11,'Women’s shoes and footwear'),
 ('fashion-woman','Bags','women-bags',12,'Women’s bags'),
 ('fashion-woman','Watches & Jewellery','women-watches-jewellery',13,'Women’s watches and jewellery')
)
INSERT INTO public.shop_categories(name,slug,sort_order,description,parent_id)
SELECT seed.name,seed.slug,seed.sort_order,seed.description,branches.id
FROM seed JOIN branches ON branches.slug=seed.parent_slug
ON CONFLICT (slug) DO UPDATE SET name=EXCLUDED.name,description=EXCLUDED.description,sort_order=EXCLUDED.sort_order,parent_id=EXCLUDED.parent_id;

-- Keep other existing marketplace categories at the root level.
NOTIFY pgrst, 'reload schema';

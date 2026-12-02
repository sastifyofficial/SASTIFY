-- SASTIFY A-Z Marketplace Categories
-- Safe to run more than once. Existing category IDs and product links are preserved.

-- 1. Add category image and description fields if they do not exist.
ALTER TABLE public.shop_categories
  ADD COLUMN IF NOT EXISTS image_url text,
  ADD COLUMN IF NOT EXISTS description text,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

-- 2. Rename old default categories only when the new name/slug is not already used.
UPDATE public.shop_categories AS c
SET name = v.new_name,
    slug = v.new_slug,
    sort_order = v.sort_order,
    description = v.description,
    updated_at = now()
FROM (VALUES
  ('fashion', 'Fashion & Clothing', 'fashion-clothing', 1, 'Clothing, shoes, bags and fashion accessories'),
  ('electronics', 'Mobile & Electronics', 'mobile-electronics', 2, 'Phones, computers, gadgets and electronics'),
  ('home-living', 'Home & Kitchen', 'home-kitchen', 3, 'Furniture, kitchenware and household essentials'),
  ('beauty-care', 'Beauty & Personal Care', 'beauty-personal-care', 4, 'Skincare, cosmetics and personal care'),
  ('food-grocery', 'Grocery & Food', 'grocery-food', 5, 'Daily groceries, packaged food and essentials'),
  ('sports', 'Sports & Outdoors', 'sports-outdoors', 20, 'Sports, fitness and outdoor equipment')
) AS v(old_slug, new_name, new_slug, sort_order, description)
WHERE c.slug = v.old_slug
  AND NOT EXISTS (
    SELECT 1
    FROM public.shop_categories AS other
    WHERE other.id <> c.id
      AND (other.name = v.new_name OR other.slug = v.new_slug)
  );

-- 3. Add all missing categories.
-- ON CONFLICT without a target safely handles either the unique name or unique slug constraint.
INSERT INTO public.shop_categories (name, slug, sort_order, description)
SELECT v.name, v.slug, v.sort_order, v.description
FROM (VALUES
  ('Fashion & Clothing', 'fashion-clothing', 1, 'Clothing, shoes, bags and fashion accessories'),
  ('Mobile & Electronics', 'mobile-electronics', 2, 'Phones, computers, gadgets and electronics'),
  ('Home & Kitchen', 'home-kitchen', 3, 'Furniture, kitchenware and household essentials'),
  ('Beauty & Personal Care', 'beauty-personal-care', 4, 'Skincare, cosmetics and personal care'),
  ('Grocery & Food', 'grocery-food', 5, 'Daily groceries, packaged food and essentials'),
  ('Rice, Grains & Pulses', 'rice-grains-pulses', 6, 'Rice, paddy, wheat, lentils and grains'),
  ('Vegetables', 'vegetables', 7, 'Fresh seasonal vegetables'),
  ('Fruits', 'fruits', 8, 'Fresh local and imported fruits'),
  ('Spices & Masala', 'spices-masala', 9, 'Whole spices, powdered spices and masala'),
  ('Fish & Seafood', 'fish-seafood', 10, 'Fresh fish and seafood'),
  ('Meat & Poultry', 'meat-poultry', 11, 'Chicken, duck, eggs and meat products'),
  ('Cows & Cattle', 'cows-cattle', 12, 'Cows, bulls and cattle for farms and Qurbani'),
  ('Goats & Sheep', 'goats-sheep', 13, 'Goats and sheep'),
  ('Ducks & Chickens', 'ducks-chickens', 14, 'Ducks, chickens and other poultry birds'),
  ('Agriculture & Farming', 'agriculture-farming', 15, 'Seeds, fertilizer, tools and farming supplies'),
  ('Dairy & Eggs', 'dairy-eggs', 16, 'Milk, dairy products and eggs'),
  ('Baby & Kids', 'baby-kids', 17, 'Baby care, kids clothing and toys'),
  ('Toys & Games', 'toys-games', 18, 'Toys, games and entertainment'),
  ('Books & Stationery', 'books-stationery', 19, 'Books, school and office supplies'),
  ('Sports & Outdoors', 'sports-outdoors', 20, 'Sports, fitness and outdoor equipment'),
  ('Automotive', 'automotive', 21, 'Vehicle accessories, parts and tools'),
  ('Furniture', 'furniture', 22, 'Home, office and outdoor furniture'),
  ('Tools & Hardware', 'tools-hardware', 23, 'Tools, electrical and construction supplies'),
  ('Health & Wellness', 'health-wellness', 24, 'Personal wellness and everyday health products'),
  ('Pet Supplies', 'pet-supplies', 25, 'Pet food and animal care supplies'),
  ('Jewellery & Watches', 'jewellery-watches', 26, 'Jewellery, watches and accessories'),
  ('Bags & Luggage', 'bags-luggage', 27, 'Bags, backpacks and travel luggage'),
  ('Office & Business', 'office-business', 28, 'Office equipment and business supplies'),
  ('Art, Crafts & Hobbies', 'art-crafts-hobbies', 29, 'Craft supplies, art and hobby products'),
  ('Other Products', 'other-products', 99, 'Other products and miscellaneous items')
) AS v(name, slug, sort_order, description)
WHERE NOT EXISTS (
  SELECT 1
  FROM public.shop_categories AS existing
  WHERE existing.name = v.name OR existing.slug = v.slug
)
ON CONFLICT DO NOTHING;

-- 4. Allow the public shop to read categories; only the SASTIFY owner can manage them.
GRANT SELECT ON public.shop_categories TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.shop_categories TO authenticated;

DROP POLICY IF EXISTS shop_categories_owner ON public.shop_categories;
CREATE POLICY shop_categories_owner
ON public.shop_categories
FOR ALL
TO authenticated
USING (public.is_sastify_owner())
WITH CHECK (public.is_sastify_owner());

NOTIFY pgrst, 'reload schema';

-- 5. Confirm the categories now available.
SELECT id, name, slug, sort_order, image_url, is_active
FROM public.shop_categories
ORDER BY sort_order ASC, name ASC;


-- Public marketplace categories must be readable without signing in.
-- The existing owner-management RLS policy references this helper function.
-- Granting EXECUTE lets PostgREST evaluate applicable RLS policies; it does not grant table write access.
GRANT EXECUTE ON FUNCTION public.is_sastify_owner() TO anon, authenticated;
GRANT SELECT ON public.shop_categories TO anon, authenticated;
DROP POLICY IF EXISTS shop_categories_public_read ON public.shop_categories;
CREATE POLICY shop_categories_public_read
ON public.shop_categories
FOR SELECT
TO anon, authenticated
USING (is_active = true);

NOTIFY pgrst, 'reload schema';

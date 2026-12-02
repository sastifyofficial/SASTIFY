-- SASTIFY marketplace categories: admin-managed names, images and visibility.
-- Additive migration: preserves existing categories and product links.
alter table public.shop_categories
 add column if not exists image_url text,
 add column if not exists description text;
alter table public.shop_categories
 add column if not exists updated_at timestamptz not null default now();

update public.shop_categories set name='Fashion & Clothing' where slug='fashion';
update public.shop_categories set name='Mobile & Electronics' where slug='electronics';
update public.shop_categories set name='Home & Kitchen' where slug='home-living';
update public.shop_categories set name='Beauty & Personal Care' where slug='beauty-care';
update public.shop_categories set name='Grocery & Food' where slug='food-grocery';
update public.shop_categories set name='Sports & Outdoors' where slug='sports';
insert into public.shop_categories(name,slug,sort_order,description) values
('Fashion & Clothing','fashion-clothing',1,'Clothing, shoes, bags and fashion accessories'),
('Mobile & Electronics','mobile-electronics',2,'Phones, computers, gadgets and electronics'),
('Home & Kitchen','home-kitchen',3,'Furniture, kitchenware and household essentials'),
('Beauty & Personal Care','beauty-personal-care',4,'Skincare, cosmetics and personal care'),
('Grocery & Food','grocery-food',5,'Daily groceries, packaged food and essentials'),
('Rice, Grains & Pulses','rice-grains-pulses',6,'Rice, paddy, wheat, lentils and grains'),
('Vegetables','vegetables',7,'Fresh seasonal vegetables'),
('Fruits','fruits',8,'Fresh local and imported fruits'),
('Spices & Masala','spices-masala',9,'Whole spices, powdered spices and masala'),
('Fish & Seafood','fish-seafood',10,'Fresh fish and seafood'),
('Meat & Poultry','meat-poultry',11,'Chicken, duck, eggs and meat products'),
('Cows & Cattle','cows-cattle',12,'Cows, bulls and cattle for farms and Qurbani'),
('Goats & Sheep','goats-sheep',13,'Goats and sheep'),
('Ducks & Chickens','ducks-chickens',14,'Ducks, chickens and other poultry birds'),
('Agriculture & Farming','agriculture-farming',15,'Seeds, fertilizer, tools and farming supplies'),
('Dairy & Eggs','dairy-eggs',16,'Milk, dairy products and eggs'),
('Baby & Kids','baby-kids',17,'Baby care, kids clothing and toys'),
('Toys & Games','toys-games',18,'Toys, games and entertainment'),
('Books & Stationery','books-stationery',19,'Books, school and office supplies'),
('Sports & Outdoors','sports-outdoors',20,'Sports, fitness and outdoor equipment'),
('Automotive','automotive',21,'Vehicle accessories, parts and tools'),
('Furniture','furniture',22,'Home, office and outdoor furniture'),
('Tools & Hardware','tools-hardware',23,'Tools, electrical and construction supplies'),
('Health & Wellness','health-wellness',24,'Personal wellness and everyday health products'),
('Pet Supplies','pet-supplies',25,'Pet food and animal care supplies'),
('Jewellery & Watches','jewellery-watches',26,'Jewellery, watches and accessories'),
('Bags & Luggage','bags-luggage',27,'Bags, backpacks and travel luggage'),
('Office & Business','office-business',28,'Office equipment and business supplies'),
('Art, Crafts & Hobbies','art-crafts-hobbies',29,'Craft supplies, art and hobby products'),
('Other Products','other-products',99,'Other products and miscellaneous items')
on conflict(slug) do nothing;

grant select on public.shop_categories to anon, authenticated;
grant insert, update on public.shop_categories to authenticated;
drop policy if exists shop_categories_owner on public.shop_categories;
create policy shop_categories_owner on public.shop_categories for all to authenticated
using (public.is_sastify_owner()) with check (public.is_sastify_owner());
notify pgrst,'reload schema';

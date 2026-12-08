-- ============================================
-- Data Cleaning: fixes applied based on
-- 02_data_quality_assessment.sql findings
-- ============================================

-- Missing values disguised as empty strings -> convert to true NULL
UPDATE reviews SET review_comment_title = NULL WHERE review_comment_title = '';
UPDATE reviews SET review_comment_message = NULL WHERE review_comment_message = '';
UPDATE products SET product_category_name = NULL WHERE product_category_name = '';

-- Incorrect values: impossible date sequence (delivered before shipped)
-- Carrier date is unreliable for these 23 rows; nulled rather than guessed
UPDATE orders
SET order_delivered_carrier_date = NULL
WHERE order_delivered_customer_date < order_delivered_carrier_date;

-- Incorrect values: products with impossible zero dimensions/weight
UPDATE products SET product_weight_g = NULL WHERE product_weight_g = 0;
UPDATE products SET product_length_cm = NULL WHERE product_length_cm = 0;
UPDATE products SET product_height_cm = NULL WHERE product_height_cm = 0;
UPDATE products SET product_width_cm = NULL WHERE product_width_cm = 0;

-- Incorrect values: payments with invalid 0 installments (minimum valid value is 1)
UPDATE payments SET payment_installments = 1 WHERE payment_installments = 0;

-- Invalid records: add missing category translations (genuine gaps, not errors)
INSERT INTO category_translation (product_category_name, product_category_name_english)
VALUES
    ('portateis_cozinha_e_preparadores_de_alimentos', 'kitchen_portables_and_food_prep'),
    ('pc_gamer', 'gaming_pc');

-- Outliers: investigated and documented, NOT deleted (see assumptions.md)
-- Price, freight, delivery delay, and payment extremes were all confirmed
-- to be legitimate values, not data errors. Retained in dataset.

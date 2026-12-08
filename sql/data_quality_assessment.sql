-- ============================================
-- Data Quality Assessment
-- Run after loading all CSVs, before cleaning
-- ============================================

-- ---------- MISSING VALUES ----------

-- Orders: lifecycle date completeness
SELECT
    SUM(CASE WHEN order_id IS NULL THEN 1 ELSE 0 END) AS missing_order_id,
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END) AS missing_customer_id,
    SUM(CASE WHEN order_status IS NULL THEN 1 ELSE 0 END) AS missing_status,
    SUM(CASE WHEN order_purchase_timestamp IS NULL THEN 1 ELSE 0 END) AS missing_purchase_date,
    SUM(CASE WHEN order_approved_at IS NULL THEN 1 ELSE 0 END) AS missing_approved_date,
    SUM(CASE WHEN order_delivered_carrier_date IS NULL THEN 1 ELSE 0 END) AS missing_carrier_date,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS missing_delivered_date,
    SUM(CASE WHEN order_estimated_delivery_date IS NULL THEN 1 ELSE 0 END) AS missing_estimated_date
FROM orders;

-- Products: category and dimensions
SELECT
    SUM(CASE WHEN product_category_name IS NULL THEN 1 ELSE 0 END) AS missing_category,
    SUM(CASE WHEN product_weight_g IS NULL THEN 1 ELSE 0 END) AS missing_weight,
    SUM(CASE WHEN product_length_cm IS NULL THEN 1 ELSE 0 END) AS missing_length,
    SUM(CASE WHEN product_height_cm IS NULL THEN 1 ELSE 0 END) AS missing_height,
    SUM(CASE WHEN product_width_cm IS NULL THEN 1 ELSE 0 END) AS missing_width
FROM products;

-- Reviews: comment fields (IS NULL check only — see empty-string check below)
SELECT
    SUM(CASE WHEN review_comment_title IS NULL THEN 1 ELSE 0 END) AS missing_title,
    SUM(CASE WHEN review_comment_message IS NULL THEN 1 ELSE 0 END) AS missing_message,
    SUM(CASE WHEN review_score IS NULL THEN 1 ELSE 0 END) AS missing_score
FROM reviews;

-- Customers: location fields
SELECT
    SUM(CASE WHEN customer_city IS NULL THEN 1 ELSE 0 END) AS missing_city,
    SUM(CASE WHEN customer_state IS NULL THEN 1 ELSE 0 END) AS missing_state,
    SUM(CASE WHEN customer_zip_code_prefix IS NULL THEN 1 ELSE 0 END) AS missing_zip
FROM customers;

-- Finding: reviews showed 0 missing above — check for empty strings masking missing data
SELECT
    SUM(CASE WHEN review_comment_title = '' THEN 1 ELSE 0 END) AS empty_title,
    SUM(CASE WHEN review_comment_message = '' THEN 1 ELSE 0 END) AS empty_message,
    SUM(CASE WHEN review_comment_title IS NULL THEN 1 ELSE 0 END) AS null_title,
    SUM(CASE WHEN review_comment_message IS NULL THEN 1 ELSE 0 END) AS null_message
FROM reviews;
-- RESULT: empty_title=86890, empty_message=57742, null_title=0, null_message=0
-- Finding: missing values stored as '' instead of NULL

-- Full empty-string sweep across remaining text columns (all returned 0 — clean)
SELECT
    SUM(CASE WHEN customer_city = '' THEN 1 ELSE 0 END) AS empty_city,
    SUM(CASE WHEN customer_state = '' THEN 1 ELSE 0 END) AS empty_state
FROM customers;

SELECT
    SUM(CASE WHEN seller_city = '' THEN 1 ELSE 0 END) AS empty_city,
    SUM(CASE WHEN seller_state = '' THEN 1 ELSE 0 END) AS empty_state
FROM sellers;

SELECT SUM(CASE WHEN order_status = '' THEN 1 ELSE 0 END) AS empty_status FROM orders;

SELECT SUM(CASE WHEN payment_type = '' THEN 1 ELSE 0 END) AS empty_payment_type FROM payments;

SELECT
    SUM(CASE WHEN product_category_name = '' THEN 1 ELSE 0 END) AS empty_category_pt,
    SUM(CASE WHEN product_category_name_english = '' THEN 1 ELSE 0 END) AS empty_category_en
FROM category_translation;


-- ---------- DUPLICATE RECORDS ----------

SELECT order_id, COUNT(*) as cnt FROM orders GROUP BY order_id HAVING COUNT(*) > 1;
SELECT review_id, COUNT(*) as cnt FROM reviews GROUP BY review_id HAVING COUNT(*) > 1;
SELECT order_id, order_item_id, COUNT(*) as cnt FROM order_items GROUP BY order_id, order_item_id HAVING COUNT(*) > 1;

-- Legitimate repeat customers (not an error — confirms customer_unique_id logic)
SELECT customer_unique_id, COUNT(DISTINCT customer_id) as num_customer_ids
FROM customers
GROUP BY customer_unique_id
HAVING COUNT(DISTINCT customer_id) > 1
ORDER BY num_customer_ids DESC
LIMIT 10;


-- ---------- INCORRECT VALUES ----------

SELECT COUNT(*) AS negative_or_zero_price FROM order_items WHERE price <= 0;
SELECT COUNT(*) AS negative_or_zero_freight FROM order_items WHERE freight_value < 0;

SELECT COUNT(*) AS delivered_before_purchased
FROM orders WHERE order_delivered_customer_date < order_purchase_timestamp;

SELECT COUNT(*) AS approved_before_purchased
FROM orders WHERE order_approved_at < order_purchase_timestamp;

SELECT COUNT(*) AS delivered_before_shipped
FROM orders WHERE order_delivered_customer_date < order_delivered_carrier_date;
-- RESULT: 23 rows — physically impossible sequence

SELECT DISTINCT review_score FROM reviews ORDER BY review_score;

SELECT COUNT(*) AS invalid_dimensions
FROM products
WHERE product_weight_g <= 0 OR product_length_cm <= 0 OR product_height_cm <= 0 OR product_width_cm <= 0;
-- RESULT: 6 rows — zero weight/dimensions

SELECT COUNT(*) AS invalid_installments FROM payments WHERE payment_installments <= 0;
-- RESULT: 2 rows


-- ---------- INCONSISTENT FORMATS ----------

SELECT product_category_name, LENGTH(product_category_name) AS raw_length, LENGTH(TRIM(product_category_name)) AS trimmed_length
FROM category_translation
WHERE LENGTH(product_category_name) != LENGTH(TRIM(product_category_name));

SELECT product_category_name_english, LENGTH(product_category_name_english) AS raw_length, LENGTH(TRIM(product_category_name_english)) AS trimmed_length
FROM category_translation
WHERE LENGTH(product_category_name_english) != LENGTH(TRIM(product_category_name_english));

SELECT product_category_name, LENGTH(product_category_name) AS raw_length, LENGTH(TRIM(product_category_name)) AS trimmed_length
FROM products
WHERE product_category_name IS NOT NULL AND LENGTH(product_category_name) != LENGTH(TRIM(product_category_name));

SELECT DISTINCT customer_state FROM customers WHERE customer_state != UPPER(customer_state);
SELECT DISTINCT customer_city FROM customers WHERE customer_city != LOWER(customer_city) LIMIT 20;

SELECT DISTINCT product_category_name_english FROM category_translation ORDER BY product_category_name_english;
SELECT DISTINCT payment_type FROM payments;
SELECT DISTINCT order_status FROM orders;
-- All clean — no whitespace or casing inconsistencies found in MySQL


-- ---------- INVALID RECORDS (referential integrity) ----------

SELECT COUNT(*) AS orphaned_order_items
FROM order_items oi LEFT JOIN orders o ON oi.order_id = o.order_id WHERE o.order_id IS NULL;

SELECT COUNT(*) AS orphaned_products
FROM order_items oi LEFT JOIN products p ON oi.product_id = p.product_id WHERE p.product_id IS NULL;

SELECT COUNT(*) AS orphaned_orders
FROM orders o LEFT JOIN customers c ON o.customer_id = c.customer_id WHERE c.customer_id IS NULL;

SELECT COUNT(*) AS orphaned_sellers
FROM order_items oi LEFT JOIN sellers s ON oi.seller_id = s.seller_id WHERE s.seller_id IS NULL;

SELECT COUNT(*) AS orphaned_payments
FROM payments p LEFT JOIN orders o ON p.order_id = o.order_id WHERE o.order_id IS NULL;

SELECT COUNT(*) AS orphaned_reviews
FROM reviews r LEFT JOIN orders o ON r.order_id = o.order_id WHERE o.order_id IS NULL;

SELECT COUNT(*) AS products_unmatched_category
FROM products p LEFT JOIN category_translation ct ON p.product_category_name = ct.product_category_name
WHERE p.product_category_name IS NOT NULL AND ct.product_category_name IS NULL;
-- RESULT: 623 — see breakdown query below

SELECT DISTINCT p.product_category_name, COUNT(*) as num_products
FROM products p LEFT JOIN category_translation ct ON p.product_category_name = ct.product_category_name
WHERE p.product_category_name IS NOT NULL AND ct.product_category_name IS NULL
GROUP BY p.product_category_name
ORDER BY num_products DESC;
-- RESULT: 610 blank, 10 'portateis_cozinha_e_preparadores_de_alimentos', 3 'pc_gamer'


-- ---------- OUTLIERS ----------

SELECT MIN(price) AS min_price, MAX(price) AS max_price, AVG(price) AS avg_price, STDDEV(price) AS stddev_price
FROM order_items;

SELECT MIN(freight_value) AS min_freight, MAX(freight_value) AS max_freight, AVG(freight_value) AS avg_freight, STDDEV(freight_value) AS stddev_freight
FROM order_items;

SELECT COUNT(*) AS zero_freight_count FROM order_items WHERE freight_value = 0;

SELECT
    MIN(DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date)) AS min_delay_days,
    MAX(DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date)) AS max_delay_days,
    AVG(DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date)) AS avg_delay_days
FROM orders WHERE order_delivered_customer_date IS NOT NULL;

SELECT order_id, order_purchase_timestamp, order_delivered_customer_date, order_estimated_delivery_date,
       DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) AS delay_days
FROM orders WHERE order_delivered_customer_date IS NOT NULL ORDER BY delay_days ASC LIMIT 5;

SELECT order_id, order_purchase_timestamp, order_delivered_customer_date, order_estimated_delivery_date,
       DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) AS delay_days
FROM orders WHERE order_delivered_customer_date IS NOT NULL ORDER BY delay_days DESC LIMIT 5;

-- Checked for batch-timestamp artifact behind extreme delays — none found
SELECT order_delivered_customer_date, COUNT(*) as num_orders
FROM orders WHERE order_delivered_customer_date IS NOT NULL
GROUP BY order_delivered_customer_date HAVING COUNT(*) > 5 ORDER BY num_orders DESC LIMIT 10;

SELECT MIN(payment_value) AS min_payment, MAX(payment_value) AS max_payment, AVG(payment_value) AS avg_payment, STDDEV(payment_value) AS stddev_payment
FROM payments;

SELECT COUNT(*) AS zero_payment_count, payment_type FROM payments WHERE payment_value = 0 GROUP BY payment_type;

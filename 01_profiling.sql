
-- Olist Stage 2: Raw Data Profiling
-- Project: fluid-arc-515310-v1
-- Purpose: Validate row counts, order relationships,
-- ZIP coverage, and delivery-date completeness.

-- 1. Verify raw table row counts
SELECT 'orders' AS table_name, COUNT(*) AS row_count
FROM `fluid-arc-515310-v1.olist_raw.orders`
UNION ALL
SELECT 'customers', COUNT(*)
FROM `fluid-arc-515310-v1.olist_raw.customers`
UNION ALL
SELECT 'order_items', COUNT(*)
FROM `fluid-arc-515310-v1.olist_raw.order_items`
UNION ALL
SELECT 'payments', COUNT(*)
FROM `fluid-arc-515310-v1.olist_raw.payments`
UNION ALL
SELECT 'reviews', COUNT(*)
FROM `fluid-arc-515310-v1.olist_raw.reviews`
UNION ALL
SELECT 'products', COUNT(*)
FROM `fluid-arc-515310-v1.olist_raw.products`
UNION ALL
SELECT 'sellers', COUNT(*)
FROM `fluid-arc-515310-v1.olist_raw.sellers`
UNION ALL
SELECT 'geolocation', COUNT(*)
FROM `fluid-arc-515310-v1.olist_raw.geolocation`
UNION ALL
SELECT 'category', COUNT(*)
FROM `fluid-arc-515310-v1.olist_raw.category`;


-- 2. Verify cleaned ZIP-level geolocation table
SELECT
  COUNT(*) AS total_rows,
  COUNT(DISTINCT geolocation_zip_code_prefix) AS unique_zips
FROM `fluid-arc-515310-v1.olist_clean.geo_zip`;


-- 3A. Orders by status
SELECT
  order_status,
  COUNT(*) AS total_orders
FROM `fluid-arc-515310-v1.olist_raw.orders`
GROUP BY order_status
ORDER BY total_orders DESC;


-- 3B. Orders without matching order items
SELECT
  COUNT(*) AS orders_without_items
FROM `fluid-arc-515310-v1.olist_raw.orders` AS o
LEFT JOIN (
  SELECT DISTINCT order_id
  FROM `fluid-arc-515310-v1.olist_raw.order_items`
) AS i
ON o.order_id = i.order_id
WHERE i.order_id IS NULL;


-- 3C. Orders with multiple reviews and multiple payments
SELECT
  'multiple_reviews' AS check_type,
  COUNT(*) AS order_count
FROM (
  SELECT order_id
  FROM `fluid-arc-515310-v1.olist_raw.reviews`
  GROUP BY order_id
  HAVING COUNT(*) > 1
)

UNION ALL

SELECT
  'multiple_payments',
  COUNT(*)
FROM (
  SELECT order_id
  FROM `fluid-arc-515310-v1.olist_raw.payments`
  GROUP BY order_id
  HAVING COUNT(*) > 1
);


-- 4A. Customer ZIP prefixes missing from geo_zip
SELECT
  COUNT(DISTINCT c.customer_zip_code_prefix)
    AS missing_customer_zip_prefixes
FROM `fluid-arc-515310-v1.olist_raw.customers` AS c
LEFT JOIN `fluid-arc-515310-v1.olist_clean.geo_zip` AS g
  ON c.customer_zip_code_prefix = g.geolocation_zip_code_prefix
WHERE g.geolocation_zip_code_prefix IS NULL;


-- 4B. Seller ZIP prefixes missing from geo_zip
SELECT
  COUNT(DISTINCT s.seller_zip_code_prefix)
    AS missing_seller_zip_prefixes
FROM `fluid-arc-515310-v1.olist_raw.sellers` AS s
LEFT JOIN `fluid-arc-515310-v1.olist_clean.geo_zip` AS g
  ON s.seller_zip_code_prefix = g.geolocation_zip_code_prefix
WHERE g.geolocation_zip_code_prefix IS NULL;


-- 5. Delivery-date completeness by order status
SELECT
  order_status,
  COUNTIF(order_delivered_customer_date IS NULL)
    AS missing_delivery_date,
  COUNTIF(order_delivered_customer_date IS NOT NULL)
    AS available_delivery_date,
  COUNT(*) AS total_orders
FROM `fluid-arc-515310-v1.olist_raw.orders`
GROUP BY order_status
ORDER BY order_status;

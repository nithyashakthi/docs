
-- Olist Stage 3A: Clean data transformations
-- Dataset: olist_clean

-- 1. Create orders_clean
CREATE OR REPLACE TABLE
  `fluid-arc-515310-v1.olist_clean.orders_clean` AS
SELECT
  order_id,
  customer_id,
  order_status,
  order_purchase_timestamp,
  order_estimated_delivery_date,
  order_delivered_customer_date,
  TIMESTAMP_DIFF(
    order_delivered_customer_date,
    order_purchase_timestamp,
    DAY
  ) AS delivery_days,
  DATE_DIFF(
    DATE(order_delivered_customer_date),
    DATE(order_estimated_delivery_date),
    DAY
  ) AS delay_days,
  DATE(order_delivered_customer_date) >
    DATE(order_estimated_delivery_date) AS is_late
FROM `fluid-arc-515310-v1.olist_raw.orders`
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL;

-- Validate orders_clean and calculate delivery metrics
SELECT
  COUNT(*) AS total_orders,
  COUNT(DISTINCT order_id) AS unique_orders,
  ROUND(100.0 * COUNTIF(is_late) / COUNT(*), 2)
    AS late_share_percent,
  ROUND(AVG(delivery_days), 2) AS average_delivery_days,
  APPROX_QUANTILES(delivery_days, 100)[OFFSET(50)]
    AS median_delivery_days
FROM `fluid-arc-515310-v1.olist_clean.orders_clean`;


-- 2. Create reviews_latest
CREATE OR REPLACE TABLE
  `fluid-arc-515310-v1.olist_clean.reviews_latest` AS
SELECT *
FROM `fluid-arc-515310-v1.olist_raw.reviews`
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY order_id
  ORDER BY review_answer_timestamp DESC, review_id
) = 1;

-- Validate reviews_latest
SELECT
  COUNT(*) AS total_rows,
  COUNT(DISTINCT order_id) AS unique_orders
FROM `fluid-arc-515310-v1.olist_clean.reviews_latest`;


-- 3. Create payments_order
CREATE OR REPLACE TABLE
  `fluid-arc-515310-v1.olist_clean.payments_order` AS

WITH payment_summary AS (
  SELECT
    order_id,
    SUM(payment_value) AS total_payment,
    COUNT(*) AS payment_count,
    MAX(payment_installments) AS max_installments
  FROM `fluid-arc-515310-v1.olist_raw.payments`
  GROUP BY order_id
),

largest_payment AS (
  SELECT
    order_id,
    payment_type
  FROM `fluid-arc-515310-v1.olist_raw.payments`
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY order_id
    ORDER BY payment_value DESC, payment_sequential
  ) = 1
)

SELECT
  s.order_id,
  s.total_payment,
  s.payment_count,
  s.max_installments,
  l.payment_type AS largest_payment_type
FROM payment_summary AS s
LEFT JOIN largest_payment AS l
  ON s.order_id = l.order_id;

-- Validate payments_order
SELECT
  COUNT(*) AS total_rows,
  COUNT(DISTINCT order_id) AS unique_orders
FROM `fluid-arc-515310-v1.olist_clean.payments_order`;


-- 4. Create products_clean
CREATE OR REPLACE TABLE
  `fluid-arc-515310-v1.olist_clean.products_clean` AS
SELECT
  p.*,
  COALESCE(
    NULLIF(TRIM(t.string_field_1), ''),
    NULLIF(TRIM(p.product_category_name), ''),
    'Uncategorized'
  ) AS product_category_english
FROM `fluid-arc-515310-v1.olist_raw.products` AS p
LEFT JOIN `fluid-arc-515310-v1.olist_raw.category` AS t
  ON p.product_category_name = t.string_field_0;

-- Validate products_clean
SELECT
  COUNT(*) AS total_rows,
  COUNT(DISTINCT product_id) AS unique_products,
  COUNTIF(product_category_english = 'Uncategorized')
    AS uncategorized_products
FROM `fluid-arc-515310-v1.olist_clean.products_clean`;


-- 5. Final unique-key validation
SELECT
  'orders_clean' AS table_name,
  COUNT(*) AS total_rows,
  COUNT(DISTINCT order_id) AS unique_keys
FROM `fluid-arc-515310-v1.olist_clean.orders_clean`

UNION ALL

SELECT
  'reviews_latest',
  COUNT(*),
  COUNT(DISTINCT order_id)
FROM `fluid-arc-515310-v1.olist_clean.reviews_latest`

UNION ALL

SELECT
  'payments_order',
  COUNT(*),
  COUNT(DISTINCT order_id)
FROM `fluid-arc-515310-v1.olist_clean.payments_order`

UNION ALL

SELECT
  'products_clean',
  COUNT(*),
  COUNT(DISTINCT product_id)
FROM `fluid-arc-515310-v1.olist_clean.products_clean`;

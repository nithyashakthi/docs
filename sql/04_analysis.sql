
-- ============================================================
-- OLIST E-COMMERCE ANALYSIS
-- Stage 4: Business Analysis
-- Dataset: fluid-arc-515310-v1.olist_dw
--
-- Business question:
-- Why do customers leave bad reviews, and how much revenue
-- is associated with late deliveries?
--
-- Delivery analysis includes delivered orders with a
-- non-null actual delivery date.
-- Revenue is product item price, excluding freight.
-- ============================================================


-- ============================================================
-- QUERY 1: MONTHLY BUSINESS TREND
-- Metrics: delivered orders, revenue, late rate,
-- average delivery days, month-over-month revenue change.
-- Period: January 2017 to August 2018.
-- ============================================================

WITH monthly_metrics AS (
  SELECT
    DATE_TRUNC(DATE(order_purchase_timestamp), MONTH) AS month,
    COUNT(*) AS delivered_orders,
    SUM(item_price_total) AS revenue,
    ROUND(100 * AVG(CAST(is_late AS INT64)), 2) AS late_rate_percent,
    ROUND(AVG(delivery_days), 2) AS avg_delivery_days
  FROM `fluid-arc-515310-v1.olist_dw.fact_orders`
  WHERE order_status = 'delivered'
    AND order_delivered_customer_date IS NOT NULL
    AND DATE(order_purchase_timestamp)
      BETWEEN DATE '2017-01-01' AND DATE '2018-08-31'
  GROUP BY month
),
monthly_with_previous AS (
  SELECT
    *,
    LAG(revenue) OVER (ORDER BY month) AS previous_month_revenue
  FROM monthly_metrics
)
SELECT
  month,
  delivered_orders,
  ROUND(revenue, 2) AS revenue,
  late_rate_percent,
  avg_delivery_days,
  ROUND(revenue - previous_month_revenue, 2) AS revenue_change,
  ROUND(
    100 * SAFE_DIVIDE(
      revenue - previous_month_revenue,
      previous_month_revenue
    ), 2
  ) AS revenue_change_percent
FROM monthly_with_previous
ORDER BY month;


-- ============================================================
-- QUERY 2: STATE-WISE DELIVERY PERFORMANCE
-- Minimum 500 eligible delivered orders per state.
-- ============================================================

WITH state_metrics AS (
  SELECT
    c.customer_state,
    COUNT(*) AS delivered_orders,
    ROUND(
      100 * AVG(CAST(f.is_late AS INT64)), 2
    ) AS late_rate_percent,
    ROUND(AVG(f.delivery_days), 2) AS avg_delivery_days
  FROM `fluid-arc-515310-v1.olist_dw.fact_orders` f
  JOIN `fluid-arc-515310-v1.olist_dw.dim_customer` c
    ON f.customer_id = c.customer_id
  WHERE f.order_status = 'delivered'
    AND f.order_delivered_customer_date IS NOT NULL
  GROUP BY c.customer_state
  HAVING COUNT(*) >= 500
),
ranked_states AS (
  SELECT
    *,
    RANK() OVER (ORDER BY late_rate_percent DESC) AS late_rate_rank
  FROM state_metrics
)
SELECT
  customer_state,
  delivered_orders,
  late_rate_percent,
  avg_delivery_days,
  late_rate_rank
FROM ranked_states
WHERE late_rate_rank <= 5
ORDER BY late_rate_rank;


-- ============================================================
-- QUERY 3: LATE DELIVERY VS CUSTOMER SATISFACTION
-- Compares average review score, low-review percentage,
-- revenue, and revenue share for late and on-time orders.
-- Low reviews = review score <= 2.
-- ============================================================

WITH delivery_groups AS (
  SELECT
    IF(is_late, 'Late', 'On-time') AS delivery_group,
    COUNT(*) AS delivered_orders,
    ROUND(AVG(review_score), 2) AS avg_review_score,
    ROUND(
      100 * SAFE_DIVIDE(
        COUNTIF(review_score <= 2),
        COUNTIF(review_score IS NOT NULL)
      ), 2
    ) AS low_review_percent,
    SUM(item_price_total) AS revenue
  FROM `fluid-arc-515310-v1.olist_dw.fact_orders`
  WHERE order_status = 'delivered'
    AND order_delivered_customer_date IS NOT NULL
  GROUP BY delivery_group
)
SELECT
  delivery_group,
  delivered_orders,
  avg_review_score,
  low_review_percent,
  ROUND(revenue, 2) AS revenue,
  ROUND(
    100 * SAFE_DIVIDE(revenue, SUM(revenue) OVER ()), 2
  ) AS revenue_share_percent
FROM delivery_groups
ORDER BY delivery_group;


-- ============================================================
-- QUERY 4: DELIVERY DELAY BANDS VS REVIEW SCORE
-- Classifies orders by how early or late they were delivered.
-- ============================================================

SELECT
  CASE
    WHEN delay_days < -7 THEN 'Early >7 days'
    WHEN delay_days BETWEEN -7 AND -1 THEN 'Early 1-7 days'
    WHEN delay_days = 0 THEN 'On time'
    WHEN delay_days BETWEEN 1 AND 3 THEN 'Late 1-3 days'
    WHEN delay_days BETWEEN 4 AND 7 THEN 'Late 4-7 days'
    WHEN delay_days > 7 THEN 'Late >7 days'
  END AS delay_band,
  COUNT(*) AS delivered_orders,
  ROUND(AVG(review_score), 2) AS avg_review_score
FROM `fluid-arc-515310-v1.olist_dw.fact_orders`
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND delay_days IS NOT NULL
GROUP BY delay_band
ORDER BY
  CASE delay_band
    WHEN 'Early >7 days' THEN 1
    WHEN 'Early 1-7 days' THEN 2
    WHEN 'On time' THEN 3
    WHEN 'Late 1-3 days' THEN 4
    WHEN 'Late 4-7 days' THEN 5
    WHEN 'Late >7 days' THEN 6
  END;


-- ============================================================
-- QUERY 5: SELLER DELIVERY PERFORMANCE
-- Only sellers with at least 30 delivered orders.
-- First aggregate items by seller and order to avoid
-- multiplying order-level metrics across item rows.
-- RANK preserves ties at the 10th position.
-- ============================================================

WITH seller_order_metrics AS (
  SELECT
    seller_id,
    order_id,
    SUM(price) AS seller_order_revenue
  FROM `fluid-arc-515310-v1.olist_dw.fact_order_items`
  GROUP BY seller_id, order_id
),
seller_metrics AS (
  SELECT
    s.seller_id,
    COUNT(*) AS delivered_orders,
    ROUND(
      100 * AVG(CAST(f.is_late AS INT64)), 2
    ) AS late_rate_percent,
    ROUND(SUM(s.seller_order_revenue), 2) AS revenue,
    ROUND(AVG(f.review_score), 2) AS avg_review_score
  FROM seller_order_metrics s
  JOIN `fluid-arc-515310-v1.olist_dw.fact_orders` f
    ON s.order_id = f.order_id
  WHERE f.order_status = 'delivered'
    AND f.order_delivered_customer_date IS NOT NULL
  GROUP BY s.seller_id
  HAVING COUNT(*) >= 30
),
ranked_sellers AS (
  SELECT
    *,
    RANK() OVER (ORDER BY late_rate_percent DESC) AS late_rate_rank
  FROM seller_metrics
)
SELECT
  seller_id,
  delivered_orders,
  late_rate_percent,
  revenue,
  avg_review_score,
  late_rate_rank
FROM ranked_sellers
WHERE late_rate_rank <= 10
ORDER BY late_rate_rank, seller_id;


-- ============================================================
-- QUERY 6: CATEGORY REVENUE AND CUSTOMER EXPERIENCE
-- Revenue is calculated at item level.
-- Late and low-review shares use distinct order counts
-- within each category to avoid duplicate order counting.
-- ============================================================

WITH category_metrics AS (
  SELECT
    p.product_category_english AS category,
    SUM(i.price) AS revenue,
    COUNT(DISTINCT i.order_id) AS delivered_orders,
    COUNT(DISTINCT IF(f.is_late, i.order_id, NULL))
      AS late_orders,
    COUNT(DISTINCT IF(f.review_score <= 2, i.order_id, NULL))
      AS low_review_orders,
    COUNT(DISTINCT IF(f.review_score IS NOT NULL, i.order_id, NULL))
      AS reviewed_orders
  FROM `fluid-arc-515310-v1.olist_dw.fact_order_items` i
  JOIN `fluid-arc-515310-v1.olist_dw.fact_orders` f
    ON i.order_id = f.order_id
  JOIN `fluid-arc-515310-v1.olist_dw.dim_product` p
    ON i.product_id = p.product_id
  WHERE f.order_status = 'delivered'
    AND f.order_delivered_customer_date IS NOT NULL
  GROUP BY category
)
SELECT
  category,
  ROUND(revenue, 2) AS revenue,
  delivered_orders,
  ROUND(
    100 * SAFE_DIVIDE(late_orders, delivered_orders), 2
  ) AS late_share_percent,
  ROUND(
    100 * SAFE_DIVIDE(low_review_orders, reviewed_orders), 2
  ) AS low_review_share_percent
FROM category_metrics
ORDER BY revenue DESC
LIMIT 10;

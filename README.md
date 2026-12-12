# Olist E-commerce Project — Data Rules

## 1. Raw Data
- Preserve all original CSV files.
- Perform cleaning and transformations on separate copies or derived tables.
- Never delete records directly from the raw datasets.

## 2. Orders and Delivery
- Use delivered orders with valid actual customer delivery dates for delivery-time and delay analysis.
- Exclude the 8 delivered orders missing actual delivery dates from delay metrics.
- Define late delivery using dates only:
  `delivered_date > estimated_delivery_date`.
- Retain orders without item records in the raw orders table.
- Exclude orders without item records from item-level revenue analysis (775 orders; zero delivered orders affected).

## 3. Customers
- Use `customer_unique_id` to identify actual customers and analyze repeat purchases.
- Preserve records with unmatched customer ZIP prefixes (157 unique prefixes).

## 4. Order Items and Revenue
- Aggregate item price and freight to order level for order-level analysis.
- Count items and distinct sellers at order level.
- Retain item-level data for seller and product-category analysis.
- Do not directly join unaggregated items, payments, and reviews, as this can multiply rows and inflate revenue.

## 5. Payments
- Aggregate payment value and payment count at order level.
- Record the largest payment type as the representative payment type.
- Preserve the original payments table.

## 6. Reviews
- Use the latest review per order based on `review_answer_timestamp` for order-level review analysis.
- Preserve the original reviews table.
- Evidence: 547 orders have multiple reviews; 202 have different scores.
- No missing answer timestamps or tied latest timestamps were found in these 547 orders.

## 7. Products and Categories
- Retain products with missing categories; label them `Uncategorized`.
- Preserve original Portuguese category names when English translations are unavailable.
- Two categories have no English translation.

## 8. Geolocation
- Screen coordinates using the project's selected Brazil bounding box:
  latitude -34 to 6; longitude -74 to -28.
- Treat flagged coordinates as suspicious under this screening rule, not automatically proven errors.
- Exclude the 31 flagged rows from the derived geolocation table.
- Aggregate using median latitude and longitude per ZIP prefix.
- Result: 19,011 ZIP prefixes; ZIP prefix is unique.
- Preserve customer and seller records with unmatched ZIP prefixes. Leave their geolocation and distance unavailable.
- Missing coverage: 157 customer ZIP prefixes and 7 seller ZIP prefixes.

## 9. Time Period
- Use January 2017 through August 2018 for full-month trend comparisons.
- Treat the beginning and ending partial months separately.

## 10. Revenue Interpretation
- Describe revenue associated with late orders as revenue exposed or associated with late deliveries.
- Do not describe it as actual financial loss without evidence of refunds, cancellations, or lost sales.

  ### Payment completeness

One order (`bfbd0f9bdef84302105ad712db648a6c`) has no matching payment record. This order is retained in the order-level analysis. Payment data is joined using a LEFT JOIN, and missing payment values remain NULL rather than being replaced with zero.


## Validation

The star schema was validated using BigQuery.

### Table row counts

| Table | Rows |
|---|---:|
| dim_date | 852 |
| dim_customer | 99,441 |
| dim_seller | 3,095 |
| dim_product | 32,951 |
| fact_orders | 99,441 |
| fact_order_items | 112,650 |

### Data quality checks

- `fact_orders` contains 99,441 rows and 99,441 unique order IDs, with no duplicate orders.
- `fact_order_items` contains 112,650 unique order items.
- Total item price and freight values match the corresponding raw `order_items` table totals.
- 555 order items across 494 orders have missing geographical distances because some customer or seller coordinates are unavailable.
- The four investigated ZIP prefixes (18243, 78131, 83252, 95130) account for only one missing-distance item on the customer side and none on the seller side.
- Distance statistics: minimum 0 km, median approximately 431.59 km, and maximum approximately 3,579.35 km.
- No calculated item distances exceed 4,500 km.

### Validation conclusion

All six star schema tables passed their expected row-count checks. Financial totals were preserved during the transformations, and missing geographical coordinates were retained as NULL rather than being artificially filled.

## Business Analysis & Key Findings

The analysis uses delivered orders with a recorded actual delivery date. Revenue represents product item prices, excluding freight.

### 1. Monthly Business Trends
- Revenue increased from R$111.8K in January 2017 to R$838.6K in August 2018.
- November 2017 recorded the highest monthly revenue at R$987.6K.
- The late-delivery rate peaked at 18.96% in March 2018.
- Average delivery time improved to 7.29 days by August 2018.

### 2. State-wise Delivery Performance
- MA recorded the highest late-delivery rate at 17.43% among states with at least 500 delivered orders.
- PA had the longest average delivery time at 23.32 days.
- RJ had 12,350 delivered orders and a 12.11% late-delivery rate.

### 3. Delivery Performance & Customer Satisfaction
- Late orders had an average review score of 2.27, compared with 4.29 for on-time orders.
- 62.42% of reviewed late orders received scores of 1 or 2, compared with 9.27% of reviewed on-time orders.
- Late orders represented R$985.9K, or 7.46% of delivered product revenue.

### 4. Delivery Delay Impact
- Orders delivered more than 7 days early had an average review score of 4.32.
- Orders delivered 1–3 days late averaged 3.29.
- Orders delivered 4–7 days late averaged 2.10.
- Orders delivered more than 7 days late averaged only 1.70.

### 5. Seller Performance
- The highest-ranked seller had a late-delivery rate of 32.56%.
- Multiple sellers with at least 30 delivered orders had late rates above 20%.
- These sellers are potential candidates for further fulfillment and shipping investigation.

### 6. Product Category Performance
- Health & beauty was the highest-revenue category at R$1.23M.
- Watches & gifts ranked second at R$1.17M.
- Bed & bath table had the highest low-review share among the top 10 categories at 16.03%.

### Overall Business Conclusion
Delivery delays are strongly associated with lower customer satisfaction. The analysis identifies states, sellers, and product categories that warrant further investigation, while monthly trends show that delivery performance improved toward the end of the study period.

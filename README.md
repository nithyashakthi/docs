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

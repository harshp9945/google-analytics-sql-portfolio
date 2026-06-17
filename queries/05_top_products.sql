-- ================================================================
-- Q05: Top Products by Revenue and Units Sold
-- ================================================================
-- Business question:
--   Which products are our best sellers, and which have the
--   highest cart abandonment rate after being viewed?
--
-- What we're doing:
--   GA4 stores product data in the items repeated struct.
--   UNNEST(items) flattens this so we can aggregate per product.
--
--   We track each product through view_item → add_to_cart →
--   purchase to compute an item-level conversion rate.
--   A product with high views but low add-to-cart suggests a
--   pricing or content problem worth investigating.
-- ================================================================

WITH item_events AS (

    SELECT
        i.item_name,
        i.item_brand,
        i.item_category,
        i.price                                             AS item_price,
        e.event_name,
        i.quantity
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` e,
         -- UNNEST flattens the items array — one row per item per event
         UNNEST(e.items) AS i
    WHERE e.event_name IN ('view_item', 'add_to_cart', 'purchase')
      AND i.item_name IS NOT NULL

),

product_metrics AS (

    SELECT
        item_name,
        item_brand,
        item_category,
        ROUND(AVG(item_price), 2)                           AS avg_price,
        -- Views, cart adds, and purchases per product
        COUNTIF(event_name = 'view_item')                   AS item_views,
        COUNTIF(event_name = 'add_to_cart')                 AS cart_adds,
        SUM(CASE WHEN event_name = 'purchase'
            THEN quantity ELSE 0 END)                       AS units_sold,
        SUM(CASE WHEN event_name = 'purchase'
            THEN quantity * item_price ELSE 0 END)          AS total_revenue
    FROM item_events
    GROUP BY item_name, item_brand, item_category

)

SELECT
    item_name,
    item_brand,
    item_category,
    avg_price,
    item_views,
    cart_adds,
    units_sold,
    ROUND(total_revenue, 2)                                 AS total_revenue,
    -- View-to-cart rate: what % of viewers add to cart?
    ROUND(cart_adds * 100.0 / NULLIF(item_views, 0), 1)    AS view_to_cart_pct,
    -- Cart-to-purchase rate: what % of cart adds lead to purchase?
    ROUND(units_sold * 100.0 / NULLIF(cart_adds, 0), 1)    AS cart_to_purchase_pct,
    RANK() OVER (ORDER BY total_revenue DESC)               AS revenue_rank
FROM product_metrics
WHERE item_views >= 5    -- filter out data noise from single-view items
ORDER BY total_revenue DESC
LIMIT 25;

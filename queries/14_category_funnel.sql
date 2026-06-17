-- ================================================================
-- Q14: Product Category Funnel Analysis
-- ================================================================
-- Business question:
--   Which product categories have the highest view-to-purchase
--   conversion, and which are leaking users after cart add?
--
-- What we're doing:
--   We track each item category through the shopping funnel:
--   view_item → add_to_cart → purchase.
--
--   UNNEST(items) flattens the items array so we can work with
--   individual products. item_category comes directly from the
--   GA4 items struct — no joins needed.
--
--   Categories with high cart-add rates but low purchase rates
--   signal checkout friction specific to those products
--   (e.g. price shock at checkout, shipping cost surprises).
-- ================================================================

WITH category_funnel AS (

    SELECT
        COALESCE(i.item_category, 'Unknown')    AS category,
        e.event_name,
        i.quantity,
        i.price
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` e,
         UNNEST(e.items) AS i
    WHERE e.event_name IN ('view_item', 'add_to_cart', 'purchase')
      AND i.item_category IS NOT NULL

)

SELECT
    category,
    COUNTIF(event_name = 'view_item')                           AS item_views,
    COUNTIF(event_name = 'add_to_cart')                         AS cart_adds,
    SUM(CASE WHEN event_name = 'purchase' THEN quantity ELSE 0 END) AS units_purchased,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN quantity * price ELSE 0 END), 2)                   AS category_revenue,
    -- View to cart conversion
    ROUND(COUNTIF(event_name = 'add_to_cart') * 100.0
        / NULLIF(COUNTIF(event_name = 'view_item'), 0), 1)      AS view_to_cart_pct,
    -- Cart to purchase conversion
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN quantity ELSE 0 END) * 100.0
        / NULLIF(COUNTIF(event_name = 'add_to_cart'), 0), 1)    AS cart_to_purchase_pct,
    -- Overall view to purchase conversion
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN quantity ELSE 0 END) * 100.0
        / NULLIF(COUNTIF(event_name = 'view_item'), 0), 1)      AS overall_conversion_pct,
    RANK() OVER (ORDER BY SUM(CASE WHEN event_name = 'purchase'
        THEN quantity * price ELSE 0 END) DESC)                 AS revenue_rank
FROM category_funnel
GROUP BY category
HAVING COUNTIF(event_name = 'view_item') >= 10
ORDER BY category_revenue DESC;

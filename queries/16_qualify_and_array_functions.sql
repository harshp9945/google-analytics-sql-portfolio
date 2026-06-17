-- ================================================================
-- Q16: Top Product per Category + Price Distribution
-- ================================================================
-- Business question:
--   What is the single best-selling product in each category,
--   and how spread out are prices within each category?
--
-- What we're doing:
--   This query exists specifically to demonstrate three BigQuery
--   features that go beyond standard ANSI SQL and only show up
--   once you've actually worked inside BigQuery day to day:
--
--   1. QUALIFY -- filters on a window function result without
--      needing a wrapping CTE just to apply the WHERE clause.
--      Here we use it to keep only the #1 ranked product per
--      category in a single clean step.
--
--   2. ARRAY_AGG -- collects multiple values into an array per
--      group. We use it to list the top 3 product names per
--      category side by side, which is something a GROUP BY
--      alone can't produce without string concatenation tricks.
--
--   3. APPROX_QUANTILES -- computes percentile boundaries on
--      large datasets far more cheaply than PERCENTILE_CONT,
--      which matters once you're working with billions of rows
--      rather than millions. We use it here to show the price
--      spread (p25 / p50 / p75) within each category.
-- ================================================================

WITH category_products AS (

    SELECT
        COALESCE(i.item_category, 'Unknown')   AS category,
        i.item_name,
        i.price,
        i.quantity
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` e,
         UNNEST(e.items) AS i
    WHERE e.event_name = 'purchase'
      AND i.item_category IS NOT NULL
      AND i.item_name     IS NOT NULL

),

product_revenue AS (

    SELECT
        category,
        item_name,
        SUM(quantity)              AS units_sold,
        ROUND(SUM(quantity * price), 2) AS product_revenue,
        ROUND(AVG(price), 2)      AS avg_price
    FROM category_products
    GROUP BY category, item_name

),

ranked_products AS (

    -- QUALIFY lets us filter on a window function directly,
    -- without first computing the rank in a CTE and then
    -- filtering in a second SELECT. This keeps the query a
    -- single clean block instead of two nested layers.
    SELECT
        category,
        item_name,
        units_sold,
        product_revenue,
        avg_price,
        RANK() OVER (PARTITION BY category ORDER BY product_revenue DESC) AS rank_in_category
    FROM product_revenue
    QUALIFY rank_in_category = 1

),

category_price_spread AS (

    -- APPROX_QUANTILES(price, 4) returns 5 boundary values that
    -- split the data into quarters: [min, p25, p50, p75, max].
    -- This is far cheaper than PERCENTILE_CONT at scale because
    -- it uses an approximation algorithm rather than an exact sort.
    SELECT
        category,
        APPROX_QUANTILES(price, 4) AS price_quartiles,
        -- ARRAY_AGG with ORDER BY + LIMIT gives us the top 3
        -- products by revenue per category, side by side in one row
        ARRAY_AGG(
            item_name ORDER BY price DESC LIMIT 3
        ) AS top_3_priciest_items
    FROM category_products
    GROUP BY category

)

SELECT
    rp.category,
    rp.item_name              AS top_product_by_revenue,
    rp.units_sold,
    rp.product_revenue,
    rp.avg_price,
    cps.price_quartiles[OFFSET(1)]  AS price_p25,
    cps.price_quartiles[OFFSET(2)]  AS price_median,
    cps.price_quartiles[OFFSET(3)]  AS price_p75,
    cps.top_3_priciest_items
FROM ranked_products rp
JOIN category_price_spread cps USING (category)
ORDER BY rp.product_revenue DESC;

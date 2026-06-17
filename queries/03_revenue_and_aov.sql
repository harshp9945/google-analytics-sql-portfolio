-- ================================================================
-- Q03: Revenue, Transactions, and AOV by Month
-- ================================================================
-- Business question:
--   How is revenue trending month over month, and is our
--   average order value growing or declining?
--
-- What we're doing:
--   Purchase revenue in GA4 is stored in ecommerce.purchase_revenue.
--   We aggregate at purchase event level (one row per transaction)
--   and roll up to monthly totals.
--
--   transaction_id is used to deduplicate -- GA4 can sometimes fire
--   the purchase event more than once for the same transaction due
--   to page refreshes or tracking issues. COUNT(DISTINCT ...) on
--   transaction_id gives the true transaction count.
--
--   MoM growth uses LAG() with NULLIF to prevent divide-by-zero
--   on the first month.
--
-- Fix note: the ecommerce struct in this dataset only contains
-- total_item_quantity, purchase_revenue_in_usd, and purchase_revenue.
-- There is no shipping or tax field, so those columns are removed.
-- ================================================================

WITH purchases AS (

    SELECT
        FORMAT_DATE('%Y-%m', PARSE_DATE('%Y%m%d', event_date)) AS month,
        ecommerce.transaction_id                                AS transaction_id,
        ecommerce.purchase_revenue                              AS revenue
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    WHERE event_name = 'purchase'
      -- Guard against null or zero-revenue purchase events
      AND ecommerce.purchase_revenue > 0
      AND ecommerce.transaction_id IS NOT NULL

),

monthly AS (

    SELECT
        month,
        -- Deduplicate on transaction_id in case of duplicate events
        COUNT(DISTINCT transaction_id)          AS transactions,
        ROUND(SUM(revenue), 2)                  AS gross_revenue,
        ROUND(AVG(revenue), 2)                  AS avg_order_value
    FROM purchases
    GROUP BY month

)

SELECT
    month,
    transactions,
    gross_revenue,
    avg_order_value,
    -- Month-over-month revenue growth
    ROUND(
        (gross_revenue - LAG(gross_revenue) OVER (ORDER BY month))
        / NULLIF(LAG(gross_revenue) OVER (ORDER BY month), 0)
        * 100,
    1) AS mom_revenue_growth_pct,
    -- Running cumulative revenue
    ROUND(SUM(gross_revenue) OVER (ORDER BY month ROWS UNBOUNDED PRECEDING), 2)
        AS cumulative_revenue
FROM monthly
ORDER BY month;

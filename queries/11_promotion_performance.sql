-- ================================================================
-- Q11: Promotion and Campaign Performance
-- ================================================================
-- Business question:
--   Which promotions are driving the most engagement and revenue,
--   and what is the conversion rate from promotion view to purchase?
--
-- What we're doing:
--   GA4 fires view_promotion when a user sees a promo banner,
--   and select_promotion when they click it. The promotion_name
--   is stored in event_params.
--
--   We track the full promo funnel: impression → click → purchase.
--   A high impression-to-click rate but low click-to-purchase
--   suggests the landing page after the promo isn't converting.
-- ================================================================

WITH promo_events AS (

    SELECT
        user_pseudo_id,
        event_name,
        -- Extract promotion name from event_params
        (SELECT ep.value.string_value
         FROM UNNEST(event_params) AS ep
         WHERE ep.key = 'promotion_name'
         LIMIT 1)                          AS promotion_name,
        ecommerce.purchase_revenue         AS revenue,
        ecommerce.transaction_id           AS transaction_id
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    WHERE event_name IN ('view_promotion', 'select_promotion', 'purchase')

),

promo_metrics AS (

    SELECT
        COALESCE(promotion_name, '(not set)')   AS promotion_name,
        COUNTIF(event_name = 'view_promotion')  AS impressions,
        COUNTIF(event_name = 'select_promotion') AS clicks,
        COUNT(DISTINCT CASE WHEN event_name = 'purchase'
            THEN transaction_id END)            AS transactions,
        ROUND(SUM(CASE WHEN event_name = 'purchase'
            THEN revenue ELSE 0 END), 2)        AS attributed_revenue
    FROM promo_events
    GROUP BY promotion_name

)

SELECT
    promotion_name,
    impressions,
    clicks,
    transactions,
    attributed_revenue,
    -- Click-through rate from promotion impression
    ROUND(clicks * 100.0 / NULLIF(impressions, 0), 2)          AS ctr_pct,
    -- Conversion rate from click to purchase
    ROUND(transactions * 100.0 / NULLIF(clicks, 0), 2)         AS click_to_purchase_pct,
    -- Revenue per impression (efficiency metric)
    ROUND(attributed_revenue / NULLIF(impressions, 0), 4)      AS revenue_per_impression
FROM promo_metrics
WHERE impressions >= 10    -- filter noise
ORDER BY attributed_revenue DESC;

-- ================================================================
-- Q10: Geographic Revenue Analysis
-- ================================================================
-- Business question:
--   Which countries and regions drive the most revenue,
--   and where are we under-indexed given traffic volume?
--
-- What we're doing:
--   GA4 automatically populates geo.country and geo.region
--   from IP geolocation. We combine user volume, conversion,
--   and revenue per country to give marketing a clear picture
--   of where to focus international efforts.
--
--   Revenue per user by country is more actionable than total
--   revenue — a small country with high revenue per user may
--   warrant more investment than a large country with low conversion.
-- ================================================================

WITH geo_events AS (

    SELECT
        COALESCE(geo.country, 'Unknown')    AS country,
        COALESCE(geo.region, 'Unknown')     AS region,
        user_pseudo_id,
        event_name,
        ecommerce.purchase_revenue          AS revenue,
        ecommerce.transaction_id            AS transaction_id
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    WHERE geo.country IS NOT NULL

)

SELECT
    country,
    COUNT(DISTINCT user_pseudo_id)                              AS total_users,
    ROUND(COUNT(DISTINCT user_pseudo_id) * 100.0
        / SUM(COUNT(DISTINCT user_pseudo_id)) OVER (), 1)      AS user_share_pct,
    COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN transaction_id END)                                AS transactions,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END), 2)                           AS total_revenue,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END) * 100.0
        / NULLIF(SUM(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END)) OVER (), 0), 1)              AS revenue_share_pct,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END)
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2)        AS revenue_per_user,
    ROUND(COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN user_pseudo_id END) * 100.0
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2)        AS purchase_rate_pct,
    RANK() OVER (ORDER BY SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END) DESC)                         AS revenue_rank
FROM geo_events
GROUP BY country
HAVING COUNT(DISTINCT user_pseudo_id) >= 10
ORDER BY total_revenue DESC
LIMIT 20;

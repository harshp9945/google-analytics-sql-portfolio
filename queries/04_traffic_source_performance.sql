-- ================================================================
-- Q04: Traffic Source Performance
-- ================================================================
-- Business question:
--   Which channels are driving the most users, sessions,
--   and revenue — and which have the best conversion rates?
--
-- What we're doing:
--   GA4 stores traffic source in traffic_source (for the user's
--   first touch) and collected_traffic_source (per-session).
--   We use traffic_source.medium and traffic_source.source which
--   reflects the acquisition channel.
--
--   Combining sessions, purchasers, and revenue per channel gives
--   marketing a clear picture of which channels to invest in
--   (high conversion + high revenue) vs deprioritise
--   (high volume + low conversion).
-- ================================================================

WITH session_source AS (

    SELECT
        user_pseudo_id,
        -- First-touch traffic source attributes
        COALESCE(traffic_source.medium, '(none)')   AS medium,
        COALESCE(traffic_source.source, '(direct)') AS source,
        COALESCE(traffic_source.name, '(none)')     AS campaign,
        event_name,
        ecommerce.purchase_revenue                  AS revenue,
        ecommerce.transaction_id                    AS transaction_id
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`

),

channel_metrics AS (

    SELECT
        medium,
        source,
        COUNT(DISTINCT user_pseudo_id)                          AS total_users,
        COUNT(DISTINCT CASE WHEN event_name = 'session_start'
            THEN CONCAT(user_pseudo_id, source) END)            AS sessions,
        COUNT(DISTINCT CASE WHEN event_name = 'purchase'
            THEN user_pseudo_id END)                            AS purchasers,
        COUNT(DISTINCT CASE WHEN event_name = 'purchase'
            THEN transaction_id END)                            AS transactions,
        ROUND(SUM(CASE WHEN event_name = 'purchase'
            THEN revenue ELSE 0 END), 2)                        AS total_revenue
    FROM session_source
    GROUP BY medium, source

)

SELECT
    medium,
    source,
    total_users,
    sessions,
    purchasers,
    transactions,
    total_revenue,
    -- Purchase conversion rate = purchasers / total users in that channel
    ROUND(purchasers * 100.0 / NULLIF(total_users, 0), 2)  AS purchase_rate_pct,
    -- Revenue per user — key metric for channel ROI comparison
    ROUND(total_revenue / NULLIF(total_users, 0), 2)        AS revenue_per_user,
    RANK() OVER (ORDER BY total_revenue DESC)               AS revenue_rank
FROM channel_metrics
WHERE total_users >= 10   -- exclude noise from single-user channels
ORDER BY total_revenue DESC;

-- ================================================================
-- Q15: Executive KPI Summary Dashboard Query
-- ================================================================
-- Business question:
--   What are the top-line numbers leadership needs every week?
--
-- What we're doing:
--   A single query that produces all headline KPIs in one pass:
--   users, sessions, revenue, conversion rate, AOV, and engagement.
--
--   This is the kind of query that powers a weekly executive
--   dashboard — run once, outputs everything in a clean format
--   that can be dropped into a BI tool with minimal transformation.
--
--   We use conditional aggregation (SUM(CASE WHEN...)) to compute
--   multiple metrics in a single table scan rather than joining
--   multiple subqueries. On 4M+ events this makes a real
--   difference to query cost and speed.
-- ================================================================

WITH all_events AS (

    SELECT
        user_pseudo_id,
        event_name,
        ecommerce.purchase_revenue      AS revenue,
        ecommerce.transaction_id        AS transaction_id,
        (SELECT ep.value.int_value
         FROM UNNEST(event_params) AS ep
         WHERE ep.key = 'ga_session_id'
         LIMIT 1)                       AS session_id,
        (SELECT ep.value.int_value
         FROM UNNEST(event_params) AS ep
         WHERE ep.key = 'session_engaged'
         LIMIT 1)                       AS session_engaged
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`

)

SELECT

    -- Traffic metrics
    COUNT(DISTINCT user_pseudo_id)                              AS total_users,
    COUNT(DISTINCT CONCAT(user_pseudo_id,
        CAST(session_id AS STRING)))                            AS total_sessions,
    ROUND(COUNT(DISTINCT CONCAT(user_pseudo_id,
        CAST(session_id AS STRING))) * 1.0
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2)        AS sessions_per_user,

    -- Engagement
    ROUND(SUM(CASE WHEN session_engaged = 1 THEN 1 ELSE 0 END)
        * 100.0 / NULLIF(COUNT(DISTINCT CONCAT(user_pseudo_id,
        CAST(session_id AS STRING))), 0), 1)                   AS engagement_rate_pct,

    -- Funnel
    COUNT(DISTINCT CASE WHEN event_name = 'view_item'
        THEN user_pseudo_id END)                                AS product_viewers,
    COUNT(DISTINCT CASE WHEN event_name = 'add_to_cart'
        THEN user_pseudo_id END)                                AS cart_adders,
    COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN user_pseudo_id END)                                AS purchasers,

    -- Revenue
    COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN transaction_id END)                                AS transactions,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END), 2)                           AS total_revenue,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END)
        / NULLIF(COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN transaction_id END), 0), 2)                       AS avg_order_value,

    -- Conversion rates
    ROUND(COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN user_pseudo_id END) * 100.0
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2)        AS overall_conversion_pct,
    ROUND(COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN user_pseudo_id END) * 100.0
        / NULLIF(COUNT(DISTINCT CASE WHEN event_name = 'add_to_cart'
        THEN user_pseudo_id END), 0), 2)                       AS cart_conversion_pct,

    -- Revenue per user (key efficiency metric)
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END)
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2)        AS revenue_per_user

FROM all_events;

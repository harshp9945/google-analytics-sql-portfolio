-- ================================================================
-- Q07: Device and Platform Analysis
-- ================================================================
-- Business question:
--   Which devices do our users shop on, and which convert best?
--   Are we losing mobile users at checkout?
--
-- What we're doing:
--   GA4 populates device.category (desktop/mobile/tablet) and
--   device.operating_system automatically from user agent data.
--   We compare conversion rates and AOV across devices to find
--   where UX investment would have the most impact.
--
--   A large gap between mobile traffic share and mobile revenue
--   share is a classic signal that the mobile checkout experience
--   needs work.
-- ================================================================

WITH device_events AS (

    SELECT
        device.category                         AS device_category,
        device.operating_system                 AS os,
        device.web_info.browser                 AS browser,
        user_pseudo_id,
        event_name,
        ecommerce.purchase_revenue              AS revenue,
        ecommerce.transaction_id                AS transaction_id
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    WHERE device.category IS NOT NULL

)

SELECT
    device_category,
    COUNT(DISTINCT user_pseudo_id)                              AS total_users,
    -- Traffic share by device
    ROUND(COUNT(DISTINCT user_pseudo_id) * 100.0
        / SUM(COUNT(DISTINCT user_pseudo_id)) OVER (), 1)      AS user_share_pct,
    COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN user_pseudo_id END)                                AS purchasers,
    COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN transaction_id END)                                AS transactions,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END), 2)                           AS total_revenue,
    -- Revenue share by device
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END) * 100.0
        / NULLIF(SUM(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END)) OVER (), 0), 1)              AS revenue_share_pct,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END)
        / NULLIF(COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN transaction_id END), 0), 2)                       AS avg_order_value,
    -- Conversion rate: purchasers / all users on that device
    ROUND(COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN user_pseudo_id END) * 100.0
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2)        AS purchase_rate_pct
FROM device_events
GROUP BY device_category
ORDER BY total_users DESC;

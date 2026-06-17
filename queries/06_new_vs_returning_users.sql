-- ================================================================
-- Q06: New vs Returning User Behaviour
-- ================================================================
-- Business question:
--   Do returning users convert better than new users, and
--   how does their revenue contribution differ?
--
-- What we're doing:
--   GA4's first_visit event fires only on a user's first session.
--   We use this to classify each user as new or returning,
--   then compare their conversion and revenue metrics.
--
--   This matters for marketing budget allocation: if returning
--   users convert 3x better, retention campaigns may have
--   better ROI than acquisition campaigns.
-- ================================================================

WITH user_type AS (

    SELECT
        user_pseudo_id,
        -- A user is 'New' if they fired first_visit in this period
        MAX(CASE WHEN event_name = 'first_visit' THEN 1 ELSE 0 END) AS is_new_user
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    GROUP BY user_pseudo_id

),

user_activity AS (

    SELECT
        e.user_pseudo_id,
        ut.is_new_user,
        e.event_name,
        e.ecommerce.purchase_revenue    AS revenue,
        e.ecommerce.transaction_id      AS transaction_id
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` e
    JOIN user_type ut USING (user_pseudo_id)

)

SELECT
    CASE WHEN is_new_user = 1 THEN 'New User' ELSE 'Returning User' END AS user_type,
    COUNT(DISTINCT user_pseudo_id)                                       AS total_users,
    COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN user_pseudo_id END)                                         AS purchasers,
    COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN transaction_id END)                                         AS transactions,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END), 2)                                     AS total_revenue,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END)
        / NULLIF(COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN transaction_id END), 0), 2)                                 AS avg_order_value,
    ROUND(COUNT(DISTINCT CASE WHEN event_name = 'purchase'
        THEN user_pseudo_id END) * 100.0
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2)                 AS purchase_rate_pct,
    ROUND(SUM(CASE WHEN event_name = 'purchase'
        THEN revenue ELSE 0 END)
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2)                 AS revenue_per_user
FROM user_activity
GROUP BY is_new_user
ORDER BY is_new_user DESC;

-- ================================================================
-- Q02: E-Commerce Purchase Funnel
-- ================================================================
-- Business question:
--   Where are users dropping off between landing and purchase,
--   and how big is each drop-off?
--
-- What we're doing:
--   GA4 fires specific events at each stage of the purchase funnel.
--   We count unique users who fired each event, then compute the
--   drop-off rate between stages.
--
--   Funnel stages (in order):
--     1. session_start    → entered the site
--     2. view_item        → viewed a product page
--     3. add_to_cart      → added something to cart
--     4. begin_checkout   → started checkout
--     5. add_payment_info → entered payment details
--     6. purchase         → completed the transaction
--
--   The conversion rate from session_start → purchase is the
--   headline metric. Each intermediate drop-off tells product
--   and UX where to focus optimisation efforts.
-- ================================================================

WITH funnel_events AS (

    SELECT
        user_pseudo_id,
        -- Flag each user for each funnel stage they reached
        MAX(CASE WHEN event_name = 'session_start'    THEN 1 ELSE 0 END) AS reached_session,
        MAX(CASE WHEN event_name = 'view_item'        THEN 1 ELSE 0 END) AS reached_view_item,
        MAX(CASE WHEN event_name = 'add_to_cart'      THEN 1 ELSE 0 END) AS reached_add_to_cart,
        MAX(CASE WHEN event_name = 'begin_checkout'   THEN 1 ELSE 0 END) AS reached_checkout,
        MAX(CASE WHEN event_name = 'add_payment_info' THEN 1 ELSE 0 END) AS reached_payment,
        MAX(CASE WHEN event_name = 'purchase'         THEN 1 ELSE 0 END) AS reached_purchase
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    GROUP BY user_pseudo_id

),

funnel_counts AS (

    SELECT
        SUM(reached_session)     AS sessions,
        SUM(reached_view_item)   AS viewed_item,
        SUM(reached_add_to_cart) AS added_to_cart,
        SUM(reached_checkout)    AS began_checkout,
        SUM(reached_payment)     AS added_payment,
        SUM(reached_purchase)    AS purchased
    FROM funnel_events

)

-- Unpivot into rows for clean presentation
SELECT stage, users,
    ROUND(users * 100.0 / MAX(users) OVER (), 1)    AS pct_of_top,
    ROUND(users * 100.0 / LAG(users) OVER (ORDER BY stage_order), 1) AS step_conversion_pct
FROM (
    SELECT 1 AS stage_order, 'session_start'    AS stage, sessions     AS users FROM funnel_counts UNION ALL
    SELECT 2,                'view_item',                  viewed_item           FROM funnel_counts UNION ALL
    SELECT 3,                'add_to_cart',                added_to_cart         FROM funnel_counts UNION ALL
    SELECT 4,                'begin_checkout',             began_checkout        FROM funnel_counts UNION ALL
    SELECT 5,                'add_payment_info',           added_payment         FROM funnel_counts UNION ALL
    SELECT 6,                'purchase',                   purchased             FROM funnel_counts
)
ORDER BY stage_order;

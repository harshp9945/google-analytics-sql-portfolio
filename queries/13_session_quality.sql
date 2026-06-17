-- ================================================================
-- Q13: Session Quality and Engagement Depth
-- ================================================================
-- Business question:
--   How deeply are users engaging with the site, and does
--   session depth correlate with purchase likelihood?
--
-- What we're doing:
--   We measure session quality through three lenses:
--   1. Page depth (how many pages per session)
--   2. Engagement time (milliseconds from user_engagement events)
--   3. Scroll depth (whether the user scrolled)
--
--   We then split sessions into quality tiers and compare
--   purchase rates. This tells product which engagement
--   improvements are most likely to lift conversion.
--
--   engagement_time_msec is stored in event_params as an int_value
--   for user_engagement events.
-- ================================================================

WITH session_events AS (

    SELECT
        user_pseudo_id,
        (SELECT ep.value.int_value
         FROM UNNEST(event_params) AS ep
         WHERE ep.key = 'ga_session_id'
         LIMIT 1)                              AS session_id,
        event_name,
        -- engagement_time in ms only exists on user_engagement events
        (SELECT ep.value.int_value
         FROM UNNEST(event_params) AS ep
         WHERE ep.key = 'engagement_time_msec'
         LIMIT 1)                              AS engagement_time_msec,
        ecommerce.purchase_revenue             AS revenue
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`

),

session_metrics AS (

    SELECT
        user_pseudo_id,
        session_id,
        COUNTIF(event_name = 'page_view')           AS pages_viewed,
        COUNTIF(event_name = 'scroll')              AS scroll_events,
        SUM(COALESCE(engagement_time_msec, 0))      AS total_engagement_ms,
        MAX(CASE WHEN event_name = 'purchase' THEN 1 ELSE 0 END) AS converted,
        SUM(CASE WHEN event_name = 'purchase' THEN revenue ELSE 0 END) AS session_revenue
    FROM session_events
    WHERE session_id IS NOT NULL
    GROUP BY user_pseudo_id, session_id

),

session_quality AS (

    SELECT
        *,
        CASE
            WHEN pages_viewed >= 5 AND total_engagement_ms >= 60000 THEN 'High Engagement'
            WHEN pages_viewed >= 2 AND total_engagement_ms >= 10000 THEN 'Medium Engagement'
            ELSE 'Low Engagement'
        END AS quality_tier
    FROM session_metrics

)

SELECT
    quality_tier,
    COUNT(*)                                            AS total_sessions,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1) AS pct_of_sessions,
    ROUND(AVG(pages_viewed), 1)                         AS avg_pages,
    ROUND(AVG(total_engagement_ms) / 1000, 0)           AS avg_engagement_sec,
    SUM(converted)                                      AS purchases,
    ROUND(SUM(converted) * 100.0 / COUNT(*), 2)         AS purchase_rate_pct,
    ROUND(SUM(session_revenue), 2)                      AS total_revenue,
    ROUND(AVG(CASE WHEN converted = 1
        THEN session_revenue END), 2)                   AS avg_order_value
FROM session_quality
GROUP BY quality_tier
ORDER BY avg_pages DESC;

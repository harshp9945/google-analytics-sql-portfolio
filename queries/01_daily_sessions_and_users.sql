-- ================================================================
-- Q01: Daily Sessions, Users, and Engagement Overview
-- ================================================================
-- Business question:
--   How many users and sessions are we getting each day,
--   and how engaged are they?
--
-- What we're doing:
--   GA4 tracks every user interaction as an event. Sessions start
--   with a session_start event and engagement is measured via
--   user_engagement events. We extract session_id from event_params
--   using UNNEST -- this is the core GA4 pattern you'll use in
--   almost every query.
--
--   user_pseudo_id is GA4's anonymous user identifier (cookie-based).
--   We use it as a proxy for unique users since user_id is only
--   populated when users are logged in.
--
--   engaged_session_event in event_params = 1 means the session
--   met Google's engagement threshold (10+ seconds, 2+ pages,
--   or a conversion event).
--
-- Fix note: the first version of this query tried to GROUP BY a
-- column that was itself built from a subquery aggregation, which
-- BigQuery doesn't allow. The fix is to extract session_id in its
-- own CTE first, then group on it as a plain column afterwards.
-- ================================================================

WITH session_base AS (

    -- Extract session_id and engagement flag via UNNEST.
    -- No aggregation happens yet -- that's the next step.
    SELECT
        e.event_date,
        e.user_pseudo_id,
        (SELECT ep.value.int_value
         FROM UNNEST(e.event_params) AS ep
         WHERE ep.key = 'ga_session_id'
         LIMIT 1)                                       AS session_id,
        (SELECT ep.value.int_value
         FROM UNNEST(e.event_params) AS ep
         WHERE ep.key = 'session_engaged'
         LIMIT 1)                                       AS session_engaged
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` e

),

session_rollup AS (

    -- session_id is now a plain column, so GROUP BY works cleanly
    SELECT
        event_date,
        user_pseudo_id,
        session_id,
        MAX(session_engaged) AS is_engaged
    FROM session_base
    WHERE session_id IS NOT NULL
    GROUP BY event_date, user_pseudo_id, session_id

)

SELECT
    event_date                                          AS date,
    COUNT(DISTINCT user_pseudo_id)                      AS unique_users,
    COUNT(DISTINCT CONCAT(user_pseudo_id, CAST(session_id AS STRING)))
                                                        AS total_sessions,
    ROUND(COUNT(DISTINCT CONCAT(user_pseudo_id, CAST(session_id AS STRING))) * 1.0
        / NULLIF(COUNT(DISTINCT user_pseudo_id), 0), 2) AS sessions_per_user,
    SUM(is_engaged)                                     AS engaged_sessions,
    ROUND(SUM(is_engaged) * 100.0
        / NULLIF(COUNT(DISTINCT CONCAT(user_pseudo_id, CAST(session_id AS STRING))), 0), 1)
                                                        AS engagement_rate_pct
FROM session_rollup
GROUP BY event_date
ORDER BY event_date;

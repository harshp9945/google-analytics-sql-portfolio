-- ================================================================
-- Q08: Weekly User Cohort Retention
-- ================================================================
-- Business question:
--   What percentage of users who visited in week 1 came back
--   in subsequent weeks?
--
-- What we're doing:
--   We define cohorts by the week of a user's first_visit event.
--   We then track whether those users returned in subsequent weeks
--   by looking for any event in those later weeks.
--
--   This is the same cohort retention pattern used in gaming
--   (D1/D7/D30 retention) but applied to weekly web analytics.
--   The underlying SQL logic is identical — only the time
--   granularity changes.
--
--   PARSE_DATE converts GA4's YYYYMMDD string format to a DATE
--   so we can use DATE_TRUNC and DATE_DIFF cleanly.
-- ================================================================

WITH user_first_week AS (

    SELECT
        user_pseudo_id,
        DATE_TRUNC(
            MIN(PARSE_DATE('%Y%m%d', event_date)),
            WEEK
        ) AS cohort_week
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    WHERE event_name = 'first_visit'
    GROUP BY user_pseudo_id

),

user_activity_weeks AS (

    SELECT DISTINCT
        user_pseudo_id,
        DATE_TRUNC(PARSE_DATE('%Y%m%d', event_date), WEEK) AS activity_week
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`

),

cohort_activity AS (

    SELECT
        f.cohort_week,
        DATE_DIFF(a.activity_week, f.cohort_week, WEEK) AS week_number,
        COUNT(DISTINCT a.user_pseudo_id)                 AS active_users
    FROM user_first_week f
    JOIN user_activity_weeks a USING (user_pseudo_id)
    WHERE a.activity_week >= f.cohort_week
    GROUP BY f.cohort_week, week_number

),

cohort_sizes AS (

    SELECT cohort_week, active_users AS cohort_size
    FROM cohort_activity
    WHERE week_number = 0

)

SELECT
    FORMAT_DATE('%Y-%m-%d', ca.cohort_week)     AS cohort_week,
    ca.week_number,
    ca.active_users,
    cs.cohort_size,
    ROUND(ca.active_users * 100.0
        / cs.cohort_size, 1)                    AS retention_pct
FROM cohort_activity ca
JOIN cohort_sizes cs USING (cohort_week)
WHERE ca.week_number <= 8    -- track up to 8 weeks post-acquisition
ORDER BY ca.cohort_week, ca.week_number;

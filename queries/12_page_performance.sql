-- ================================================================
-- Q12: Page Performance Analysis
-- ================================================================
-- Business question:
--   Which pages get the most traffic, and which pages are most
--   commonly the last page before a purchase?
--
-- What we're doing:
--   GA4's page_view event fires on every page load. The page
--   title and location are stored in event_params.
--
--   We extract page_title for readability and group by it to
--   find top pages. We also find which pages immediately precede
--   purchase events — these are the highest-value pages for
--   conversion optimisation.
--
--   page_referrer tells us where users came from before each
--   page — useful for understanding navigation paths.
-- ================================================================

WITH page_views AS (

    SELECT
        user_pseudo_id,
        event_timestamp,
        -- Extract page title from event_params
        (SELECT ep.value.string_value
         FROM UNNEST(event_params) AS ep
         WHERE ep.key = 'page_title'
         LIMIT 1)                          AS page_title,
        (SELECT ep.value.string_value
         FROM UNNEST(event_params) AS ep
         WHERE ep.key = 'page_location'
         LIMIT 1)                          AS page_location
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    WHERE event_name = 'page_view'

),

page_metrics AS (

    SELECT
        COALESCE(page_title, '(no title)')  AS page_title,
        COUNT(*)                            AS total_views,
        COUNT(DISTINCT user_pseudo_id)      AS unique_viewers
    FROM page_views
    WHERE page_title IS NOT NULL
    GROUP BY page_title

),

-- Find pages that appeared just before a purchase
pre_purchase_pages AS (

    SELECT
        pv.page_title,
        COUNT(*)    AS times_before_purchase
    FROM page_views pv
    JOIN `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` e
        ON  pv.user_pseudo_id   = e.user_pseudo_id
        -- Page view happened within 60 seconds before the purchase
        AND e.event_timestamp   BETWEEN pv.event_timestamp
                                    AND pv.event_timestamp + 60000000
        AND e.event_name        = 'purchase'
    GROUP BY pv.page_title

)

SELECT
    pm.page_title,
    pm.total_views,
    pm.unique_viewers,
    COALESCE(pp.times_before_purchase, 0)           AS times_before_purchase,
    ROUND(pm.total_views * 100.0
        / SUM(pm.total_views) OVER (), 2)           AS traffic_share_pct,
    RANK() OVER (ORDER BY pm.total_views DESC)      AS traffic_rank
FROM page_metrics pm
LEFT JOIN pre_purchase_pages pp USING (page_title)
WHERE pm.total_views >= 20
ORDER BY pm.total_views DESC
LIMIT 20;

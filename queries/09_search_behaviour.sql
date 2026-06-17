-- ================================================================
-- Q09: On-Site Search Behaviour and Conversion
-- ================================================================
-- Business question:
--   What are users searching for, and do searchers convert
--   better than non-searchers?
--
-- What we're doing:
--   The view_search_results event fires when a user searches.
--   The search term is stored in event_params with key 'search_term'.
--   We extract it with UNNEST and aggregate to find top search terms.
--
--   We also compare conversion rates between users who searched
--   vs those who didn't — searchers typically show higher intent
--   and often convert at 2-3x the rate of non-searchers.
--   If they don't, the search results page needs improvement.
-- ================================================================

WITH search_terms AS (

    SELECT
        user_pseudo_id,
        -- Extract search term from the event_params repeated struct
        (SELECT ep.value.string_value
         FROM UNNEST(event_params) AS ep
         WHERE ep.key = 'search_term'
         LIMIT 1)  AS search_term
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
    WHERE event_name = 'view_search_results'

),

top_searches AS (

    SELECT
        LOWER(TRIM(search_term))    AS search_term,
        COUNT(*)                    AS search_count,
        COUNT(DISTINCT user_pseudo_id) AS unique_searchers
    FROM search_terms
    WHERE search_term IS NOT NULL
      AND TRIM(search_term) != ''
    GROUP BY LOWER(TRIM(search_term))
    HAVING COUNT(*) >= 3

),

searcher_conversion AS (

    -- Did users who searched eventually purchase?
    SELECT
        'Searched'  AS user_segment,
        COUNT(DISTINCT st.user_pseudo_id) AS users,
        COUNT(DISTINCT CASE WHEN e.event_name = 'purchase'
            THEN e.user_pseudo_id END)    AS purchasers,
        ROUND(SUM(CASE WHEN e.event_name = 'purchase'
            THEN e.ecommerce.purchase_revenue ELSE 0 END), 2) AS revenue
    FROM search_terms st
    LEFT JOIN `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` e
        USING (user_pseudo_id)

    UNION ALL

    SELECT
        'Did Not Search',
        COUNT(DISTINCT e.user_pseudo_id),
        COUNT(DISTINCT CASE WHEN e.event_name = 'purchase'
            THEN e.user_pseudo_id END),
        ROUND(SUM(CASE WHEN e.event_name = 'purchase'
            THEN e.ecommerce.purchase_revenue ELSE 0 END), 2)
    FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` e
    WHERE e.user_pseudo_id NOT IN (SELECT DISTINCT user_pseudo_id FROM search_terms)

)

-- Output 1: Top search terms
SELECT
    'top_search_terms'      AS output,
    search_term             AS label,
    search_count            AS metric_1,
    unique_searchers        AS metric_2,
    NULL                    AS metric_3
FROM top_searches
ORDER BY search_count DESC
LIMIT 20;

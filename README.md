# GA4 E-Commerce Analytics — Google Merchandise Store

15 production-ready BigQuery SQL queries analysing real GA4 e-commerce data from the Google Merchandise Store. Covers the full analytics stack -- acquisition, funnel, retention, product, promotion, and executive KPIs -- using GA4's nested event schema with UNNEST.

---

## Why This Project

GA4 data is fundamentally different from traditional SQL tables. Every user interaction is stored as an event with nested `event_params`, `items`, and `ecommerce` structs. Querying it properly requires UNNEST to flatten repeated fields -- a technique that separates analysts who know BigQuery from those who just know SQL.

This project demonstrates exactly that skill set across 15 real business questions, using 4.3 million real events from a live Google e-commerce property. All 15 queries have been run and validated directly in BigQuery.

---

## Dataset

**Google Analytics 4 Obfuscated Sample Dataset** -- publicly available in BigQuery

```
bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*
```

| Metric | Value |
|---|---|
| Total events | 4,295,584 |
| Event types | 17 |
| Top event | page_view (1.35M) |
| Purchases | 5,692 |
| Date range | Nov 2020 -- Jan 2021 |

**Event type breakdown:**

| Event | Count |
|---|---|
| page_view | 1,350,428 |
| user_engagement | 1,058,721 |
| scroll | 493,072 |
| view_item | 386,068 |
| session_start | 354,970 |
| first_visit | 257,462 |
| add_to_cart | 58,543 |
| begin_checkout | 38,757 |
| purchase | 5,692 |

---

## The 15 Queries

| # | File | Business Question | Key Techniques |
|---|---|---|---|
| 01 | `01_daily_sessions_and_users.sql` | How many users and sessions per day, and how engaged are they? | UNNEST event_params, session_id extraction |
| 02 | `02_purchase_funnel.sql` | Where are users dropping off between landing and purchase? | COUNTIF per stage, LAG() step conversion, UNION ALL unpivot |
| 03 | `03_revenue_and_aov.sql` | How is revenue trending month-over-month? | ecommerce struct, PARSE_DATE, LAG() MoM growth |
| 04 | `04_traffic_source_performance.sql` | Which channels drive the most users and revenue? | traffic_source struct, COALESCE, revenue per user |
| 05 | `05_top_products.sql` | Which products sell best, and which have cart abandonment? | UNNEST(items), view-to-cart and cart-to-purchase rates |
| 06 | `06_new_vs_returning_users.sql` | Do returning users convert better than new users? | first_visit event classification, revenue per user comparison |
| 07 | `07_device_and_platform.sql` | Which devices convert best? Are mobile users dropping off? | device struct, traffic share vs revenue share gap |
| 08 | `08_weekly_cohort_retention.sql` | What % of week-1 users return in subsequent weeks? | DATE_TRUNC WEEK, DATE_DIFF cohort math, multi-step CTEs |
| 09 | `09_search_behaviour.sql` | What are users searching for on-site? | UNNEST event_params for search_term extraction |
| 10 | `10_geographic_analysis.sql` | Which countries drive the most revenue per user? | geo struct, revenue per user by country, SUM() OVER() share |
| 11 | `11_promotion_performance.sql` | Which promotions convert from impression to purchase? | UNNEST promotion_name, impression -> click -> purchase funnel |
| 12 | `12_page_performance.sql` | Which pages get most traffic and precede purchases? | page_title extraction, pre-purchase page identification |
| 13 | `13_session_quality.sql` | Does session depth correlate with purchase likelihood? | engagement_time_msec extraction, quality tier classification |
| 14 | `14_category_funnel.sql` | Which product categories have the highest conversion? | UNNEST(items), category-level funnel, cart abandonment |
| 15 | `15_executive_kpi_summary.sql` | What are the headline KPIs leadership needs weekly? | Single-pass conditional aggregation, full KPI dashboard |
| 16 | `16_qualify_and_array_functions.sql` | What's the top product per category, and how spread out are prices? | QUALIFY, ARRAY_AGG, APPROX_QUANTILES |

---

## Setup

### Prerequisites
- Google Cloud account (free tier works)
- BigQuery enabled on your project

### Run a query
1. Go to [console.cloud.google.com/bigquery](https://console.cloud.google.com/bigquery)
2. Click **+ New query**
3. Paste any query from the `queries/` folder
4. Click **Run**

The dataset is public -- no permissions setup needed. Queries use wildcard table syntax (`events_*`) to scan all date-partitioned tables at once.

### Cost
All queries run on the free public dataset. BigQuery's free tier includes 1TB of query processing per month -- these queries typically scan 500MB-2GB depending on complexity.

---

## GA4 Schema -- Key Concepts

GA4's nested schema is the reason these queries look different from standard SQL:

```sql
-- Standard SQL: flat column access
SELECT page_title FROM pageviews

-- GA4: UNNEST to extract from repeated struct
SELECT ep.value.string_value AS page_title
FROM events e, UNNEST(e.event_params) AS ep
WHERE ep.key = 'page_title'
```

**Three nested fields used across these queries:**

| Field | Type | Contains |
|---|---|---|
| `event_params` | REPEATED RECORD | Session ID, page title, engagement time, search term, etc. |
| `items` | REPEATED RECORD | Product name, category, price, quantity per event |
| `ecommerce` | RECORD | Purchase revenue, transaction ID, item quantity |

---

## Live Dashboard

A Looker Studio dashboard connects directly to four of these queries (revenue trend, purchase funnel, cohort retention, top products) for a visual view of the same analysis. No CSV export step -- the dashboard pulls live from BigQuery.

**[View the live dashboard →](https://datastudio.google.com/reporting/8e0c447b-a387-4d7f-9027-f70dfd85e292)**

![GA4 E-Commerce Dashboard](dashboard_screenshot.png)

---

## Key Findings

**Returning users are dramatically more valuable** -- returning users convert at roughly 7x the revenue-per-user rate of new users (6.8 vs 1.07), with a 94.5% engagement rate vs 77.8% for new users. Retention campaigns likely have stronger ROI than pure acquisition spend.

**Funnel drop-off is steep after session start** -- only ~23% of sessions reach a product view, with further drop-off at each subsequent stage down to ~1.7% completing a purchase.

**Desktop drives more revenue share than its traffic share** -- desktop accounts for 57.9% of users and a slightly higher share of revenue, while mobile underperforms relative to its traffic volume.

**Organic and direct traffic dominate acquisition** -- these two channels account for the large majority of users and revenue, ahead of paid and referral sources.

**Note on data completeness:** the dataset includes a partial final month (Jan 2021) with fewer days of data than the rest. The month-over-month revenue figure for that period reflects this partial coverage rather than a genuine decline.

---

## SQL Concepts Demonstrated

- **UNNEST** -- flattening GA4's repeated event_params, items, and ecommerce structs
- **Subquery extraction** -- `(SELECT ep.value.string_value FROM UNNEST(event_params) AS ep WHERE ep.key = 'page_title' LIMIT 1)`
- **Conditional aggregation** -- `COUNTIF`, `SUM(CASE WHEN event_name = 'purchase' THEN ...)`
- **Window functions** -- `LAG()`, `RANK()`, `SUM() OVER()`, `DENSE_RANK()`
- **Date handling** -- `PARSE_DATE('%Y%m%d', event_date)`, `DATE_TRUNC`, `DATE_DIFF`, `FORMAT_DATE`
- **Struct access** -- `device.category`, `geo.country`, `traffic_source.medium`, `ecommerce.purchase_revenue`
- **Multi-step CTEs** -- 3-5 step CTEs building complex logic incrementally, including fixing aggregation-in-GROUP-BY errors by separating extraction from rollup
- **Funnel analysis** -- stage-by-stage conversion with step and overall rates
- **Cohort retention** -- weekly cohort curves using DATE_TRUNC and DATE_DIFF
- **QUALIFY** -- filtering on window function results in a single clean step, without a wrapping CTE just to apply the filter
- **ARRAY_AGG** -- collecting multiple grouped values into a single array field, e.g. top 3 products per category in one row
- **APPROX_QUANTILES** -- cheap percentile estimation at scale, used here for category-level price distribution (p25/p50/p75)

---

## Tech Stack

BigQuery · Google Analytics 4 · Standard SQL

---

## License

MIT

-- Defining sales funnel and the different their stages.
WITH   latest_date
AS     (SELECT max(event_date) AS max_dt
        FROM   dbo.user_events_staging),
       recent_events
AS     (SELECT u.user_id,
               u.event_type,
               u.event_date
        FROM   dbo.user_events_staging AS u
               CROSS JOIN latest_Date AS d
        WHERE  u.event_date >= dateadd(day, -30, d.max_dt)),
       user_first_time
AS     (SELECT   user_id,
                 min(CASE WHEN event_type = 'page_view' THEN event_date END) AS first_page_view,
                 min(CASE WHEN event_type = 'add_to_cart' THEN event_date END) AS first_add_to_cart,
                 min(CASE WHEN event_type = 'checkout_start' THEN event_date END) AS first_checkout_start,
                 min(CASE WHEN event_type = 'payment_info' THEN event_date END) AS first_payment_info,
                 min(CASE WHEN event_type = 'purchase' THEN event_date END) AS first_purchase
        FROM     recent_events
        GROUP BY user_id),
       user_furthest_stage
AS     (SELECT user_id,
               CASE WHEN first_page_view IS NOT NULL
                         AND first_add_to_cart >= first_page_view
                         AND first_checkout_start >= first_add_to_cart
                         AND first_payment_info >= first_checkout_start
                         AND first_purchase >= first_payment_info THEN 5 WHEN first_page_view IS NOT NULL
                                                                              AND first_add_to_cart >= first_page_view
                                                                              AND first_checkout_start >= first_add_to_cart
                                                                              AND first_payment_info >= first_checkout_start THEN 4 WHEN first_page_view IS NOT NULL
                                                                                                                                         AND first_add_to_cart >= first_page_view
                                                                                                                                         AND first_checkout_start >= first_add_to_cart THEN 3 WHEN first_page_view IS NOT NULL
                                                                                                                                                                                                   AND first_add_to_cart >= first_page_view THEN 2 WHEN first_page_view IS NOT NULL THEN 1 ELSE 0 END AS max_stage_reached
        FROM   user_first_time),
       stage_counts
AS     (SELECT count(DISTINCT CASE WHEN max_stage_reached >= 1 THEN user_id END) AS stage_1_views,
               count(DISTINCT CASE WHEN max_stage_reached >= 2 THEN user_id END) AS stage_2_cart,
               count(DISTINCT CASE WHEN max_stage_reached >= 3 THEN user_id END) AS stage_3_checkout,
               count(DISTINCT CASE WHEN max_stage_reached >= 4 THEN user_id END) AS stage_4_payment,
               count(DISTINCT CASE WHEN max_stage_reached >= 5 THEN user_id END) AS stage_5_purchase
        FROM   user_furthest_stage)
SELECT stage_1_views,
       stage_2_cart,
       round((stage_2_cart * 100.0) / NULLIF (stage_1_views, 0), 2) AS view_to_cart_conversion_rate,
       stage_3_checkout,
       round((stage_3_checkout * 100.0) / NULLIF (stage_2_cart, 0), 2) AS checkout_to_payment_conversion_rate,
       stage_4_payment,
       round((stage_4_payment * 100.0) / NULLIF (stage_3_checkout, 0), 2) AS payment_to_purchase_conversion_rate,
       stage_5_purchase,
       round((stage_5_purchase * 100.0) / NULLIF (stage_4_payment, 0), 2) AS purchase_conversion_rate
FROM   stage_counts;

--- Funnel by source.
WITH     latest_date
AS       (SELECT max(event_date) AS max_dt
          FROM   dbo.user_events_staging),
         recent_events
AS       (SELECT u.user_id,
                 u.event_type,
                 u.event_date,
                 u.traffic_source
          FROM   dbo.user_events_staging AS u
                 CROSS JOIN latest_Date AS d
          WHERE  u.event_date >= dateadd(day, -30, d.max_dt)),
         user_first_source
AS       (SELECT user_id,
                 traffic_source
          FROM   (SELECT user_id,
                         traffic_source,
                         row_number() OVER (PARTITION BY user_id ORDER BY event_date ASC) AS rn
                  FROM   recent_events) AS ranked
          WHERE  rn = 1),
         user_first_time
AS       (SELECT   user_id,
                   min(CASE WHEN event_type = 'page_view' THEN event_date END) AS first_page_view,
                   min(CASE WHEN event_type = 'add_to_cart' THEN event_date END) AS first_add_to_cart,
                   min(CASE WHEN event_type = 'checkout_start' THEN event_date END) AS first_checkout_start,
                   min(CASE WHEN event_type = 'payment_info' THEN event_date END) AS first_payment_info,
                   min(CASE WHEN event_type = 'purchase' THEN event_date END) AS first_purchase
          FROM     recent_events
          GROUP BY user_id),
         user_furthest_stage
AS       (SELECT t.user_id,
                 s.traffic_source,
                 CASE WHEN first_page_view IS NOT NULL
                           AND first_add_to_cart >= first_page_view
                           AND first_checkout_start >= first_add_to_cart
                           AND first_payment_info >= first_checkout_start
                           AND first_purchase >= first_payment_info THEN 5 WHEN first_page_view IS NOT NULL
                                                                                AND first_add_to_cart >= first_page_view
                                                                                AND first_checkout_start >= first_add_to_cart
                                                                                AND first_payment_info >= first_checkout_start THEN 4 WHEN first_page_view IS NOT NULL
                                                                                                                                           AND first_add_to_cart >= first_page_view
                                                                                                                                           AND first_checkout_start >= first_add_to_cart THEN 3 WHEN first_page_view IS NOT NULL
                                                                                                                                                                                                     AND first_add_to_cart >= first_page_view THEN 2 WHEN first_page_view IS NOT NULL THEN 1 ELSE 0 END AS max_stage_reached
          FROM   user_first_time AS t
                 INNER JOIN
                 user_first_source AS s
                 ON t.user_id = s.user_id),
         source_funnel
AS       (SELECT   u.traffic_source,
                   count(DISTINCT CASE WHEN u.max_stage_reached >= 1 THEN u.user_id END) AS views,
                   count(DISTINCT CASE WHEN u.max_stage_reached >= 2 THEN u.user_id END) AS cart,
                   count(DISTINCT CASE WHEN u.max_stage_reached >= 5 THEN u.user_id END) AS purchase
          FROM     user_furthest_stage AS u
          GROUP BY u.traffic_source)
SELECT   traffic_source,
         views,
         cart,
         purchase,
         CAST (round((cart * 100.0) / NULLIF (views, 0), 2) AS DECIMAL (6, 2)) AS view_to_cart_pct,
         CAST (round((purchase * 100.0) / NULLIF (views, 0), 2) AS DECIMAL (6, 2)) AS overall_conversion_pct,
         CAST (round((purchase * 100.0) / NULLIF (cart, 0), 2) AS DECIMAL (6, 2)) AS cart_to_purchase_pct
FROM     source_funnel
ORDER BY purchase DESC;

--- Time to conversation analysis.
DROP TABLE IF EXISTS #user_funnel;

WITH   latest_date
AS     (SELECT max(event_date) AS max_dt
        FROM   dbo.user_events_staging),
       recent_events
AS     (SELECT u.user_id,
               u.event_type,
               u.event_date,
               u.traffic_source
        FROM   dbo.user_events_staging AS u
               CROSS JOIN latest_Date AS d
        WHERE  u.event_date >= dateadd(day, -30, d.max_dt)),
       user_first_source
AS     (SELECT user_id,
               traffic_source
        FROM   (SELECT user_id,
                       traffic_source,
                       row_number() OVER (PARTITION BY user_id ORDER BY event_date ASC) AS rn
                FROM   recent_events) AS ranked
        WHERE  rn = 1),
       user_first_time
AS     (SELECT   user_id,
                 min(CASE WHEN event_type = 'page_view' THEN event_date END) AS first_page_view,
                 min(CASE WHEN event_type = 'add_to_cart' THEN event_date END) AS first_add_to_cart,
                 min(CASE WHEN event_type = 'checkout_start' THEN event_date END) AS first_checkout_start,
                 min(CASE WHEN event_type = 'payment_info' THEN event_date END) AS first_payment_info,
                 min(CASE WHEN event_type = 'purchase' THEN event_date END) AS first_purchase
        FROM     recent_events
        GROUP BY user_id),
       user_furthest_stage
AS     (SELECT t.user_id,
               s.traffic_source,
               t.first_page_view,
               t.first_add_to_Cart,
               t.first_checkout_start,
               t.first_payment_info,
               t.first_purchase,
               CASE WHEN t.first_page_view IS NOT NULL
                         AND t.first_add_to_cart >= t.first_page_view
                         AND t.first_checkout_start >= t.first_add_to_cart
                         AND t.first_payment_info >= t.first_checkout_start
                         AND t.first_purchase >= t.first_payment_info THEN 5 WHEN t.first_page_view IS NOT NULL
                                                                                  AND t.first_add_to_cart >= t.first_page_view
                                                                                  AND t.first_checkout_start >= t.first_add_to_cart
                                                                                  AND t.first_payment_info >= t.first_checkout_start THEN 4 WHEN t.first_page_view IS NOT NULL
                                                                                                                                                 AND t.first_add_to_cart >= t.first_page_view
                                                                                                                                                 AND t.first_checkout_start >= t.first_add_to_cart THEN 3 WHEN t.first_page_view IS NOT NULL
                                                                                                                                                                                                               AND t.first_add_to_cart >= t.first_page_view THEN 2 WHEN t.first_page_view IS NOT NULL THEN 1 ELSE 0 END AS max_stage_reached
        FROM   user_first_time AS t
               INNER JOIN
               user_first_source AS s
               ON t.user_id = s.user_id)
SELECT *
INTO   #user_funnel
FROM   user_furthest_stage;

WITH   durations
AS     (SELECT user_id,
               traffic_source,
               max_stage_reached,
               CASE WHEN max_stage_reached >= 2 THEN datediff(second, first_page_view, first_add_to_cart) / 60.0 END AS mins_view_to_cart,
               CASE WHEN max_stage_reached >= 3 THEN datediff(second, first_add_to_cart, first_checkout_start) / 60.0 END AS mins_cart_to_checkout,
               CASE WHEN max_stage_reached >= 4 THEN datediff(second, first_checkout_start, first_payment_info) / 60.0 END AS mins_checkout_to_payment,
               CASE WHEN max_stage_reached >= 5 THEN datediff(second, first_payment_info, first_purchase) / 60.0 END AS mins_payment_to_purchase,
               CASE WHEN max_stage_reached = 5 THEN datediff(second, first_page_view, first_purchase) / 60.0 END AS mins_total_view_to_purchase
        FROM   #user_funnel)
SELECT DISTINCT --- Avg durations (mins)
                CAST (avg(mins_view_to_cart) OVER () AS DECIMAL (10, 2)) AS avg_mins_view_to_cart,
                CAST (avg(mins_cart_to_checkout) OVER () AS DECIMAL (10, 2)) AS avg_mins_cart_to_checkout,
                CAST (avg(mins_checkout_to_payment) OVER () AS DECIMAL (10, 2)) AS avg_mins_checkout_to_payment,
                CAST (avg(mins_payment_to_purchase) OVER () AS DECIMAL (10, 2)) AS avg_mins_payment_to_purchase,
                CAST (avg(mins_total_view_to_purchase) OVER () AS DECIMAL (10, 2)) AS avg_mins_total_view_to_purchase,
                --- Median duration (mins)
                CAST (percentile_cont(0.5) WITHIN GROUP (ORDER BY mins_view_to_cart) OVER () AS DECIMAL (10, 2)) AS median_mins_view_to_cart,
                CAST (percentile_cont(0.5) WITHIN GROUP (ORDER BY mins_cart_to_checkout) OVER () AS DECIMAL (10, 2)) AS median_mins_cart_to_checkout,
                CAST (percentile_cont(0.5) WITHIN GROUP (ORDER BY mins_checkout_to_payment) OVER () AS DECIMAL (10, 2)) AS median_mins_checkout_to_payment,
                CAST (percentile_cont(0.5) WITHIN GROUP (ORDER BY mins_payment_to_purchase) OVER () AS DECIMAL (10, 2)) AS median_mins_payment_to_purchase,
                CAST (percentile_cont(0.5) WITHIN GROUP (ORDER BY mins_total_view_to_purchase) OVER () AS DECIMAL (10, 2)) AS median_mins_total_view_to_purchase
FROM   durations;

--- Seeing how many buyers convert within 5 mins vs 1 hour vs 1+ days.
SELECT   traffic_source,
         count(*) AS total_buyers,
         CAST (avg(datediff(second, first_page_view, first_purchase) / 60.0) AS DECIMAL (10, 2)) AS avg_time_to_purchase,
         count(CASE WHEN datediff(second, first_page_view, first_purchase) <= 300 THEN 1 END) AS with_5_mins,
         count(CASE WHEN datediff(second, first_page_view, first_purchase) > 300
                         AND datediff(second, first_page_view, first_purchase) <= 3600 THEN 1 END) AS within_5_to_60,
         count(CASE WHEN datediff(second, first_page_view, first_purchase) > 3600
                         AND datediff(second, first_page_view, first_purchase) <= 86400 THEN 1 END) AS within_1_to_24,
         count(CASE WHEN datediff(second, first_page_view, first_purchase) > 86400 THEN 1 END) AS ever_24_hours
FROM     #user_funnel
WHERE    max_stage_reached = 5
GROUP BY traffic_source
ORDER BY total_buyers DESC;

--- Revenue, AOV, and Revenue per vistor (RPV) by traffic_source.
WITH     latest_date
AS       (SELECT max(event_date) AS max_dt
          FROM   dbo.user_events_staging),
         user_purchase_revenue
AS       (SELECT   u.user_id,
                   count(*) AS total_orders,
                   sum(COALESCE (u.amount, 0)) AS user_revenue
          FROM     dbo.user_events_staging AS u
                   CROSS JOIN latest_date AS d
          WHERE    u.event_date >= dateadd(day, -30, d.max_dt)
                   AND u.event_type = 'purchase'
          GROUP BY u.user_id)
SELECT   f.traffic_source,
         count(DISTINCT CASE WHEN f.max_stage_reached >= 1 THEN f.user_id END) AS stage_1_views,
         count(DISTINCT CASE WHEN f.max_stage_reached = 5 THEN f.user_id END) AS stage_5_buyers,
         COALESCE (sum(CASE WHEN f.max_stage_reached = 5 THEN r.total_orders END), 0) AS total_orders,
         CAST (COALESCE (sum(CASE WHEN f.max_stage_reached = 5 THEN r.user_revenue END), 0) AS DECIMAL (12, 2)) AS total_revenue,
         CAST (COALESCE (sum(CASE WHEN f.max_stage_reached = 5 THEN r.user_revenue END), 0) / NULLIF (sum(CASE WHEN f.max_stage_reached = 5 THEN r.total_orders END), 0) AS DECIMAL (10, 2)) AS avg_order_value,
         CAST (COALESCE (sum(CASE WHEN f.max_stage_reached = 5 THEN r.user_revenue END), 0) / NULLIF (count(DISTINCT CASE WHEN f.max_stage_reached = 5 THEN f.user_id END), 0) AS DECIMAL (10, 2)) AS revenue_per_buyer,
         CAST (COALESCE (sum(CASE WHEN f.max_stage_reached = 5 THEN r.user_revenue END), 0) / NULLIF (count(DISTINCT CASE WHEN f.max_stage_reached >= 1 THEN r.user_id END), 0) AS DECIMAL (10, 2)) AS revenue_per_visitor
FROM     #user_funnel AS f
         LEFT OUTER JOIN
         user_purchase_revenue AS r
         ON f.user_id = r.USER_ID
GROUP BY f.traffic_source
ORDER BY total_revenue DESC;

--- Potential Revenue Funnel & Drop-off Value (Where money leaks).
WITH     latest_date
AS       (SELECT max(event_date) AS max_dt
          FROM   dbo.user_events_staging),
         product_prices
AS       (SELECT   product_id,
                   avg(amount) AS est_unit_price
          FROM     dbo.user_events_staging
          WHERE    event_type = 'purchase'
                   AND amount IS NOT NULL
                   AND product_id IS NOT NULL
          GROUP BY product_id),
         recent_valued_events
AS       (SELECT u.user_id,
                 u.event_type,
                 u.product_id,
                 COALESCE (u.amount, p.est_unit_price, 0) AS event_value
          FROM   dbo.user_events_staging AS u
                 CROSS JOIN latest_date AS d
                 LEFT OUTER JOIN
                 product_prices AS P
                 ON u.product_id = p.product_id
          WHERE  u.event_date >= dateadd(day, -30, d.max_dt))
SELECT   event_type,
         count(DISTINCT user_id) AS unique_users,
         count(*) AS total_events,
         CAST (sum(event_value) AS DECIMAL (12, 2)) AS stage_gross_value
FROM     recent_valued_events
WHERE    event_type IN ('page_view', 'add_to_cart', 'checkout_start', 'payment_info', 'purchase')
GROUP BY event_type
ORDER BY CASE event_type WHEN 'page_view' THEN 1 WHEN 'add_to_cart' THEN 2 WHEN 'checkout_start' THEN 3 WHEN 'payment_info' THEN 4 WHEN 'purchase' THEN 5 END;

--- Abondoned Cart & Checkout Revenue
WITH     latest_date
AS       (SELECT   max(event_date) AS max_dt
          FROM     dbo.user_events_staging
          WHERE    event_type = 'purchase'
                   AND amount IS NOT NULL
          GROUP BY product_id),
         product_prices
AS       (SELECT   product_id,
                   avg(amount) AS est_unit_price
          FROM     dbo.user_events_staging
          WHERE    event_type = 'purchase'
                   AND amount IS NOT NULL
          GROUP BY product_id),
         abandoned_carts
AS       (SELECT   f.user_id,
                   f.traffic_source,
                   f.max_stage_reached,
                   sum(COALESCE (u.amount, p.est_unit_price, 0)) AS abandoned_value
          FROM     #user_funnel AS f
                   INNER JOIN
                   dbo.user_events_staging AS u
                   ON f.user_id = u.user_id
                   CROSS JOIN latest_date AS d
                   LEFT OUTER JOIN
                   product_prices AS p
                   ON u.product_id = p.product_id
          WHERE    u.event_date >= dateadd(day, -30, d.max_dt)
                   AND u.event_type = 'add_to_cart'
                   AND f.max_stage_reached BETWEEN 2 AND 4
          GROUP BY f.user_id, f.traffic_source, f.max_stage_reached)
SELECT   traffic_source,
         CASE max_stage_reached WHEN 2 THEN 'Abandoned at Cart' WHEN 3 THEN 'Abandoned at Checkout' WHEN 4 THEN 'Abandoned at Payment' END AS drop_off_stage,
         count(DISTINCT user_id) AS abandoned_users,
         CAST (sum(abandoned_value) AS DECIMAL (12, 2)) AS potential_revenue_lost,
         CAST (avg(abandoned_value) AS DECIMAL (10, 2)) AS avg_abandoned_cart_value
FROM     abandoned_carts
GROUP BY traffic_source, max_stage_reached
ORDER BY potential_revenue_lost DESC;
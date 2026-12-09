-- select *
-- from dbo.user_events_staging;

-- SELECT DB_NAME() AS current_database;

-- SELECT TABLE_CATALOG, TABLE_SCHEMA, TABLE_NAME
-- FROM INFORMATION_SCHEMA.TABLES
-- WHERE TABLE_NAME = 'user_events_staging';

-- SELECT COUNT(*) AS total_rows
-- FROM dbo.user_events_staging;

-- SELECT TOP 10 *
-- FROM dbo.user_events_staging;

-- SELECT COLUMN_NAME, DATA_TYPE, IS_NULLABLE
-- FROM INFORMATION_SCHEMA.COLUMNS
-- WHERE TABLE_NAME = 'user_events_staging'
-- ORDER BY ORDINAL_POSITION;

-- define sales funnel and the different stages

with latest_date as (
    select max(event_date) as max_dt
    from dbo.user_events_staging
),

recent_events as (
    select
        u.user_id,
        u.event_type,
        u.event_date
    from dbo.user_events_staging as u 
    cross join latest_Date as d
    where u.event_date >= dateadd(day, -30, d.max_dt)
),

user_first_time as (
    select
        user_id,
        min(case when event_type = 'page_view' then event_date end) as first_page_view,
        min(case when event_type = 'add_to_cart' then event_date end) as first_add_to_cart,
        min(case when event_type = 'checkout_start' then event_date end) as first_checkout_start,
        min(case when event_type = 'payment_info' then event_date end) as first_payment_info,
        min(case when event_type = 'purchase' then event_date end) as first_purchase
    from recent_events
    group by user_id
),

user_furthest_stage as (
    select
        user_id,
        case
            when first_page_view is not null
            and first_add_to_cart >= first_page_view
            and first_checkout_start >= first_add_to_cart
            and first_payment_info >= first_checkout_start
            and first_purchase >= first_payment_info 
            then 5
            when first_page_view is not null
            and first_add_to_cart >= first_page_view
            and first_checkout_start >= first_add_to_cart
            and first_payment_info >= first_checkout_start
            then 4
            when first_page_view is not null
            and first_add_to_cart >= first_page_view
            and first_checkout_start >= first_add_to_cart
            then 3
            when first_page_view is not null
            and first_add_to_cart >= first_page_view
            then 2
            when first_page_view is not null
            then 1
            else 0
        end as max_stage_reached
    from user_first_time
),

stage_counts as (
    select
        count(distinct case when max_stage_reached >= 1 then user_id end) as stage_1_views,
        count(distinct case when max_stage_reached >= 2 then user_id end) as stage_2_cart,
        count(distinct case when max_stage_reached >= 3 then user_id end) as stage_3_checkout,
        count(distinct case when max_stage_reached >= 4 then user_id end) as stage_4_payment,
        count(distinct case when max_stage_reached >= 5 then user_id end) as stage_5_purchase
    from user_furthest_stage
)
select
    stage_1_views,
    stage_2_cart,
    round(
        (stage_2_cart * 100.0) / nullif(stage_1_views, 0), 2
    ) as view_to_cart_conversion_rate,

    stage_3_checkout,
    round(
        (stage_3_checkout * 100.0) / nullif(stage_2_cart, 0), 2
    ) as checkout_to_payment_conversion_rate,

    stage_4_payment, 
    round(
        (stage_4_payment * 100.0) / nullif(stage_3_checkout, 0), 2
    ) as payment_to_purchase_conversion_rate,

    stage_5_purchase,
    round(
        (stage_5_purchase * 100.0) / nullif(stage_4_payment, 0), 2
    ) as purchase_conversion_rate
from stage_counts
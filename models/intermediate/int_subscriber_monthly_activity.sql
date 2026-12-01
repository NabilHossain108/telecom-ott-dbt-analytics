with billing_monthly as (
    select
        subscriber_id,
        billing_month as activity_month,
        sum(revenue_usd) as monthly_revenue_usd,
        sum(data_gb_used) as monthly_data_gb
    from {{ ref('stg_billing_actuals') }}
    group by 1, 2
),
ott_monthly as (
    select
        subscriber_id,
        event_month as activity_month,
        count(*) as ott_events,
        sum(watch_seconds) as ott_watch_seconds
    from {{ ref('stg_ott_events') }}
    group by 1, 2
)
select
    s.subscriber_id,
    s.business_line,
    s.acquisition_channel,
    s.cohort_month,
    b.activity_month,
    date_diff('month', s.cohort_month, b.activity_month) as months_since_signup,
    b.monthly_revenue_usd,
    b.monthly_data_gb,
    coalesce(o.ott_events, 0) as ott_events,
    coalesce(o.ott_watch_seconds, 0) as ott_watch_seconds,
    s.is_churned
from billing_monthly b
inner join {{ ref('stg_subscribers') }} s
    on b.subscriber_id = s.subscriber_id
left join ott_monthly o
    on b.subscriber_id = o.subscriber_id
    and b.activity_month = o.activity_month
where date_diff('month', s.cohort_month, b.activity_month) >= 0

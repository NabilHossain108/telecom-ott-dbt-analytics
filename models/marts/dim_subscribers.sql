with activity_summary as (
    select
        subscriber_id,
        count(distinct activity_month) as active_months,
        coalesce(sum(monthly_revenue_usd), 0.0) as lifetime_settled_revenue_usd,
        coalesce(round(sum(ott_watch_seconds) / 3600.0, 2), 0.0) as total_ott_watch_hours
    from {{ ref('int_subscriber_monthly_activity') }}
    group by 1
),
latest_risk as (
    select
        subscriber_id,
        churn_risk_tier,
        rev_mom_change_pct,
        row_number() over (
            partition by subscriber_id
            order by activity_month desc
        ) as rn
    from {{ ref('int_churn_risk_features') }}
)
select
    s.subscriber_id,
    s.business_line,
    s.acquisition_channel,
    s.signup_date,
    s.cohort_month,
    s.monthly_plan_usd,
    s.is_churned,
    s.churn_date,
    coalesce(a.active_months, 0) as active_months,
    coalesce(a.lifetime_settled_revenue_usd, 0.0) as lifetime_settled_revenue_usd,
    coalesce(a.total_ott_watch_hours, 0.0) as total_ott_watch_hours,
    coalesce(r.churn_risk_tier, 'Low') as latest_churn_risk_tier,
    coalesce(r.rev_mom_change_pct, 0.0) as latest_rev_mom_change_pct
from {{ ref('stg_subscribers') }} s
left join activity_summary a
    on s.subscriber_id = a.subscriber_id
left join latest_risk r
    on s.subscriber_id = r.subscriber_id
    and r.rn = 1

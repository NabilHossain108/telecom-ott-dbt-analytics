with lagged as (
    select
        subscriber_id,
        business_line,
        activity_month,
        monthly_revenue_usd,
        monthly_data_gb,
        ott_watch_seconds,
        lag(monthly_revenue_usd) over (
            partition by subscriber_id
            order by activity_month
        ) as prev_month_revenue_usd,
        avg(monthly_revenue_usd) over (
            partition by subscriber_id
            order by activity_month
            rows between 2 preceding and current row
        ) as rolling_3m_avg_rev_usd,
        avg(monthly_data_gb) over (
            partition by subscriber_id
            order by activity_month
            rows between 2 preceding and current row
        ) as rolling_3m_avg_data_gb
    from {{ ref('int_subscriber_monthly_activity') }}
)
select
    subscriber_id,
    business_line,
    activity_month,
    monthly_revenue_usd,
    round(rolling_3m_avg_rev_usd, 2) as rolling_3m_avg_rev_usd,
    round(rolling_3m_avg_data_gb, 2) as rolling_3m_avg_data_gb,
    case
        when prev_month_revenue_usd is null or prev_month_revenue_usd = 0 then 0.0
        else round(((monthly_revenue_usd - prev_month_revenue_usd) / prev_month_revenue_usd) * 100.0, 2)
    end as rev_mom_change_pct,
    case
        when prev_month_revenue_usd is not null
            and ((monthly_revenue_usd - prev_month_revenue_usd) / nullif(prev_month_revenue_usd, 0)) <= -0.15
            and rolling_3m_avg_data_gb < 25.0 then 'High'
        when rolling_3m_avg_data_gb < 40.0 then 'Medium'
        else 'Low'
    end as churn_risk_tier
from lagged

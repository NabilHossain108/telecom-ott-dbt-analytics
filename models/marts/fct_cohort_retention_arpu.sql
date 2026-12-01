with cohort_sizes as (
    select
        business_line,
        cohort_month,
        count(distinct subscriber_id) as cohort_size
    from {{ ref('stg_subscribers') }}
    group by 1, 2
),
cohort_monthly as (
    select
        business_line,
        cohort_month,
        months_since_signup,
        count(distinct subscriber_id) as active_subscribers,
        round(sum(monthly_revenue_usd), 2) as monthly_revenue_usd
    from {{ ref('int_subscriber_monthly_activity') }}
    group by 1, 2, 3
),
joined as (
    select
        m.business_line || '|' || cast(m.cohort_month as varchar) || '|' || cast(m.months_since_signup as varchar) as cohort_key,
        m.business_line,
        m.cohort_month,
        m.months_since_signup,
        cs.cohort_size,
        m.active_subscribers,
        round((m.active_subscribers * 100.0) / nullif(cs.cohort_size, 0), 2) as retention_rate_pct,
        m.monthly_revenue_usd,
        round(m.monthly_revenue_usd / nullif(m.active_subscribers, 0), 2) as arpu_usd
    from cohort_monthly m
    inner join cohort_sizes cs
        on m.business_line = cs.business_line
        and m.cohort_month = cs.cohort_month
)
select
    cohort_key,
    business_line,
    cohort_month,
    months_since_signup,
    cohort_size,
    active_subscribers,
    retention_rate_pct,
    monthly_revenue_usd,
    arpu_usd,
    round(
        sum(monthly_revenue_usd) over (
            partition by business_line, cohort_month
            order by months_since_signup
            rows between unbounded preceding and current row
        ) / nullif(cohort_size, 0),
        2
    ) as cumulative_ltv_usd
from joined

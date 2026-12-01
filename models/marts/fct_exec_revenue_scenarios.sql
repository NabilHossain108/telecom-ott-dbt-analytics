with actuals as (
    select
        activity_month as report_month,
        business_line,
        round(sum(monthly_revenue_usd), 2) as actual_revenue_usd
    from {{ ref('int_subscriber_monthly_activity') }}
    group by 1, 2
),
plans_pivoted as (
    select
        plan_month as report_month,
        business_line,
        round(sum(case when scenario = 'Budget' then planned_revenue_usd else 0 end), 2) as budget_usd,
        round(sum(case when scenario = 'Adjustment' then planned_revenue_usd else 0 end), 2) as adjustment_usd,
        round(sum(case when scenario = 'FC_3_9' then planned_revenue_usd else 0 end), 2) as fc_3_9_usd,
        round(sum(case when scenario = 'FC_6_6' then planned_revenue_usd else 0 end), 2) as fc_6_6_usd,
        round(sum(case when scenario = 'FC_9_3' then planned_revenue_usd else 0 end), 2) as fc_9_3_usd
    from {{ ref('stg_revenue_plan') }}
    group by 1, 2
),
combined as (
    select
        p.report_month,
        p.business_line,
        coalesce(a.actual_revenue_usd, 0.0) as actual_revenue_usd,
        p.budget_usd,
        p.adjustment_usd,
        p.fc_3_9_usd,
        p.fc_6_6_usd,
        p.fc_9_3_usd
    from plans_pivoted p
    left join actuals a
        on p.report_month = a.report_month
        and p.business_line = a.business_line
)
select
    cast(report_month as varchar) || '|' || business_line as rev_row_key,
    report_month,
    business_line,
    actual_revenue_usd,
    budget_usd,
    adjustment_usd,
    fc_3_9_usd,
    fc_6_6_usd,
    fc_9_3_usd,
    round(
        sum(actual_revenue_usd) over (
            partition by business_line, date_trunc('quarter', report_month)
            order by report_month
        ),
        2
    ) as qtd_actual_usd,
    round(
        sum(actual_revenue_usd) over (
            partition by business_line, date_trunc('year', report_month)
            order by report_month
        ),
        2
    ) as ytd_actual_usd,
    round(((actual_revenue_usd - budget_usd) / nullif(budget_usd, 0)) * 100.0, 2) as variance_vs_budget_pct
from combined

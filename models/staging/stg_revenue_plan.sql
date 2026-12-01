select
    trim(plan_id) as plan_id,
    cast(plan_month as date) as plan_month,
    trim(business_line) as business_line,
    trim(scenario) as scenario,
    cast(planned_revenue_usd as decimal(14, 2)) as planned_revenue_usd
from {{ ref('raw_revenue_plan') }}
where plan_id is not null

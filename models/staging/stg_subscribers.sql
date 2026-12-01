select
    trim(subscriber_id) as subscriber_id,
    trim(business_line) as business_line,
    cast(signup_date as date) as signup_date,
    cast(date_trunc('month', cast(signup_date as date)) as date) as cohort_month,
    trim(acquisition_channel) as acquisition_channel,
    cast(monthly_plan_usd as decimal(10, 2)) as monthly_plan_usd,
    cast(is_churned as boolean) as is_churned,
    cast(churn_date as date) as churn_date
from {{ ref('raw_subscribers') }}
where subscriber_id is not null

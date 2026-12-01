select
    trim(billing_id) as billing_id,
    trim(subscriber_id) as subscriber_id,
    cast(billing_month as date) as billing_month,
    cast(revenue_usd as decimal(12, 2)) as revenue_usd,
    cast(data_gb_used as decimal(10, 2)) as data_gb_used,
    lower(trim(status)) as status
from {{ ref('raw_billing_actuals') }}
where lower(trim(status)) = 'settled'

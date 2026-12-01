select *
from {{ ref('fct_exec_revenue_scenarios') }}
where actual_revenue_usd < 0

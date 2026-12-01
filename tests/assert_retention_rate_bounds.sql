select *
from {{ ref('fct_cohort_retention_arpu') }}
where retention_rate_pct < 0 or retention_rate_pct > 100

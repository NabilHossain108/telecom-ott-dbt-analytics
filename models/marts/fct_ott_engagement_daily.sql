select
    cast(event_date as varchar) || '|' || device_os as ott_daily_key,
    event_date,
    device_os,
    count(distinct subscriber_id) as daily_active_users,
    count(*) as total_events,
    round(avg(watch_seconds) / 60.0, 2) as avg_watch_minutes,
    round((sum(case when event_type = 'error' then 1 else 0 end) * 100.0) / nullif(count(*), 0), 2) as playback_error_rate_pct
from {{ ref('stg_ott_events') }}
group by 1, 2, 3

with ranked as (
    select
        trim(event_id) as event_id,
        trim(subscriber_id) as subscriber_id,
        cast(event_ts as timestamp) as event_ts,
        cast(cast(event_ts as timestamp) as date) as event_date,
        cast(date_trunc('month', cast(event_ts as timestamp)) as date) as event_month,
        json_extract_string(payload_json, '$.event_type') as event_type,
        coalesce(cast(json_extract_string(payload_json, '$.watch_sec') as integer), 0) as watch_seconds,
        json_extract_string(payload_json, '$.device') as device_os,
        json_extract_string(payload_json, '$.region') as region,
        row_number() over (
            partition by trim(event_id)
            order by cast(event_ts as timestamp) desc
        ) as rn
    from {{ ref('raw_ott_events') }}
    where event_id is not null
)
select
    event_id,
    subscriber_id,
    event_ts,
    event_date,
    event_month,
    event_type,
    watch_seconds,
    device_os,
    region
from ranked
where rn = 1

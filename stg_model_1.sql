{{ config(tags=["plaf", "daily"]) }}
select
    customer_id,
    count(distinct order_id) as total_orders,
    sum(line_total) as total_revenue,
    min(order_date) as first_order_date,
    max(order_date) as last_order_date
from {{ ref("stg_model_1") }}
group by customer_id

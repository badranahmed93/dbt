-- workshop.sql
-- dbt Training Workshop: Building dim_spare_part from Bronze to Gold
--
-- All source tables read from cdd.bronze_internal (bronze layer).
-- CTEs transform through staging → enrichment → gold dimension.
--
-- Bronze sources:
--   - plaf_dev.bronze_internal.rex_aldlg1         (main spare part data)
--   - plaf_dev.bronze_internal.cdd_sales_channel   (sales channel lookup)
--   - plaf_dev.bronze_internal.cdd_warehouse       (warehouse lookup)
--   - plaf_dev.bronze_internal.cdd_activity_type   (activity type lookup)
--   - plaf_dev.bronze_internal.cdd_structure_type  (structure type lookup)

WITH

import_stg_main_spare_parts AS (
    select * from {{ ref('stg_plaf__main_spare_part_data') }}
)

-- =============================================================================
-- CTE 3: Enrich with reference data (also sourced from bronze, deduped inline)
-- =============================================================================
enriched_spare_parts AS (
    SELECT
        sp.*,
        sc.SALES_CHANNEL_DESC                AS sales_channel_desc,
        wh.WAREHOUSE_LOCATION_NM             AS warehouse_location_nm,
        wh.WAREHOUSE_COUNTRY_NM              AS warehouse_country_nm,
        at.ACTIVITY_TYPE_DESC                AS activity_type_desc,
        st.STRUCTURE_TYPE_DESC               AS structure_type_desc
    FROM cleaned_spare_parts sp
    LEFT JOIN (
        SELECT SALES_CHANNEL_CD, SALES_CHANNEL_DESC
        FROM (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY SALES_CHANNEL_CD ORDER BY datalakeFilePath DESC) AS rn
            FROM {{ ref('stg_plaf__cdd_sales_channel') }}
            WHERE SALES_CHANNEL_CD IS NOT NULL
        )
        WHERE rn = 1
    ) sc ON sp.sales_channel_cd = sc.SALES_CHANNEL_CD
    LEFT JOIN (
        SELECT WAREHOUSE_CD, WAREHOUSE_LOCATION_NM, WAREHOUSE_COUNTRY_NM
        FROM (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY WAREHOUSE_CD ORDER BY datalakeFilePath DESC) AS rn
            FROM {{ ref('stg_plaf__cdd_warehouse') }}
            WHERE WAREHOUSE_CD IS NOT NULL
        )
        WHERE rn = 1
    ) wh ON sp.warehouse_cd = wh.WAREHOUSE_CD
    LEFT JOIN (
        SELECT ACTIVITY_TYPE_CD, ACTIVITY_TYPE_DESC
        FROM (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY ACTIVITY_TYPE_CD ORDER BY datalakeFilePath DESC) AS rn
            FROM {{ ref('stg_plaf__cdd_activity_type') }}
            WHERE ACTIVITY_TYPE_CD IS NOT NULL
        )
        WHERE rn = 1
    ) at ON sp.activity_type_cd = at.ACTIVITY_TYPE_CD
    LEFT JOIN (
        SELECT STRUCTURE_TYPE_CD, STRUCTURE_TYPE_DESC
        FROM (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY STRUCTURE_TYPE_CD ORDER BY datalakeFilePath DESC) AS rn
            FROM {{ ref('stg_plaf__cdd_structure_type') }}
            WHERE STRUCTURE_TYPE_CD IS NOT NULL
        )
        WHERE rn = 1
    ) st ON sp.structure_type_cd = st.STRUCTURE_TYPE_CD
)

-- =============================================================================
-- Final SELECT: Gold dimension — business-ready output
-- =============================================================================
SELECT
    spare_part_no,
    spare_part_no_standard,
    spare_part_desc,
    part_replaced_by,
    product_grp_id,
    product_grp_alpha_id,
    product_subgrp_id,
    sales_channel_cd,
    sales_channel_desc,
    buyer_cd,
    supplier_cd,
    supplier_part_no,
    unit_size_depth,
    unit_size_height,
    unit_size_width,
    net_weight,
    transport_lead_time,
    part_dependent_lead_time,
    price_eur,
    currency_cd,
    min_order_qty,
    setup_cost_amt,
    setup_cost_limited_qty,
    warehouse_cd,
    warehouse_location_nm,
    warehouse_country_nm,
    activity_type_cd,
    activity_type_desc,
    structure_type_cd,
    structure_type_desc,
    created_dt,
    general_dt
FROM enriched_spare_parts

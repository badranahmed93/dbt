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

-- =============================================================================
-- CTE 1: Stage the main spare part table
-- Dedup by part number, strip surrounding quotes, parse date formats
-- =============================================================================
stg_spare_parts AS (
    SELECT
        G1PNO,
        GLDE1,
        G1PNOR,
        G1GRPR,
        G1SUBN,
        G1GRPA,
        G1CHRF,
        G1BUY,
        GMSPNO,
        GMPNON,
        G1SZUD,
        G1SZUH,
        G1SZUW,
        G1NETW,
        GMLT1,
        GMLT3,
        GMZPU,
        GMCUR,
        GMQMIN,
        GMCEX,
        GMCLI,
        GESTOR,
        G1XACT,
        G1XSTR,
        COALESCE(
            TO_DATE(G1VCRE, 'yyyy-M-d'),
            TO_DATE(G1VCRE, 'dd-MM-yyyy'),
            TO_DATE(G1VCRE, 'yyyyMMdd')
        ) AS G1VCRE,
        G1VMDF
    FROM (
        SELECT
            REGEXP_REPLACE(G1PNO,  '^"|"$', '') AS G1PNO,
            REGEXP_REPLACE(GLDE1,  '^"|"$', '') AS GLDE1,
            REGEXP_REPLACE(G1PNOR, '^"|"$', '') AS G1PNOR,
            REGEXP_REPLACE(G1GRPR, '^"|"$', '') AS G1GRPR,
            REGEXP_REPLACE(G1SUBN, '^"|"$', '') AS G1SUBN,
            REGEXP_REPLACE(G1GRPA, '^"|"$', '') AS G1GRPA,
            REGEXP_REPLACE(G1CHRF, '^"|"$', '') AS G1CHRF,
            REGEXP_REPLACE(G1BUY,  '^"|"$', '') AS G1BUY,
            REGEXP_REPLACE(GMSPNO, '^"|"$', '') AS GMSPNO,
            REGEXP_REPLACE(GMPNON, '^"|"$', '') AS GMPNON,
            REGEXP_REPLACE(G1SZUD, '^"|"$', '') AS G1SZUD,
            REGEXP_REPLACE(G1SZUH, '^"|"$', '') AS G1SZUH,
            REGEXP_REPLACE(G1SZUW, '^"|"$', '') AS G1SZUW,
            REGEXP_REPLACE(G1NETW, '^"|"$', '') AS G1NETW,
            REGEXP_REPLACE(GMLT1,  '^"|"$', '') AS GMLT1,
            REGEXP_REPLACE(GMLT3,  '^"|"$', '') AS GMLT3,
            REGEXP_REPLACE(GMZPU,  '^"|"$', '') AS GMZPU,
            REGEXP_REPLACE(GMCUR,  '^"|"$', '') AS GMCUR,
            REGEXP_REPLACE(GMQMIN, '^"|"$', '') AS GMQMIN,
            REGEXP_REPLACE(GMCEX,  '^"|"$', '') AS GMCEX,
            REGEXP_REPLACE(GMCLI,  '^"|"$', '') AS GMCLI,
            REGEXP_REPLACE(GESTOR, '^"|"$', '') AS GESTOR,
            REGEXP_REPLACE(G1XACT, '^"|"$', '') AS G1XACT,
            REGEXP_REPLACE(G1XSTR, '^"|"$', '') AS G1XSTR,
            REGEXP_REPLACE(G1VCRE, '^"|"$', '') AS G1VCRE,
            REGEXP_REPLACE(G1VMDF, '^"|"$', '') AS G1VMDF,
            datalakeFilePath,
            ROW_NUMBER() OVER (PARTITION BY G1PNO ORDER BY datalakeFilePath DESC) AS rn
        FROM {{ source('plaf', 'main_spare_part_data') }}
        WHERE G1PNO IS NOT NULL
    )
    WHERE rn = 1
),

-- =============================================================================
-- CTE 2: Clean and rename columns — apply business rules
-- Strip leading zeros, handle nulls/blanks/placeholder values
-- =============================================================================
cleaned_spare_parts AS (
    SELECT
        REGEXP_REPLACE(G1PNO, '^0+', '')    AS spare_part_no,
        G1PNO                                AS spare_part_no_standard,
        GLDE1                                AS spare_part_desc,
        CASE
            WHEN G1PNOR IS NULL
                OR TRIM(G1PNOR) = ''
                OR LOWER(TRIM(G1PNOR)) = 'null'
                OR TRIM(G1PNOR) = '000000000000000'
            THEN ''
            ELSE G1PNOR
        END                                  AS part_replaced_by,
        G1GRPR                               AS product_grp_id,
        G1SUBN                               AS product_grp_alpha_id,
        G1GRPA                               AS product_subgrp_id,
        G1CHRF                               AS sales_channel_cd,
        G1BUY                                AS buyer_cd,
        CASE
            WHEN TRIM(GMSPNO) RLIKE '^0+$'
                OR GMSPNO IS NULL
                OR TRIM(GMSPNO) = ''
                OR LOWER(TRIM(GMSPNO)) = 'null'
            THEN ''
            ELSE GMSPNO
        END                                  AS supplier_cd,
        CASE
            WHEN GMPNON IS NULL
                OR TRIM(GMPNON) = ''
                OR LOWER(TRIM(GMPNON)) = 'null'
            THEN ''
            ELSE GMPNON
        END                                  AS supplier_part_no,
        G1SZUD                               AS unit_size_depth,
        G1SZUH                               AS unit_size_height,
        G1SZUW                               AS unit_size_width,
        G1NETW                               AS net_weight,
        GMLT1                                AS transport_lead_time,
        GMLT3                                AS part_dependent_lead_time,
        GMZPU                                AS price_eur,
        CASE
            WHEN TRIM(GMCUR) RLIKE '^0+$'
            THEN ''
            ELSE GMCUR
        END                                  AS currency_cd,
        GMQMIN                               AS min_order_qty,
        GMCEX                                AS setup_cost_amt,
        GMCLI                                AS setup_cost_limited_qty,
        GESTOR                               AS warehouse_cd,
        G1XACT                               AS activity_type_cd,
        G1XSTR                               AS structure_type_cd,
        G1VCRE                               AS created_dt,
        G1VMDF                               AS general_dt
    FROM stg_spare_parts
),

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
            FROM {{ source('plaf', 'cdd_sales_channel') }}
            WHERE SALES_CHANNEL_CD IS NOT NULL
        )
        WHERE rn = 1
    ) sc ON sp.sales_channel_cd = sc.SALES_CHANNEL_CD
    LEFT JOIN (
        SELECT WAREHOUSE_CD, WAREHOUSE_LOCATION_NM, WAREHOUSE_COUNTRY_NM
        FROM (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY WAREHOUSE_CD ORDER BY datalakeFilePath DESC) AS rn
            FROM {{ source('plaf', 'cdd_warehouse') }}
            WHERE WAREHOUSE_CD IS NOT NULL
        )
        WHERE rn = 1
    ) wh ON sp.warehouse_cd = wh.WAREHOUSE_CD
    LEFT JOIN (
        SELECT ACTIVITY_TYPE_CD, ACTIVITY_TYPE_DESC
        FROM (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY ACTIVITY_TYPE_CD ORDER BY datalakeFilePath DESC) AS rn
            FROM {{ source('plaf', 'cdd_activity_type') }}
            WHERE ACTIVITY_TYPE_CD IS NOT NULL
        )
        WHERE rn = 1
    ) at ON sp.activity_type_cd = at.ACTIVITY_TYPE_CD
    LEFT JOIN (
        SELECT STRUCTURE_TYPE_CD, STRUCTURE_TYPE_DESC
        FROM (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY STRUCTURE_TYPE_CD ORDER BY datalakeFilePath DESC) AS rn
            FROM {{ source('plaf', 'cdd_structure_type') }}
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

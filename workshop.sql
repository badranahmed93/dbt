# Example source configuration — uncomment and adapt when connecting to real data.
# After updating, replace ref("sample_orders") in model_1.sql with:
#   source("<source_name>", "<table_name>")
#
# The database per environment is resolved by dbt via target.name in profiles.yml:
#   dev     → plaf_dev
#   staging → plaf_acc
#   prod    → plaf_prd
#
# sources:
#   - name: plaf_bronze_internal
#     database: "{{ target.catalog }}"
#     schema: bronze_internal
#     tables:
#       - name: your_table_name
#-- Bronze sources:
#--   - plaf_dev.bronze_internal.rex_aldlg1         (main spare part data)
#--   - plaf_dev.bronze_internal.cdd_sales_channel   (sales channel lookup)
#--   - plaf_dev.bronze_internal.cdd_warehouse       (warehouse lookup)
#--   - plaf_dev.bronze_internal.cdd_activity_type   (activity type lookup)
#--   - plaf_dev.bronze_internal.cdd_structure_type  (structure type lookup)
sources:
  - name: plaf
    database: "{{ target.catalog }}"
    schema: bronze_internal
    tables:
      - name: main_spare_part_data
        identifier: rex_aldlg1
      - name: cdd_sales_channel
      - name: cdd_warehouse 
      - name: cdd_activity_type
      - name: cdd_structure_type 

 

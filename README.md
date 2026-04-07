with 

source as (

    select * from {{ source('plaf', 'cdd_activity_type') }}

),

renamed as (

    select
        activity_type_cd,
        activity_type_desc,
        datalakefilepath,
        datalakefilemodificationtime,
        datalaketimestamp

    from source

)

select * from renamed
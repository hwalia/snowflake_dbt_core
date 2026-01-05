{{
    config(
        materialized='incremental',
        incremental_strategy='append'
    )
}}

with flattened_outputs as (
SELECT
    tx.hash_key,
    tx.block_number,
    tx.block_timestamp, 
    tx.is_coinbase,
    output.value:address::STRING AS output_address, --used double colon to ensure model doesn't interpret datatype wrong
    output.value:value::FLOAT AS output_value,
    output.index AS output_index
FROM {{ ref('stg_btc') }} tx,
    LATERAL FLATTEN(input => tx.outputs) AS output
WHERE output.value:address IS NOT NULL

{% if is_incremental() %}

  -- this filter will only be applied on an incremental run
  -- (uses >= to include records whose timestamp occurred since the last run of this model)
  -- (If BLOCK_TIMESTAMP is NULL or the table is truncated, the condition will always be true and load all records)
  
  --where BLOCK_TIMESTAMP > (select coalesce(max(BLOCK_TIMESTAMP),'1900-01-01') from {{ this }} )

  --since there is already a where clause above in model sql, we need to use AND instead of WHERE
  AND tx.BLOCK_TIMESTAMP > (select coalesce(max(BLOCK_TIMESTAMP),'1900-01-01') from {{ this }} )

{% endif %}
)
SELECT * FROM flattened_outputs
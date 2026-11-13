-- Databricks notebook source
USE CATALOG healthcare_kpi;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.silver.patients AS
WITH p AS (
    SELECT
        CAST(patient_id AS INT)            AS patient_id,
        TRIM(gender)                       AS gender,
        CAST(age AS INT)                   AS age,
        age_group,
        blood_type,
        insurance_type,
        CAST(registration_date AS DATE)    AS registration_date,
        city,
        state,
        CASE city
            WHEN 'Mumbai'    THEN 'Maharashtra'
            WHEN 'Pune'      THEN 'Maharashtra'
            WHEN 'Delhi'     THEN 'Delhi'
            WHEN 'Bengaluru' THEN 'Karnataka'
            WHEN 'Chennai'   THEN 'Tamil Nadu'
            WHEN 'Hyderabad' THEN 'Telangana'
            WHEN 'Kolkata'   THEN 'West Bengal'
            WHEN 'Ahmedabad' THEN 'Gujarat'
        END                                AS expected_state,
        active_status,
        (active_status = 'Deceased')       AS is_deceased
    FROM healthcare_kpi.bronze.patients
)
SELECT *, (state <> expected_state) AS flag_city_state_mismatch
FROM p;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.silver.providers AS
SELECT
    CAST(provider_id AS INT)                  AS provider_id,
    provider_name,
    provider_type,
    specialty,
    department,
    CAST(years_experience AS INT)             AS years_experience,
    CAST(rating AS DOUBLE)                    AS rating,                      -- scale 1-5
    CAST(patient_satisfaction_score AS INT)   AS patient_satisfaction_score,  -- scale 1-10
    CAST(consultation_fee AS INT)             AS consultation_fee,
    CAST(max_patients_per_day AS INT)         AS max_patients_per_day,
    status,
    CAST(join_date AS DATE)                   AS join_date,
    -- 12 providers are named "Nurse ..." but typed "Specialist"
    (provider_name LIKE 'Nurse %' AND provider_type <> 'Nurse') AS flag_name_type_mismatch,
    (provider_name LIKE 'Nurse %')                              AS is_nurse_named
FROM healthcare_kpi.bronze.providers;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.silver.procedures AS
SELECT
    procedure_code,
    procedure_name,
    category,
    CAST(standard_cost AS INT)       AS standard_cost,
    CAST(avg_duration_min AS INT)    AS avg_duration_min
FROM healthcare_kpi.bronze.procedures;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.silver.visit_procedures AS
SELECT
    CAST(visit_procedure_id AS INT)       AS visit_procedure_id,
    CAST(visit_id AS INT)                 AS visit_id,
    procedure_code,
    procedure_name,
    category,
    CAST(actual_cost AS DOUBLE)           AS actual_cost,
    CAST(standard_cost AS DOUBLE)         AS standard_cost,
    CAST(cost_variance_pct AS DOUBLE)     AS cost_variance_pct,
    ROUND(CAST(actual_cost AS DOUBLE) - CAST(standard_cost AS DOUBLE), 2) AS cost_variance_amt,
    CAST(duration_minutes AS INT)         AS duration_minutes,
    outcome                               AS procedure_outcome,
    (complications = 'Yes')               AS has_complication,
    (outcome = 'Cancelled')               AS is_cancelled,
    (outcome IN ('Failed','Complicated')) AS is_adverse_outcome,
    (CAST(actual_cost AS DOUBLE) > CAST(standard_cost AS DOUBLE) * 1.25) AS flag_over_budget_25pct
FROM healthcare_kpi.bronze.visit_procedures;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.silver.visits AS
WITH proc AS (
    SELECT visit_id,
           COUNT(*)                 AS procedure_count,
           SUM(actual_cost)         AS procedure_cost_total,
           SUM(standard_cost)       AS procedure_standard_total
    FROM healthcare_kpi.silver.visit_procedures
    GROUP BY visit_id
),
v AS (
    SELECT
        CAST(visit_id AS INT)                 AS visit_id,
        CAST(patient_id AS INT)               AS patient_id,
        CAST(provider_id AS INT)              AS provider_id,
        CAST(visit_date AS DATE)              AS visit_date,
        visit_month,
        CAST(visit_year AS INT)               AS visit_year,
        visit_quarter,
        visit_type,
        COALESCE(NULLIF(admission_type,'N/A'),'Not Admitted') AS admission_type,
        (is_admitted = 'Yes')                 AS is_admitted,
        CAST(length_of_stay_days AS INT)      AS length_of_stay_days,
        CAST(total_cost AS DOUBLE)            AS total_cost,
        outcome                               AS visit_outcome,
        CAST(discharge_date AS DATE)          AS discharge_date,
        -- Readmission is only measured for discharged patients; 'N/A' = not eligible
        CASE WHEN outcome = 'Discharged' THEN readmission_30days ELSE 'N/A' END AS readmission_30days,
        (outcome = 'Discharged')              AS is_readmission_eligible,
        (cost_outlier = 'Yes')                AS is_cost_outlier
    FROM healthcare_kpi.bronze.visits
)
SELECT
    v.*,
    COALESCE(p.procedure_count, 0)        AS procedure_count,
    COALESCE(p.procedure_cost_total, 0)   AS procedure_cost_total,
    COALESCE(p.procedure_standard_total,0) AS procedure_standard_total,
    -- DQ flags
    (v.visit_date < pt.registration_date) AS flag_visit_before_registration,
    (v.visit_date < pr.join_date)         AS flag_visit_before_provider_join,
    (v.total_cost < COALESCE(p.procedure_cost_total,0)) AS flag_total_cost_below_procedures,
    (v.discharge_date < v.visit_date)     AS flag_discharge_before_visit
FROM v
LEFT JOIN proc p                  ON v.visit_id    = p.visit_id
LEFT JOIN healthcare_kpi.silver.patients pt   ON v.patient_id  = pt.patient_id
LEFT JOIN healthcare_kpi.silver.providers pr  ON v.provider_id = pr.provider_id;

-- COMMAND ----------

SELECT 'patients' AS tbl, COUNT(*) AS `rows` FROM healthcare_kpi.silver.patients
UNION ALL SELECT 'providers',        COUNT(*) FROM healthcare_kpi.silver.providers
UNION ALL SELECT 'procedures',       COUNT(*) FROM healthcare_kpi.silver.procedures
UNION ALL SELECT 'visits',           COUNT(*) FROM healthcare_kpi.silver.visits
UNION ALL SELECT 'visit_procedures', COUNT(*) FROM healthcare_kpi.silver.visit_procedures;

-- COMMAND ----------


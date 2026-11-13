-- Databricks notebook source
USE CATALOG healthcare_kpi;

-- COMMAND ----------

    CREATE OR REPLACE TABLE healthcare_kpi.gold.dim_provider AS
SELECT provider_id, provider_name, provider_type, specialty, department,
       years_experience, rating, patient_satisfaction_score, consultation_fee,
       max_patients_per_day, status, join_date, flag_name_type_mismatch
FROM healthcare_kpi.silver.providers;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.dim_patient AS
SELECT patient_id, gender, age, age_group, blood_type, insurance_type,
       registration_date, city, active_status, is_deceased
FROM healthcare_kpi.silver.patients;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.dim_procedure AS
SELECT procedure_code, procedure_name, category, standard_cost, avg_duration_min
FROM healthcare_kpi.silver.procedures;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.fact_visits AS
SELECT
    v.visit_id, v.patient_id, v.provider_id,
    v.visit_date,
    CAST(date_trunc('month', v.visit_date) AS DATE) AS visit_month_start,
    v.visit_year, v.visit_quarter, v.visit_type, v.admission_type, v.is_admitted,
    v.length_of_stay_days, v.total_cost, v.visit_outcome, v.discharge_date,
    v.readmission_30days, v.is_readmission_eligible, v.is_cost_outlier,
    v.procedure_count, v.procedure_cost_total, v.procedure_standard_total,
    -- denormalised helper columns (make filtering and grouping simple in Power BI)
    pr.department  AS provider_department,
    pr.specialty   AS provider_specialty,
    pt.insurance_type, pt.age_group, pt.city AS patient_city,
    -- data-quality flags travel with the fact so reports can exclude them if needed
    v.flag_visit_before_registration, v.flag_visit_before_provider_join,
    v.flag_total_cost_below_procedures
FROM healthcare_kpi.silver.visits v
LEFT JOIN healthcare_kpi.silver.providers pr ON v.provider_id = pr.provider_id
LEFT JOIN healthcare_kpi.silver.patients  pt ON v.patient_id  = pt.patient_id;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.fact_procedures AS
SELECT
    vp.visit_procedure_id, vp.visit_id, vp.procedure_code,
    v.provider_id, v.patient_id, v.visit_date,
    CAST(date_trunc('month', v.visit_date) AS DATE) AS visit_month_start,
    vp.actual_cost, vp.standard_cost, vp.cost_variance_amt, vp.cost_variance_pct,
    vp.duration_minutes, vp.procedure_outcome, vp.has_complication,
    vp.is_cancelled, vp.is_adverse_outcome, vp.flag_over_budget_25pct
FROM healthcare_kpi.silver.visit_procedures vp
JOIN healthcare_kpi.silver.visits v ON vp.visit_id = v.visit_id;

-- COMMAND ----------

SELECT 'dim_provider' AS tbl, COUNT(*) AS `rows` FROM healthcare_kpi.gold.dim_provider
UNION ALL SELECT 'dim_patient',     COUNT(*) FROM healthcare_kpi.gold.dim_patient
UNION ALL SELECT 'dim_procedure',   COUNT(*) FROM healthcare_kpi.gold.dim_procedure
UNION ALL SELECT 'fact_visits',     COUNT(*) FROM healthcare_kpi.gold.fact_visits
UNION ALL SELECT 'fact_procedures', COUNT(*) FROM healthcare_kpi.gold.fact_procedures;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.kpi_executive_summary AS
WITH v AS (
    SELECT COUNT(*) AS total_visits,
           COUNT(DISTINCT patient_id) AS unique_patients,
           SUM(CASE WHEN is_admitted THEN 1 ELSE 0 END) AS admissions,
           AVG(CASE WHEN is_admitted THEN length_of_stay_days END) AS avg_los_days,
           SUM(CASE WHEN readmission_30days = 'Yes' THEN 1 ELSE 0 END) AS readmissions,
           SUM(CASE WHEN is_readmission_eligible THEN 1 ELSE 0 END) AS discharged_visits,
           SUM(CASE WHEN visit_outcome = 'Deceased' THEN 1 ELSE 0 END) AS deaths,
           SUM(CASE WHEN is_cost_outlier THEN 1 ELSE 0 END) AS cost_outlier_visits
    FROM healthcare_kpi.gold.fact_visits
),
p AS (
    SELECT SUM(CASE WHEN NOT is_cancelled THEN actual_cost ELSE 0 END)   AS actual_cost,
           SUM(CASE WHEN NOT is_cancelled THEN standard_cost ELSE 0 END) AS standard_cost,
           SUM(CASE WHEN NOT is_cancelled THEN 1 ELSE 0 END)             AS procedures_done,
           SUM(CASE WHEN NOT is_cancelled AND has_complication THEN 1 ELSE 0 END) AS complications,
           SUM(CASE WHEN is_cancelled THEN actual_cost ELSE 0 END)       AS cancelled_billed_amt,
           SUM(CASE WHEN is_cancelled THEN 1 ELSE 0 END)                 AS cancelled_procedures
    FROM healthcare_kpi.gold.fact_procedures
)
SELECT
    v.total_visits, v.unique_patients, v.admissions,
    ROUND(100.0 * v.admissions / v.total_visits, 2)                  AS admission_rate_pct,
    ROUND(v.avg_los_days, 2)                                         AS avg_los_days,
    ROUND(100.0 * v.readmissions / NULLIF(v.discharged_visits,0), 2) AS readmission_rate_pct,
    ROUND(100.0 * v.deaths / v.total_visits, 2)                      AS mortality_rate_pct,
    ROUND(100.0 * v.cost_outlier_visits / v.total_visits, 2)         AS cost_outlier_rate_pct,
    p.procedures_done,
    ROUND(100.0 * p.complications / p.procedures_done, 2)            AS complication_rate_pct,
    ROUND(p.actual_cost, 0)                                          AS procedure_actual_cost,
    ROUND(p.standard_cost, 0)                                        AS procedure_standard_cost,
    ROUND(p.actual_cost - p.standard_cost, 0)                        AS cost_overrun_amt,
    ROUND(100.0 * (p.actual_cost - p.standard_cost) / p.standard_cost, 2) AS cost_variance_pct,
    p.cancelled_procedures,
    ROUND(p.cancelled_billed_amt, 0)                                 AS cancelled_billed_amt
FROM v CROSS JOIN p;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.kpi_provider_scorecard AS
WITH vm AS (
    SELECT provider_id,
           COUNT(*) AS total_visits,
           SUM(CASE WHEN is_admitted THEN 1 ELSE 0 END) AS admissions,
           SUM(CASE WHEN is_readmission_eligible THEN 1 ELSE 0 END) AS discharged_visits,
           SUM(CASE WHEN readmission_30days = 'Yes' THEN 1 ELSE 0 END) AS readmissions,
           SUM(CASE WHEN visit_outcome = 'Deceased' THEN 1 ELSE 0 END) AS deaths,
           AVG(CASE WHEN is_admitted THEN length_of_stay_days END) AS avg_los_days,
           SUM(CASE WHEN is_cost_outlier THEN 1 ELSE 0 END) AS cost_outlier_visits,
           COUNT(DISTINCT visit_date) AS active_days
    FROM healthcare_kpi.gold.fact_visits
    GROUP BY provider_id
),
pm AS (
    SELECT provider_id,
           COUNT(*) AS procedures_done,
           SUM(CASE WHEN has_complication THEN 1 ELSE 0 END) AS complications,
           SUM(actual_cost)   AS actual_cost,
           SUM(standard_cost) AS standard_cost,
           SUM(CASE WHEN flag_over_budget_25pct THEN 1 ELSE 0 END) AS over_budget_procs
    FROM healthcare_kpi.gold.fact_procedures
    WHERE NOT is_cancelled
    GROUP BY provider_id
),
daily AS (
    SELECT provider_id, visit_date, COUNT(*) AS n
    FROM healthcare_kpi.gold.fact_visits GROUP BY provider_id, visit_date
),
cap AS (
    SELECT provider_id, AVG(n) AS avg_daily_load, MAX(n) AS peak_daily_load
    FROM daily GROUP BY provider_id
),
metrics AS (
    SELECT
        pr.provider_id, pr.provider_name, pr.provider_type, pr.specialty, pr.department,
        pr.years_experience, pr.rating, pr.patient_satisfaction_score, pr.status,
        pr.max_patients_per_day,
        vm.total_visits, vm.admissions, vm.discharged_visits, vm.readmissions, vm.deaths,
        ROUND(vm.avg_los_days, 2) AS avg_los_days,
        ROUND(100.0 * vm.readmissions / NULLIF(vm.discharged_visits,0), 2) AS readmission_rate_pct,
        ROUND(100.0 * vm.deaths / vm.total_visits, 2)                      AS mortality_rate_pct,
        pm.procedures_done,
        ROUND(100.0 * pm.complications / NULLIF(pm.procedures_done,0), 2)  AS complication_rate_pct,
        ROUND(100.0 * (pm.actual_cost - pm.standard_cost) / NULLIF(pm.standard_cost,0), 2) AS cost_variance_pct,
        ROUND(pm.actual_cost - pm.standard_cost, 0)                        AS cost_overrun_amt,
        ROUND(100.0 * pm.over_budget_procs / NULLIF(pm.procedures_done,0), 2) AS over_budget_rate_pct,
        vm.cost_outlier_visits,
        ROUND(cap.avg_daily_load, 2)  AS avg_daily_load,
        cap.peak_daily_load,
        ROUND(100.0 * cap.avg_daily_load / pr.max_patients_per_day, 1) AS avg_capacity_utilization_pct,
        ROUND(100.0 * cap.peak_daily_load / pr.max_patients_per_day, 1) AS peak_capacity_utilization_pct
    FROM healthcare_kpi.gold.dim_provider pr
    JOIN vm ON pr.provider_id = vm.provider_id
    LEFT JOIN pm  ON pr.provider_id = pm.provider_id
    LEFT JOIN cap ON pr.provider_id = cap.provider_id
),
sysavg AS (   -- hospital-wide averages used for alert flags
    SELECT ROUND(100.0 * SUM(readmissions) / SUM(discharged_visits), 4) AS sys_readm,
           ROUND(100.0 * SUM(complications_t) / SUM(procedures_t), 4)   AS sys_comp
    FROM (SELECT SUM(readmissions) AS readmissions, SUM(discharged_visits) AS discharged_visits,
                 0 AS complications_t, 0 AS procedures_t FROM metrics
          UNION ALL
          SELECT 0, 0, SUM(CASE WHEN has_complication THEN 1 ELSE 0 END), COUNT(*)
          FROM healthcare_kpi.gold.fact_procedures WHERE NOT is_cancelled) x
),
ranked AS (
    SELECT m.*,
        1 - PERCENT_RANK() OVER (ORDER BY readmission_rate_pct)  AS p_readm,
        1 - PERCENT_RANK() OVER (ORDER BY mortality_rate_pct)    AS p_mort,
        1 - PERCENT_RANK() OVER (ORDER BY complication_rate_pct) AS p_comp,
        1 - PERCENT_RANK() OVER (ORDER BY cost_variance_pct)     AS p_cost,
        PERCENT_RANK() OVER (ORDER BY rating)                     AS p_rating,
        PERCENT_RANK() OVER (ORDER BY patient_satisfaction_score) AS p_sat
    FROM metrics m
),
scored AS (
    SELECT r.*,
        ROUND(100 * (p_readm + p_mort + p_comp) / 3, 1) AS quality_score,
        ROUND(100 * p_cost, 1)                           AS cost_score,
        ROUND(100 * (p_rating + p_sat) / 2, 1)           AS experience_score
    FROM ranked r
),
final AS (
    SELECT s.*,
        ROUND(0.40 * quality_score + 0.30 * cost_score + 0.30 * experience_score, 1) AS composite_score
    FROM scored s
)
SELECT
    f.provider_id, f.provider_name, f.provider_type, f.specialty, f.department,
    f.years_experience, f.rating, f.patient_satisfaction_score, f.status,
    f.total_visits, f.admissions, f.discharged_visits, f.readmissions, f.deaths,
    f.avg_los_days, f.readmission_rate_pct, f.mortality_rate_pct,
    f.procedures_done, f.complication_rate_pct, f.cost_variance_pct, f.cost_overrun_amt,
    f.over_budget_rate_pct, f.cost_outlier_visits,
    f.max_patients_per_day, f.avg_daily_load, f.peak_daily_load,
    f.avg_capacity_utilization_pct, f.peak_capacity_utilization_pct,
    f.quality_score, f.cost_score, f.experience_score, f.composite_score,
    RANK() OVER (ORDER BY f.composite_score DESC) AS overall_rank,
    CASE NTILE(3) OVER (ORDER BY f.composite_score DESC)
         WHEN 1 THEN 'Green' WHEN 2 THEN 'Amber' ELSE 'Red' END AS rag_status,
    (f.readmission_rate_pct  > 1.25 * s.sys_readm) AS alert_high_readmission,
    (f.complication_rate_pct > 1.25 * s.sys_comp)  AS alert_high_complications,
    (f.mortality_rate_pct    > 3.0)                AS alert_high_mortality
FROM final f CROSS JOIN sysavg s;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.kpi_group_scorecard AS
WITH vb AS (
    SELECT 'Department' AS dimension_type, provider_department AS dimension_value, * FROM healthcare_kpi.gold.fact_visits
    UNION ALL
    SELECT 'Specialty', provider_specialty, * FROM healthcare_kpi.gold.fact_visits
),
v AS (
    SELECT dimension_type, dimension_value,
           COUNT(*) AS total_visits,
           COUNT(DISTINCT provider_id) AS providers,
           SUM(CASE WHEN is_admitted THEN 1 ELSE 0 END) AS admissions,
           AVG(CASE WHEN is_admitted THEN length_of_stay_days END) AS avg_los_days,
           SUM(CASE WHEN readmission_30days = 'Yes' THEN 1 ELSE 0 END) AS readmissions,
           SUM(CASE WHEN is_readmission_eligible THEN 1 ELSE 0 END) AS discharged_visits,
           SUM(CASE WHEN visit_outcome = 'Deceased' THEN 1 ELSE 0 END) AS deaths,
           SUM(CASE WHEN is_cost_outlier THEN 1 ELSE 0 END) AS cost_outlier_visits,
           AVG(total_cost) AS avg_cost_per_visit
    FROM vb GROUP BY dimension_type, dimension_value
),
pb AS (
    SELECT 'Department' AS dimension_type, f.provider_department AS dimension_value, p.*
    FROM healthcare_kpi.gold.fact_procedures p JOIN healthcare_kpi.gold.fact_visits f ON p.visit_id = f.visit_id
    WHERE NOT p.is_cancelled
    UNION ALL
    SELECT 'Specialty', f.provider_specialty, p.*
    FROM healthcare_kpi.gold.fact_procedures p JOIN healthcare_kpi.gold.fact_visits f ON p.visit_id = f.visit_id
    WHERE NOT p.is_cancelled
),
p AS (
    SELECT dimension_type, dimension_value,
           COUNT(*) AS procedures_done,
           SUM(CASE WHEN has_complication THEN 1 ELSE 0 END) AS complications,
           SUM(actual_cost) AS actual_cost, SUM(standard_cost) AS standard_cost
    FROM pb GROUP BY dimension_type, dimension_value
)
SELECT
    v.dimension_type, v.dimension_value, v.providers, v.total_visits, v.admissions,
    ROUND(v.avg_los_days, 2)                                         AS avg_los_days,
    ROUND(100.0 * v.readmissions / NULLIF(v.discharged_visits,0), 2) AS readmission_rate_pct,
    ROUND(100.0 * v.deaths / v.total_visits, 2)                      AS mortality_rate_pct,
    ROUND(100.0 * p.complications / NULLIF(p.procedures_done,0), 2)  AS complication_rate_pct,
    ROUND(100.0 * (p.actual_cost - p.standard_cost) / NULLIF(p.standard_cost,0), 2) AS cost_variance_pct,
    ROUND(p.actual_cost - p.standard_cost, 0)                        AS cost_overrun_amt,
    ROUND(v.avg_cost_per_visit, 0)                                   AS avg_cost_per_visit,
    v.cost_outlier_visits
FROM v LEFT JOIN p ON v.dimension_type = p.dimension_type AND v.dimension_value = p.dimension_value;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.kpi_procedure_performance AS
WITH base AS (
    SELECT dp.procedure_code, dp.procedure_name, dp.category, dp.avg_duration_min,
           COUNT(*) AS times_performed,
           SUM(fp.actual_cost)       AS actual_cost,
           SUM(fp.standard_cost)     AS standard_cost,
           SUM(fp.cost_variance_amt) AS cost_overrun_amt,
           AVG(fp.duration_minutes)  AS avg_actual_duration,
           SUM(CASE WHEN fp.has_complication THEN 1 ELSE 0 END)       AS complications,
           SUM(CASE WHEN fp.is_adverse_outcome THEN 1 ELSE 0 END)     AS adverse_outcomes,
           SUM(CASE WHEN fp.flag_over_budget_25pct THEN 1 ELSE 0 END) AS over_budget_procs
    FROM healthcare_kpi.gold.fact_procedures fp
    JOIN healthcare_kpi.gold.dim_procedure dp ON fp.procedure_code = dp.procedure_code
    WHERE NOT fp.is_cancelled
    GROUP BY dp.procedure_code, dp.procedure_name, dp.category, dp.avg_duration_min
),
shares AS (
    SELECT b.*,
           100.0 * cost_overrun_amt / SUM(cost_overrun_amt) OVER () AS share_pct
    FROM base b
)
SELECT
    procedure_code, procedure_name, category, times_performed,
    ROUND(actual_cost, 0) AS actual_cost, ROUND(standard_cost, 0) AS standard_cost,
    ROUND(cost_overrun_amt, 0) AS cost_overrun_amt,
    ROUND(100.0 * cost_overrun_amt / standard_cost, 2) AS cost_variance_pct,
    ROUND(share_pct, 2) AS share_of_total_overrun_pct,
    ROUND(SUM(share_pct) OVER (ORDER BY cost_overrun_amt DESC), 2) AS cumulative_overrun_share_pct,
    RANK() OVER (ORDER BY cost_overrun_amt DESC) AS overrun_rank,
    ROUND(100.0 * complications / times_performed, 2)  AS complication_rate_pct,
    ROUND(100.0 * adverse_outcomes / times_performed, 2) AS adverse_outcome_rate_pct,
    ROUND(100.0 * over_budget_procs / times_performed, 2) AS over_budget_rate_pct,
    avg_duration_min AS standard_duration_min,
    ROUND(avg_actual_duration, 1) AS avg_actual_duration_min,
    ROUND(100.0 * (avg_actual_duration - avg_duration_min) / avg_duration_min, 1) AS duration_variance_pct
FROM shares;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.kpi_monthly_trend AS
WITH v AS (
    SELECT visit_month_start,
           COUNT(*) AS total_visits,
           SUM(CASE WHEN is_admitted THEN 1 ELSE 0 END) AS admissions,
           SUM(CASE WHEN readmission_30days = 'Yes' THEN 1 ELSE 0 END) AS readmissions,
           SUM(CASE WHEN is_readmission_eligible THEN 1 ELSE 0 END) AS discharged_visits,
           SUM(CASE WHEN visit_outcome = 'Deceased' THEN 1 ELSE 0 END) AS deaths,
           SUM(total_cost) AS reported_total_cost
    FROM healthcare_kpi.gold.fact_visits GROUP BY visit_month_start
),
p AS (
    SELECT visit_month_start,
           SUM(actual_cost) AS actual_cost, SUM(standard_cost) AS standard_cost,
           COUNT(*) AS procedures_done,
           SUM(CASE WHEN has_complication THEN 1 ELSE 0 END) AS complications
    FROM healthcare_kpi.gold.fact_procedures WHERE NOT is_cancelled GROUP BY visit_month_start
)
SELECT
    v.visit_month_start,
    YEAR(v.visit_month_start) AS visit_year,
    v.total_visits, v.admissions,
    ROUND(100.0 * v.readmissions / NULLIF(v.discharged_visits,0), 2) AS readmission_rate_pct,
    ROUND(100.0 * v.deaths / v.total_visits, 2)                      AS mortality_rate_pct,
    ROUND(100.0 * p.complications / NULLIF(p.procedures_done,0), 2)  AS complication_rate_pct,
    ROUND(p.actual_cost, 0)  AS procedure_actual_cost,
    ROUND(p.actual_cost - p.standard_cost, 0) AS cost_overrun_amt,
    ROUND(100.0 * (p.actual_cost - p.standard_cost) / NULLIF(p.standard_cost,0), 2) AS cost_variance_pct,
    ROUND(v.reported_total_cost, 0) AS reported_total_cost,
    -- partial month flag: Jul-2025 stops on the 24th
    (v.visit_month_start = DATE '2025-07-01') AS is_partial_month
FROM v LEFT JOIN p ON v.visit_month_start = p.visit_month_start;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.kpi_insurance_segment AS
SELECT insurance_type,
       COUNT(*) AS total_visits,
       ROUND(AVG(total_cost), 0) AS avg_cost_per_visit,
       ROUND(100.0 * SUM(CASE WHEN readmission_30days = 'Yes' THEN 1 ELSE 0 END)
             / NULLIF(SUM(CASE WHEN is_readmission_eligible THEN 1 ELSE 0 END),0), 2) AS readmission_rate_pct,
       ROUND(100.0 * SUM(CASE WHEN visit_outcome = 'Deceased' THEN 1 ELSE 0 END) / COUNT(*), 2) AS mortality_rate_pct,
       ROUND(100.0 * SUM(CASE WHEN is_cost_outlier THEN 1 ELSE 0 END) / COUNT(*), 2) AS cost_outlier_rate_pct
FROM healthcare_kpi.gold.fact_visits
GROUP BY insurance_type;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.kpi_cancelled_billed AS
SELECT fp.visit_procedure_id, fp.visit_id, fp.visit_date, fp.provider_id,
       dp.procedure_name, dp.category, fp.actual_cost AS billed_amount
FROM healthcare_kpi.gold.fact_procedures fp
JOIN healthcare_kpi.gold.dim_procedure dp ON fp.procedure_code = dp.procedure_code
WHERE fp.is_cancelled AND fp.actual_cost > 0;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.validation_results AS
SELECT check_name, expected, actual,
       CASE WHEN ABS(expected - actual) <= GREATEST(0.5, 0.00001 * ABS(expected)) THEN 'PASS' ELSE 'FAIL' END AS status
FROM (
  SELECT 'fact_visits rows = silver visits' AS check_name,
         CAST((SELECT COUNT(*) FROM healthcare_kpi.silver.visits) AS DOUBLE) AS expected,
         CAST((SELECT COUNT(*) FROM healthcare_kpi.gold.fact_visits) AS DOUBLE) AS actual
  UNION ALL
  SELECT 'fact_procedures rows = silver visit_procedures',
         CAST((SELECT COUNT(*) FROM healthcare_kpi.silver.visit_procedures) AS DOUBLE),
         CAST((SELECT COUNT(*) FROM healthcare_kpi.gold.fact_procedures) AS DOUBLE)
  UNION ALL
  SELECT 'Provider scorecard visits add up to total visits',
         CAST((SELECT COUNT(*) FROM healthcare_kpi.gold.fact_visits) AS DOUBLE),
         CAST((SELECT SUM(total_visits) FROM healthcare_kpi.gold.kpi_provider_scorecard) AS DOUBLE)
  UNION ALL
  SELECT 'Department scorecard visits add up to total visits',
         CAST((SELECT COUNT(*) FROM healthcare_kpi.gold.fact_visits) AS DOUBLE),
         CAST((SELECT SUM(total_visits) FROM healthcare_kpi.gold.kpi_group_scorecard WHERE dimension_type = 'Department') AS DOUBLE)
  UNION ALL
  SELECT 'Monthly trend visits add up to total visits',
         CAST((SELECT COUNT(*) FROM healthcare_kpi.gold.fact_visits) AS DOUBLE),
         CAST((SELECT SUM(total_visits) FROM healthcare_kpi.gold.kpi_monthly_trend) AS DOUBLE)
  UNION ALL
  SELECT 'Executive actual cost = procedure scorecard actual cost',
         CAST((SELECT procedure_actual_cost FROM healthcare_kpi.gold.kpi_executive_summary) AS DOUBLE),
         CAST((SELECT SUM(actual_cost) FROM healthcare_kpi.gold.kpi_procedure_performance) AS DOUBLE)
  UNION ALL
  SELECT 'Procedure overrun shares add up to 100',
         100.0,
         CAST((SELECT ROUND(SUM(share_of_total_overrun_pct), 0) FROM healthcare_kpi.gold.kpi_procedure_performance) AS DOUBLE)
  UNION ALL
  SELECT 'provider_id is unique in provider scorecard',
         60.0,
         CAST((SELECT COUNT(DISTINCT provider_id) FROM healthcare_kpi.gold.kpi_provider_scorecard) AS DOUBLE)
  UNION ALL
  SELECT 'Cancelled-billed table = executive summary count',
         CAST((SELECT cancelled_procedures FROM healthcare_kpi.gold.kpi_executive_summary) AS DOUBLE),
         CAST((SELECT COUNT(*) FROM healthcare_kpi.gold.kpi_cancelled_billed) AS DOUBLE)
) t;

-- COMMAND ----------

SELECT * FROM healthcare_kpi.gold.validation_results;

-- COMMAND ----------

CREATE OR REPLACE TABLE healthcare_kpi.gold.key_findings AS
WITH ex AS (SELECT * FROM healthcare_kpi.gold.kpi_executive_summary),
top3 AS (SELECT MAX(cumulative_overrun_share_pct) AS share3
         FROM healthcare_kpi.gold.kpi_procedure_performance WHERE overrun_rank <= 3),
topproc AS (SELECT procedure_name, cost_overrun_amt FROM healthcare_kpi.gold.kpi_procedure_performance WHERE overrun_rank = 1),
rd AS (SELECT dimension_value, readmission_rate_pct FROM healthcare_kpi.gold.kpi_group_scorecard
       WHERE dimension_type = 'Department' ORDER BY readmission_rate_pct DESC LIMIT 1),
md AS (SELECT dimension_value, mortality_rate_pct FROM healthcare_kpi.gold.kpi_group_scorecard
       WHERE dimension_type = 'Department' ORDER BY mortality_rate_pct DESC LIMIT 1),
pv AS (SELECT SUM(CASE WHEN rag_status = 'Red' THEN 1 ELSE 0 END) AS red_providers,
              SUM(CASE WHEN alert_high_readmission THEN 1 ELSE 0 END) AS readm_alerts,
              SUM(CASE WHEN alert_high_complications THEN 1 ELSE 0 END) AS comp_alerts,
              SUM(CASE WHEN alert_high_mortality THEN 1 ELSE 0 END) AS mort_alerts
       FROM healthcare_kpi.gold.kpi_provider_scorecard),
rep AS (SELECT SUM(total_cost) AS reported_cost FROM healthcare_kpi.gold.fact_visits)
SELECT 1 AS finding_no, 'Cost control' AS topic,
       CONCAT('Procedures cost Rs ', CAST(ROUND(ex.cost_overrun_amt / 1000000.0, 1) AS STRING),
              ' million (', CAST(ex.cost_variance_pct AS STRING), '%) above standard. The top 3 procedures cause ',
              CAST(top3.share3 AS STRING), '% of the overrun, led by ', topproc.procedure_name, '.') AS finding
FROM ex, top3, topproc
UNION ALL
SELECT 2, 'Billing leakage',
       CONCAT(CAST(ex.cancelled_procedures AS STRING), ' cancelled procedures were still billed, worth Rs ',
              CAST(CAST(ROUND(ex.cancelled_billed_amt, 0) AS BIGINT) AS STRING), '. Every cancelled procedure carries a charge.')
FROM ex
UNION ALL
SELECT 3, 'Quality: readmissions',
       CONCAT(rd.dimension_value, ' has the highest readmission rate at ', CAST(rd.readmission_rate_pct AS STRING),
              '% versus ', CAST(ex.readmission_rate_pct AS STRING), '% hospital-wide.')
FROM rd, ex
UNION ALL
SELECT 4, 'Quality: mortality',
       CONCAT(md.dimension_value, ' has the highest mortality rate at ', CAST(md.mortality_rate_pct AS STRING),
              '% versus ', CAST(ex.mortality_rate_pct AS STRING), '% hospital-wide.')
FROM md, ex
UNION ALL
SELECT 5, 'Provider watchlist',
       CONCAT(CAST(pv.red_providers AS STRING), ' providers are Red. ', CAST(pv.readm_alerts AS STRING),
              ' have readmission >25% above average, ', CAST(pv.comp_alerts AS STRING),
              ' have high complications, ', CAST(pv.mort_alerts AS STRING), ' have mortality above 3%.')
FROM pv
UNION ALL
SELECT 6, 'Data integrity',
       CONCAT('Visit-level total_cost sums to Rs ', CAST(ROUND(rep.reported_cost / 1000000.0, 1) AS STRING),
              ' million but procedure lines sum to Rs ', CAST(ROUND(ex.procedure_actual_cost / 1000000.0, 1) AS STRING),
              ' million. The two sources do not reconcile and need finance review.')
FROM rep, ex;

-- COMMAND ----------

SELECT * FROM healthcare_kpi.gold.key_findings ORDER BY finding_no;

-- COMMAND ----------


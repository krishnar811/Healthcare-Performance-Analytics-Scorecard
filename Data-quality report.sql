-- Databricks notebook source
-- DBTITLE 1,Cell 2
CREATE OR REPLACE TABLE healthcare_kpi.silver.dq_report AS
SELECT * FROM (
  SELECT 'Referential integrity' AS category, 'Visits with unknown patient'  AS check_name,
         COUNT(*) AS records_affected, 'Reject / investigate' AS handling
  FROM healthcare_kpi.silver.visits v LEFT JOIN healthcare_kpi.silver.patients p ON v.patient_id = p.patient_id WHERE p.patient_id IS NULL
  UNION ALL
  SELECT 'Referential integrity', 'Visits with unknown provider', COUNT(*), 'Reject / investigate'
  FROM healthcare_kpi.silver.visits v LEFT JOIN healthcare_kpi.silver.providers p ON v.provider_id = p.provider_id WHERE p.provider_id IS NULL
  UNION ALL
  SELECT 'Referential integrity', 'Procedure lines with unknown visit', COUNT(*), 'Reject / investigate'
  FROM healthcare_kpi.silver.visit_procedures vp LEFT JOIN healthcare_kpi.silver.visits v ON vp.visit_id = v.visit_id WHERE v.visit_id IS NULL
  UNION ALL
  SELECT 'Duplicates', 'Duplicate visit_id', COUNT(*) - COUNT(DISTINCT visit_id), 'Deduplicate'
  FROM healthcare_kpi.silver.visits
  UNION ALL
  SELECT 'Date logic', 'Visit before patient registration', COUNT(*), 'Flagged, kept (registration date unreliable)'
  FROM healthcare_kpi.silver.visits WHERE flag_visit_before_registration
  UNION ALL
  SELECT 'Date logic', 'Visit before provider join date', COUNT(*), 'Flagged, kept'
  FROM healthcare_kpi.silver.visits WHERE flag_visit_before_provider_join
  UNION ALL
  SELECT 'Date logic', 'Discharge before visit', COUNT(*), 'Flagged'
  FROM healthcare_kpi.silver.visits WHERE flag_discharge_before_visit
  UNION ALL
  SELECT 'Financial', 'visits.total_cost < sum of procedure costs', COUNT(*), 'Use procedure actual_cost for cost KPIs'
  FROM healthcare_kpi.silver.visits WHERE flag_total_cost_below_procedures
  UNION ALL
  SELECT 'Financial', 'Cancelled procedures that still carry a cost', COUNT(*), 'Flagged: possible billing leakage'
  FROM healthcare_kpi.silver.visit_procedures WHERE is_cancelled AND actual_cost > 0
  UNION ALL
  SELECT 'Labels', 'Providers named Nurse but typed Specialist', COUNT(*), 'Flagged, analyse by specialty or department'
  FROM healthcare_kpi.silver.providers WHERE flag_name_type_mismatch
  UNION ALL
  SELECT 'Labels', 'Patients whose city does not match state', COUNT(*), 'Use city only for geography'
  FROM healthcare_kpi.silver.patients WHERE flag_city_state_mismatch
  UNION ALL
  SELECT 'Scope', 'Visits in 2025 (partial year, to 24-Jul)', COUNT(*), 'Compare like-for-like periods only'
  FROM healthcare_kpi.silver.visits WHERE visit_year = 2025
  UNION ALL
  SELECT 'Scope', 'Readmission not applicable (not discharged)', COUNT(*), 'Excluded from readmission-rate denominator'
  FROM healthcare_kpi.silver.visits WHERE NOT is_readmission_eligible
);

SELECT * FROM healthcare_kpi.silver.dq_report ORDER BY category, check_name;

-- COMMAND ----------

SELECT * FROM healthcare_kpi.silver.dq_report ORDER BY category, check_name;

-- COMMAND ----------


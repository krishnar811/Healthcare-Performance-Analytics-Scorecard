-- Databricks notebook source
CREATE SCHEMA IF NOT EXISTS healthcare_kpi.bronze;
CREATE SCHEMA IF NOT EXISTS healthcare_kpi.silver;
CREATE SCHEMA IF NOT EXISTS healthcare_kpi.gold;

-- COMMAND ----------

SHOW TABLES IN healthcare_kpi.bronze;

-- COMMAND ----------

ALTER TABLE healthcare_kpi.bronze.patients_raw          RENAME TO healthcare_kpi.bronze.patients;

-- COMMAND ----------

ALTER TABLE healthcare_kpi.bronze.providers_raw         RENAME TO healthcare_kpi.bronze.providers;

-- COMMAND ----------

ALTER TABLE healthcare_kpi.bronze.procedures_raw        RENAME TO healthcare_kpi.bronze.procedures;

-- COMMAND ----------

ALTER TABLE healthcare_kpi.bronze.visits_raw            RENAME TO healthcare_kpi.bronze.visits;

-- COMMAND ----------

ALTER TABLE healthcare_kpi.bronze.visit_procedures_raw  RENAME TO healthcare_kpi.bronze.visit_procedures;

-- COMMAND ----------

SELECT 'patients' AS tbl, COUNT(*) AS `rows` FROM healthcare_kpi.bronze.patients
UNION ALL SELECT 'providers',        COUNT(*) FROM healthcare_kpi.bronze.providers
UNION ALL SELECT 'procedures',       COUNT(*) FROM healthcare_kpi.bronze.procedures
UNION ALL SELECT 'visits',           COUNT(*) FROM healthcare_kpi.bronze.visits
UNION ALL SELECT 'visit_procedures', COUNT(*) FROM healthcare_kpi.bronze.visit_procedures;

-- COMMAND ----------

SELECT 'admission_type' AS col, admission_type AS value, COUNT(*) AS n FROM healthcare_kpi.bronze.visits GROUP BY admission_type
UNION ALL
SELECT 'readmission_30days', readmission_30days, COUNT(*) FROM healthcare_kpi.bronze.visits GROUP BY readmission_30days;
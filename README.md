# Healthcare-Performance-Analytics-Scorecard

An end-to-end healthcare analytics project built using **Databricks, Python, SQL, and Power BI** to monitor hospital operational performance, clinical quality, provider efficiency, patient demographics, and cost outliers.

This project was designed for the **Business Technology Solutions Associate – Gen AI** role at **ZS Associates**, with a strong focus on SQL, Python, Power BI, data quality, KPI validation, and business storytelling.

---

## Project Overview

Hospitals generate large amounts of operational and clinical data across patients, providers, visits, and procedures. However, this data is often stored in separate systems and is difficult for decision-makers to analyze.

This project builds a complete healthcare analytics pipeline that:

- Cleans and validates raw healthcare data
- Creates business-ready analytical datasets
- Calculates healthcare KPIs using both Python and SQL
- Detects cost and length-of-stay outliers
- Builds Power BI-ready SQL views
- Presents insights through a five-page executive dashboard

---

## Business Objectives

The solution helps hospital management answer questions such as:

- Is patient visit volume increasing or decreasing?
- Which departments have the highest average length of stay?
- What is the hospital readmission rate?
- Which procedures have the highest cost variance?
- Which providers are most efficient?
- Which procedures or specialties have high complication rates?
- Which patient segments use hospital services most frequently?
- Where are the largest cost outliers?

---

## Technology Stack

| Area | Technology |
|---|---|
| Development Platform | Databricks |
| Data Processing | Python, pandas, NumPy |
| Data Visualization | Matplotlib, Seaborn |
| SQL Analysis | Databricks SQL |
| Storage | CSV, Delta Tables |
| Dashboard | Power BI |
| Version Control | GitHub |

> PySpark was intentionally not used. All data preparation and feature engineering were completed using pandas.

---

## Dataset Overview

The project uses five healthcare datasets.

| Dataset | Rows | Description |
|---|---:|---|
| `patients.csv` | 1,500 | Patient demographics, insurance, location, and registration details |
| `providers.csv` | 60 | Provider details, specialties, ratings, satisfaction, and capacity |
| `visits.csv` | 5,000 | Main fact table containing hospital visits, costs, outcomes, and readmissions |
| `procedures.csv` | 25 | Procedure master data with standard cost and duration |
| `visit_procedures.csv` | 13,369 | Visit-procedure mapping with actual cost, variance, outcomes, and complications |

---

## Data Model

```text
patients
   |
   | patient_id
   v
visits ---------------- providers
   |                      ^
   | visit_id             | provider_id
   v                      |
visit_procedures ---------
   |
   | procedure_code
   v
procedures
```

### Key Relationships

- `patients.patient_id` → `visits.patient_id`
- `providers.provider_id` → `visits.provider_id`
- `visits.visit_id` → `visit_procedures.visit_id`
- `procedures.procedure_code` → `visit_procedures.procedure_code`

---

## Project Architecture

The project follows a simplified Medallion Architecture.

```text
Raw CSV Files
      |
      v
Bronze Layer
Raw data stored with ingestion metadata
      |
      v
Silver Layer
Cleaned, validated, and standardized datasets
      |
      v
Gold Layer
KPI tables and Power BI-ready SQL views
      |
      v
Power BI Dashboard
```

### Databricks Structure

```text
Catalog: healthcare_kpi

Schemas:
- healthcare_kpi.bronze
- healthcare_kpi.silver
- healthcare_kpi.gold
```

---

## Project Workflow

### 1. Data Ingestion

- Loaded all five CSV files using pandas
- Added source and ingestion metadata
- Stored raw data in the Bronze layer
- Verified row counts and column structure

### 2. Data Quality Checks

The following validations were performed:

- Null count by column
- Duplicate row detection
- Duplicate primary-key detection
- Data-type validation
- Invalid category checks
- Negative cost checks
- Invalid age and rating checks
- Date consistency checks
- Referential integrity checks

### 3. Data Cleaning

- Converted date columns to datetime format
- Standardized text values
- Replaced valid missing categories with `N/A`
- Removed invalid and duplicate records
- Corrected numeric data types
- Validated foreign-key relationships
- Recalculated derived date fields where required

### 4. Feature Engineering

New analytical columns included:

- `year_month`
- `month_name`
- `quarter`
- `admitted_flag`
- `readmitted_flag`
- `discharged_flag`
- `cost_difference`
- `recalculated_variance_pct`
- `high_cost_variance_flag`
- `complication_flag`
- `los_category`
- `cost_band`
- `provider_experience_band`

### 5. KPI Calculation

All major KPIs were calculated using both:

- Python with pandas
- SQL in Databricks

The results were reconciled to confirm consistency.

### 6. Exploratory Data Analysis

EDA was completed using Matplotlib and Seaborn.

### 7. Outlier Detection

- IQR method for unusually high visit costs
- Z-score method for unusually long length of stay
- Comparison with the existing `cost_outlier` flag
- Creation of a consolidated outlier summary table

### 8. Power BI Integration

Gold-layer tables and SQL views were connected to Power BI to build a five-page dashboard.

---

## Key Healthcare KPIs

### KPI 1: Monthly Visit Volume

Measures:

- Total visits
- Total revenue
- Average cost per visit

### KPI 2: Length of Stay by Department

Average length of stay for admitted patients, grouped by provider department.

### KPI 3: Readmission Rate

```text
Readmission Rate =
Readmissions within 30 days / Discharged visits × 100
```

### KPI 4: Cost Variance

```text
Cost Variance % =
(Actual Cost - Standard Cost) / Standard Cost × 100
```

Procedures with more than 20% variance are flagged.

### KPI 5: Provider Efficiency Score

The score combines:

- Patients seen
- Provider rating
- Patient satisfaction
- Average admitted length of stay

```text
Efficiency Score =
(Patients Seen × Rating × Satisfaction) / (1 + Average LOS)
```

### KPI 6: Complication Rate

```text
Complication Rate =
Procedures with complications / Total procedures × 100
```

### KPI 7: Outcome Distribution

Visit outcomes analyzed by:

- Overall outcome
- Visit type
- Department

### KPI 8: Patient Demographics

Patient distribution analyzed by:

- Age group
- Gender
- Insurance type
- City
- State

---

## Validated KPI Results

| KPI | Result |
|---|---:|
| Total Patients | 1,500 |
| Total Visits | 5,000 |
| Readmission Rate | 7.77% |
| Average LOS | 3.21 days |
| Cost Outlier Rate | 1.82% |
| Complication Rate | 4.23% |
| Average Provider Rating | 4.14 / 5 |
| Average Patient Satisfaction | 7.38 / 10 |

---

## Exploratory Data Analysis

The following visualizations were created:

- Monthly visit-volume trend
- Total-cost distribution histogram
- Length-of-stay box plot by visit type
- Readmission-rate heatmap
- Provider rating versus patient satisfaction scatter plot
- Top 10 procedures by cost variance
- Outcome distribution pie chart
- Insurance type by age-group stacked bar chart

---

## Outlier Detection

### Cost Outliers

The IQR method was used:

```text
IQR = Q3 - Q1

Lower Bound = Q1 - 1.5 × IQR
Upper Bound = Q3 + 1.5 × IQR
```

Visits outside the expected cost range were flagged.

### Length-of-Stay Outliers

The Z-score method was used:

```text
Z-score = (Value - Mean) / Standard Deviation
```

Records with an absolute Z-score greater than 3 were treated as unusually long stays.

### Final Outlier Table

The output includes:

- Visit ID
- Patient ID
- Provider ID
- Total cost
- Length of stay
- Outlier reason
- Detection method
- Severity

---

## SQL Views for Power BI

The following views were created:

### `v_monthly_kpis`

Contains:

- Year-month
- Total visits
- Total revenue
- Average cost
- Average LOS
- Readmission count
- Readmission rate

### `v_provider_performance`

Contains:

- Provider details
- Patients seen
- Average cost
- Average LOS
- Rating
- Satisfaction
- Efficiency score

### `v_procedure_analysis`

Contains:

- Procedure details
- Times performed
- Average actual cost
- Average standard cost
- Cost variance
- Complication rate

### `v_patient_demographics`

Contains:

- Age group
- Gender
- Insurance type
- City
- Patient count
- Average visits per patient
- Total revenue

### `v_cost_outliers`

Contains:

- Visit and patient details
- Total cost
- Expected cost range
- Outlier reason
- Severity

---

## Power BI Dashboard

The final dashboard contains five pages.

### Page 1: Executive Summary

- Total Patients
- Total Visits
- Average LOS
- Readmission Rate
- Total Revenue
- Average Provider Rating
- Monthly visit trend
- Readmission gauge
- Year, quarter, and department slicers

### Page 2: Patient Demographics

- Age pyramid
- Insurance-type mix
- Top cities
- Patient distribution by state
- Age-group and gender slicers

### Page 3: Cost and Efficiency

- Average cost by visit type
- LOS versus total-cost scatter plot
- Top cost-outlier table
- Monthly revenue trend
- Visit-type and outlier slicers

### Page 4: Provider Performance

- Provider ranking table
- Rating versus satisfaction scatter plot
- Patients-seen bubble size
- Average LOS by department
- Department, specialty, and provider-type slicers

### Page 5: Quality Metrics

- Complication-rate gauge
- Readmission rate by age group
- Monthly readmission trend
- High-complication procedures
- Procedure-category and visit-type slicers

---

## Main DAX Measures

```DAX
Total Patients =
DISTINCTCOUNT(visits[patient_id])
```

```DAX
Total Visits =
COUNTROWS(visits)
```

```DAX
Avg LOS =
AVERAGEX(
    FILTER(
        visits,
        visits[is_admitted] = "Yes"
    ),
    visits[length_of_stay_days]
)
```

```DAX
Readmission Rate =
DIVIDE(
    CALCULATE(
        COUNTROWS(visits),
        visits[readmission_30days] = "Yes"
    ),
    CALCULATE(
        COUNTROWS(visits),
        visits[outcome] = "Discharged"
    ),
    0
) * 100
```

```DAX
Total Revenue =
SUM(visits[total_cost])
```

```DAX
Avg Cost per Visit =
DIVIDE(
    [Total Revenue],
    [Total Visits],
    0
)
```

```DAX
Cost Outlier Count =
CALCULATE(
    COUNTROWS(visits),
    visits[cost_outlier] = "Yes"
)
```

```DAX
Avg Provider Rating =
AVERAGE(providers[rating])
```

```DAX
Avg Patient Satisfaction =
AVERAGE(providers[patient_satisfaction_score])
```

```DAX
Complication Rate =
DIVIDE(
    CALCULATE(
        COUNTROWS(visit_procedures),
        visit_procedures[complications] = "Yes"
    ),
    COUNTROWS(visit_procedures),
    0
) * 100
```

```DAX
Revenue per Provider =
DIVIDE(
    [Total Revenue],
    DISTINCTCOUNT(visits[provider_id]),
    0
)
```

```DAX
Patients per Provider =
DIVIDE(
    [Total Visits],
    DISTINCTCOUNT(visits[provider_id]),
    0
)
```

---

## Repository Structure

```text
Healthcare-KPI-Performance-Scorecard/
│
├── README.md
│
├── data/
│   ├── raw/
│   └── cleaned/
│
├── notebooks/
│   ├── 00_Project_Setup.py
│   ├── 01_Data_Quality_and_Cleaning.py
│   ├── 02_Feature_Engineering.py
│   ├── 03_KPI_Calculation_Python.py
│   ├── 04_Exploratory_Data_Analysis.py
│   ├── 05_Outlier_Detection.py
│   └── 06_Create_Gold_Tables.py
│
├── sql/
│   ├── create_tables.sql
│   ├── kpi_queries.sql
│   ├── powerbi_views.sql
│   └── validation_queries.sql
│
├── powerbi/
│   ├── Healthcare_KPI_Scorecard.pbix
│   ├── dax_measures.md
│   └── dashboard_screenshots/
│
├── outputs/
│   ├── charts/
│   ├── data_quality_summary.csv
│   ├── kpi_validation.csv
│   └── outlier_summary.csv
│
└── documentation/
    ├── data_dictionary.md
    ├── project_summary.md
    ├── architecture.md
    └── interview_questions.md
```

---

## How to Run the Project

### 1. Clone the Repository

```bash
git clone https://github.com/your-username/Healthcare-KPI-Performance-Scorecard.git
cd Healthcare-KPI-Performance-Scorecard
```

### 2. Upload Raw Files to Databricks

Upload the five CSV files to a Databricks Unity Catalog volume.

Suggested path:

```text
/Volumes/healthcare_kpi/bronze/raw_files/
```

### 3. Create the Databricks Catalog and Schemas

```sql
CREATE CATALOG IF NOT EXISTS healthcare_kpi;

CREATE SCHEMA IF NOT EXISTS healthcare_kpi.bronze;
CREATE SCHEMA IF NOT EXISTS healthcare_kpi.silver;
CREATE SCHEMA IF NOT EXISTS healthcare_kpi.gold;
```

### 4. Run the Databricks Notebooks

Run the notebooks in this order:

```text
00_Project_Setup
01_Data_Quality_and_Cleaning
02_Feature_Engineering
03_KPI_Calculation_Python
04_Exploratory_Data_Analysis
05_Outlier_Detection
06_Create_Gold_Tables
07_SQL_KPI_Validation
08_SQL_PowerBI_Views
09_Final_Data_Validation
```

### 5. Connect Power BI

- Open Power BI Desktop
- Select the Databricks connector
- Enter the Databricks server hostname and HTTP path
- Select the Gold SQL views
- Create relationships
- Add DAX measures
- Build the five dashboard pages

---

## Key Business Insights

### 1. Readmission Performance

The overall readmission rate is **7.77%**, which is below the proposed 10% target. However, performance should also be evaluated by age group, visit type, department, and provider to identify high-risk segments.

### 2. Cost Control

Approximately **1.82% of visits** are marked as cost outliers. Even though the percentage is small, these cases can represent a significant financial impact and should be reviewed by visit type, procedure, department, and provider.

### 3. Quality of Care

The overall complication rate is **4.23%**, below the suggested 5% target. Procedures with high complication rates or high cost variance should receive targeted clinical and operational review.

---

## Recommendations

- Create targeted discharge and follow-up plans for high-readmission patient groups
- Review procedures with more than 20% cost variance
- Investigate providers with high average LOS and high average cost
- Monitor high-risk procedures with elevated complication rates
- Implement department-specific benchmarks instead of relying only on hospital-wide averages
- Track monthly trends to detect early deterioration in quality or cost performance

---

## Skills Demonstrated

- Python and pandas data cleaning
- SQL joins, aggregations, CTEs, and window functions
- Data-quality validation
- Referential-integrity testing
- Feature engineering
- KPI development
- Statistical outlier detection
- Databricks Medallion Architecture
- Delta table creation
- Power BI data modeling
- DAX measure development
- Healthcare business analysis
- Executive dashboard storytelling

---

## Interview Talking Points

1. Built an end-to-end healthcare analytics pipeline using Databricks, pandas, SQL, and Power BI without using PySpark.

2. Calculated and reconciled healthcare KPIs independently in Python and SQL to validate accuracy.

3. Combined operational, clinical, financial, patient, and provider data into a single executive performance scorecard.

4. Used IQR and Z-score methods to detect cost and length-of-stay outliers.

5. Designed Power BI-ready Gold views to separate analytical logic from dashboard presentation.

---

## Future Enhancements

- Add predictive modeling for 30-day readmission risk
- Add provider and department benchmarking
- Add forecasting for monthly visits and revenue
- Add natural-language KPI explanations using Gen AI
- Add automated data-quality alerts
- Add role-based dashboard access
- Add patient-risk segmentation
- Deploy the pipeline as a scheduled Databricks workflow

---

## Author

**Krishna Rathi**

Aspiring Data Analyst and Business Technology professional with skills in:

- SQL
- Python
- Power BI
- Databricks
- Data Analytics
- Business Intelligence
- Gen AI

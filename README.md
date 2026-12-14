# E-Commerce Sales Funnel, Time-to-Conversion & Revenue Analysis (SQL Server)

An end-to-end SQL analytics project examining 30 days of e-commerce clickstream data (`dbo.user_events_staging`) to evaluate customer drop-off across a 5-stage purchase funnel, measure conversion velocity between stages, and quantify revenue efficiency across acquisition channels.

---

## Business Problem & Objectives

Standard event counts often overstate conversion rates by counting users who trigger late-stage events out of order or without completing prerequisite steps. This project applies ** chronological progression** per user to answer three core business questions:

1. **Funnel Conversion & Drop-Off:** Where do users abandon the journey across `page_view → add_to_cart → checkout_start → payment_info → purchase`?
2. **Conversion Velocity (Time-to-Conversion):** How quickly do buyers move through each stage, and where does friction slow them down?
3. **Channel Revenue Efficiency:** Which `traffic_source` channels generate the highest **Revenue per Visitor (RPV)**, **Average Order Value (AOV)**, and **overall conversion rate**?

---

## Dataset Overview

* **Source Table:** `dbo.user_events_staging`
* **Analysis Window:** Rolling 30-day period anchored to the latest recorded timestamp (`MAX(event_date)`) in the dataset.
* **Key Columns:**

| Column | Description |
| :--- | :--- |
| `event_id` | Unique identifier for each logged user interaction |
| `user_id` | Unique customer/visitor identifier |
| `event_type` | Funnel action (`page_view`, `add_to_cart`, `checkout_start`, `payment_info`, `purchase`) |
| `event_date` | Microsecond-precision event timestamp (`DATETIME2`) |
| `product_id` | Product identifier associated with the event |
| `amount` | Transaction dollar value (populated on `purchase` events) |
| `traffic_source` | Acquisition channel (`organic`, `social`, etc.) |

---

## Analytical Methodology & SQL Techniques

To prevent double-counting and ensure analytical accuracy in T-SQL (SQL Server), the pipeline implements the following design choices:

* **Strict Sequential Funnel Progression:** Uses conditional aggregation (`MIN(CASE WHEN event_type = ... THEN event_date END)`) per `user_id` followed by nested chronological comparisons (`t1 <= t2 <= t3 <= t4 <= t5`) so users only advance to stage $N$ if they completed stages $1$ through $N-1$ in order.
* **First-Touch Channel Attribution:** Applies `ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY event_date ASC)` to attribute each user's downstream conversion and revenue to the acquisition channel that first brought them to the site.
* **Skew-Resistant Duration Metrics:** Computes stage-to-stage elapsed time in seconds (`DATEDIFF(SECOND, ...)` converted to decimal minutes) and reports both **mean (`AVG`)** and **median (`PERCENTILE_CONT(0.5)`)** to prevent long-tail multi-day shoppers from distorting baseline conversion times.
* **Modular Temp-Table Architecture:** Materializes the cleaned user-level funnel state once into `#user_funnel` so downstream conversion, velocity, and revenue queries execute without redundant table scans.
* **Safe Arithmetic:** Uses `NULLIF(..., 0)` and explicit decimal casting (`100.0`) to prevent divide-by-zero errors and integer truncation.

---

## Repository Structure

```text
├── sql/
│   └── SalesAnalysis.sql  
├── results/
│   ├── 01_Defining_sales_and_their_different_stages.csv      
│   ├── 02_Funnel_by_traffic_source.csv   
│   └── 03_Time_to_conversion_analysis.csv      
|   └── 04_Traffic_source_time_conversion_analysis.csv
|   └── 05_Revenue_AOV_and_revenue_per_visitor_by_traffic_source.csv
|   └── 06_Potential_revenue_funnel_&_drop-off_value_(where_money_leaks).csv
|   └── 07_Abandoned_Cart_&_Checkout_Revenue.csv    
└── README.md

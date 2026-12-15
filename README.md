# E-Commerce Sales Funnel, Time-to-Conversion & Revenue Analysis (SQL Server & Tableau)

An end-to-end SQL and Tableau analytics project examining 30 days of e-commerce clickstream data (`dbo.user_events_staging`) to evaluate customer drop-off across a 5-stage purchase funnel, measure conversion velocity between stages, and quantify revenue efficiency across acquisition channels[cite: 1].

**[View the Interactive Tableau Dashboard](https://public.tableau.com/views/E-commerceSalesAnalysis_17973404170690/Dashboard1?:language=en-GB&:sid=&:redirect=auth&:display_count=n&:origin=viz_share_link)**

---

## Business Problem & Objectives

Standard event counts often overstate conversion rates by counting users who trigger late-stage events out of order or without completing prerequisite steps. This project applies **strict chronological progression** per user to answer three core business questions:

1. **Funnel Conversion & Drop-Off:** Where do users abandon the journey across `page_view → add_to_cart → checkout_start → payment_info → purchase`?
2. **Conversion Velocity (Time-to-Conversion):** How quickly do buyers move through each stage, and where does friction slow them down?
3. **Channel Revenue Efficiency:** Which `traffic_source` channels generate the highest **Revenue per Visitor (RPV)**, **Average Order Value (AOV)**, and **overall conversion rate**?[cite: 1]

---

## Interactive Dashboard (Tableau Public)

Explore the live dashboard here: **[E-Commerce Sales Funnel & Revenue Analysis Dashboard](https://public.tableau.com/views/E-commerceSalesAnalysis_17973404170690/Dashboard1?:language=en-GB&:sid=&:redirect=auth&:display_count=n&:origin=viz_share_link)**

### Dashboard Highlights
* **5-Stage Sequential Sales Funnel:** Visualizes user volume and step-to-step conversion drop-off from `page_view` through `purchase`.
* **Channel Revenue & Efficiency Breakdown:** Compares `traffic_source` performance across total revenue, conversion rate, Average Order Value (AOV), and Revenue per Visitor (RPV).
* **Time-to-Conversion Velocity:** Highlights elapsed conversion times across funnel transitions to pinpoint checkout and payment friction.
* **Interactive Cross-Filtering:** Clicking any acquisition channel dynamically filters the funnel stages and conversion velocity metrics.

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
| `traffic_source` | Acquisition channel (`organic`, `social`, etc.) |[cite: 1]

---

## Analytical Methodology & SQL Techniques

To prevent double-counting and ensure analytical accuracy in T-SQL (SQL Server), the pipeline implements the following design choices:

* **Strict Sequential Funnel Progression:** Uses conditional aggregation (`MIN(CASE WHEN event_type = ... THEN event_date END)`) per `user_id` followed by nested chronological comparisons (`t1 <= t2 <= t3 <= t4 <= t5`) so users only advance to stage $N$ if they completed stages $1$ through $N-1$ in order.
* **First-Touch Channel Attribution:** Applies `ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY event_date ASC)` to attribute each user's downstream conversion and revenue to the acquisition channel that first brought them to the site.
* **Skew-Resistant Duration Metrics:** Computes stage-to-stage elapsed time in seconds (`DATEDIFF(SECOND, ...)` converted to decimal minutes) and reports both **mean (`AVG`)** and **median (`PERCENTILE_CONT(0.5)`)** to prevent long-tail multi-day shoppers from distorting baseline conversion times.
* **Modular Temp-Table & View Architecture:** Materializes user-level funnel state into `#user_funnel` for multi-step SQL reporting and exposes a unified user-level view (`dbo.vw_tableau_user_funnel`) to power the Tableau Public dashboard.
* **Safe Arithmetic:** Uses `NULLIF(..., 0)` and explicit decimal casting (`100.0`) to prevent divide-by-zero errors and integer truncation[cite: 1].

---

## Repository Structure

```text
├── sql/
│   └── SalesAnalysis.sql  
├── results/
│   ├── 01_Defining_sales_and_their_different_stages.csv      
│   ├── 02_Funnel_by_traffic_source.csv   
│   ├── 03_Time_to_conversion_analysis.csv      
│   ├── 04_Traffic_source_time_conversion_analysis.csv
│   ├── 05_Revenue_AOV_and_revenue_per_visitor_by_traffic_source.csv
│   ├── 06_Potential_revenue_funnel_&_drop-off_value_(where_money_leaks).csv
│   └── 07_Abandoned_Cart_&_Checkout_Revenue.csv    
└── README.md
```[cite: 1]

---

## Key Findings *(Update with Your Query Outputs)*

### 1. Overall Funnel Performance
| Funnel Stage | Users | Step Conversion Rate | Overall Conversion Rate |
| :--- | :---: | :---: | :---: |
| **1. Page View** | `—` | — | `100.00%` |
| **2. Add to Cart** | `—` | `—%` | `—%` |
| **3. Checkout Start** | `—` | `—%` | `—%` |
| **4. Payment Info** | `—` | `—%` | `—%` |
| **5. Purchase** | `—` | `—%` | `—%` |

* **Primary Bottleneck:** *[e.g., The sharpest drop-off occurs between `page_view` and `add_to_cart` (`X%` conversion), while checkout-to-purchase completion remains strong at `Y%`.]*

### 2. Time-to-Conversion Velocity
| Stage Transition | Average (Mins) | Median (Mins) |
| :--- | :---: | :---: |
| **View → Cart** | `—` | `—` |
| **Cart → Checkout** | `—` | `—` |
| **Checkout → Payment** | `—` | `—` |
| **Payment → Purchase** | `—` | `—` |
| **Total (View → Purchase)** | `—` | `—` |

* **Velocity Insight:** *[e.g., Median view-to-purchase time is `X` minutes compared to an average of `Y` minutes, indicating that most buyers convert within a single session while a smaller cohort returns hours or days later.]*

### 3. Revenue & Channel Efficiency (`traffic_source`)
| Traffic Source | Visitors | Buyers | Conversion % | Total Revenue | AOV | Revenue / Visitor (RPV) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **`organic`** | `—` | `—` | `—%` | `$—` | `$—` | `$—` |
| **`social`** | `—` | `—` | `—%` | `$—` | `$—` | `$—` |

* **Channel Insight:** *[e.g., `organic` drives the highest Revenue per Visitor (`$X.XX`), whereas `social` brings high top-of-funnel volume with lower cart-to-checkout completion.]*

---

## Actionable Recommendations

1. **Target Highest-Friction Drop-Off Stage:** *[e.g., Audit product detail pages and shipping transparency to lift `view → cart` and `cart → checkout` conversion rates.]*
2. **Optimize Acquisition Spend by RPV:** *[e.g., Prioritize budget toward channels with higher Revenue per Visitor (`RPV`) rather than top-of-funnel click volume alone.]*
3. **Trigger Timed Cart-Abandonment Nudges:** *[e.g., Deploy automated email/push reminders shortly after the median `cart → purchase` window (`X` minutes) to recover high-intent abandoners.]*

---

## How to Run

1. **SQL Analysis:** Open **SQL Server Management Studio (SSMS)** or **Azure Data Studio**, connect to the database containing `dbo.user_events_staging`, and execute `sql/SalesAnalysis.sql`[cite: 1].
2. **Tableau Visualization:** Export the user-level funnel view (`SELECT * FROM dbo.vw_tableau_user_funnel;`) to CSV or view the live published dashboard on **[Tableau Public](https://public.tableau.com/views/E-commerceSalesAnalysis_17973404170690/Dashboard1?:language=en-GB&:sid=&:redirect=auth&:display_count=n&:origin=viz_share_link)**.

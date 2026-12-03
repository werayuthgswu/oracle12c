-- 1. Cleaned and enriched track catalog
CREATE TABLE trk_track_clean AS
SELECT t.track_id,
       TRIM(t.name)                         AS track_name,
       t.album_id,
       NVL(TRIM(al.title), 'Unknown Album') AS album_title,
       ar.artist_id,
       NVL(TRIM(ar.name), 'Unknown Artist') AS artist_name,
       t.media_type_id,
       NVL(TRIM(mt.name), 'Unknown Media')  AS media_type_name,
       t.genre_id,
       NVL(TRIM(g.name), 'Unknown Genre')   AS genre_name,
       NVL(TRIM(t.composer), 'Unknown')     AS composer_name,
       t.milliseconds                       AS duration_ms,
       ROUND(t.milliseconds / 1000, 2)      AS duration_sec,
       ROUND(t.milliseconds / 60000, 2)     AS duration_min,
       t.bytes                              AS file_bytes,
       NVL(t.unit_price, 0)                 AS unit_price,
       SYSTIMESTAMP                         AS loaded_at
FROM track t
LEFT JOIN album al
       ON t.album_id = al.album_id
LEFT JOIN artist ar
       ON al.artist_id = ar.artist_id
LEFT JOIN media_type mt
       ON t.media_type_id = mt.media_type_id
LEFT JOIN genre g
       ON t.genre_id = g.genre_id;

-- 2. Cleaned customer and support rep attributes
CREATE TABLE trk_customer_clean AS
SELECT c.customer_id,
       TRIM(c.first_name)                   AS first_name,
       TRIM(c.last_name)                    AS last_name,
       TRIM(c.first_name) || ' ' || TRIM(c.last_name) AS full_name,
       NVL(TRIM(c.company), 'Individual')   AS company_name,
       LOWER(TRIM(c.email))                 AS email,
       NVL(TRIM(c.city), 'Unknown')         AS customer_city,
       NVL(TRIM(c.state), 'N/A')            AS customer_state,
       NVL(TRIM(c.country), 'Unknown')      AS customer_country,
       NVL(TRIM(c.postal_code), 'N/A')      AS postal_code,
       c.support_rep_id,
       CASE
         WHEN e.employee_id IS NOT NULL
         THEN TRIM(e.first_name) || ' ' || TRIM(e.last_name)
         ELSE 'Unassigned'
       END                                  AS support_rep_name,
       NVL(TRIM(e.title), 'N/A')            AS support_rep_title,
       SYSTIMESTAMP                         AS loaded_at
FROM customer c
LEFT JOIN employee e
       ON c.support_rep_id = e.employee_id;

-- 3. Denormalized sales line items with calculated line totals
CREATE TABLE trk_invoice_line_denorm AS
SELECT il.invoice_line_id,
       il.invoice_id,
       i.customer_id,
       il.track_id,
       TRUNC(i.invoice_date)                AS invoice_date,
       TO_CHAR(i.invoice_date, 'YYYY-MM')   AS invoice_year_month,
       EXTRACT(YEAR FROM i.invoice_date)    AS invoice_year,
       NVL(TRIM(i.billing_country), 'Unknown') AS billing_country,
       NVL(TRIM(i.billing_city), 'Unknown')    AS billing_city,
       il.quantity,
       il.unit_price,
       ROUND(il.quantity * il.unit_price, 2) AS line_amount,
       i.total                              AS invoice_total,
       SYSTIMESTAMP                         AS loaded_at
FROM invoice_line il
JOIN invoice i
  ON il.invoice_id = i.invoice_id;

---- mart

-- 1. Track Dimension
CREATE TABLE dim_track AS
SELECT ROW_NUMBER() OVER (ORDER BY track_id) AS track_sk,
       track_id,
       track_name,
       album_id,
       album_title,
       artist_id,
       artist_name,
       genre_id,
       genre_name,
       media_type_id,
       media_type_name,
       composer_name,
       duration_sec,
       duration_min,
       file_bytes,
       unit_price
FROM trk_track_clean;

ALTER TABLE dim_track ADD CONSTRAINT pk_dim_track PRIMARY KEY (track_sk);
CREATE UNIQUE INDEX uq_dim_track_nat ON dim_track (track_id);

-- 2. Customer Dimension
CREATE TABLE dim_customer AS
SELECT ROW_NUMBER() OVER (ORDER BY customer_id) AS customer_sk,
       customer_id,
       first_name,
       last_name,
       full_name,
       company_name,
       email,
       customer_city,
       customer_state,
       customer_country,
       postal_code,
       support_rep_id,
       support_rep_name,
       support_rep_title
FROM trk_customer_clean;

ALTER TABLE dim_customer ADD CONSTRAINT pk_dim_customer PRIMARY KEY (customer_sk);
CREATE UNIQUE INDEX uq_dim_customer_nat ON dim_customer (customer_id);

-- 3. Sales Fact Table (Grain: 1 row per invoice line)
CREATE TABLE fact_sales AS
SELECT d.invoice_line_id,
       d.invoice_id,
       dc.customer_sk,
       dt.track_sk,
       d.invoice_date,
       d.invoice_year_month,
       d.invoice_year,
       d.billing_country,
       d.billing_city,
       d.quantity,
       d.unit_price,
       d.line_amount
FROM trk_invoice_line_denorm d
JOIN dim_customer dc
  ON d.customer_id = dc.customer_id
JOIN dim_track dt
  ON d.track_id = dt.track_id;

ALTER TABLE fact_sales ADD CONSTRAINT pk_fact_sales PRIMARY KEY (invoice_line_id);
ALTER TABLE fact_sales ADD CONSTRAINT fk_fact_sales_customer
  FOREIGN KEY (customer_sk) REFERENCES dim_customer (customer_sk);
ALTER TABLE fact_sales ADD CONSTRAINT fk_fact_sales_track
  FOREIGN KEY (track_sk) REFERENCES dim_track (track_sk);

-- 4. Aggregated Monthly Sales by Genre & Country Mart Table
CREATE TABLE mart_monthly_genre_sales AS
SELECT f.invoice_year,
       f.invoice_year_month,
       f.billing_country,
       dt.genre_name,
       COUNT(DISTINCT f.invoice_id) AS order_count,
       SUM(f.quantity)              AS units_sold,
       SUM(f.line_amount)           AS gross_revenue,
       ROUND(AVG(f.line_amount), 2) AS avg_line_amount
FROM fact_sales f
JOIN dim_track dt
  ON f.track_sk = dt.track_sk
GROUP BY f.invoice_year,
         f.invoice_year_month,
         f.billing_country,
         dt.genre_name;

---- view

-- View over cleaned track catalog with a human-readable duration label
CREATE OR REPLACE VIEW v_trk_track_summary AS
SELECT track_id,
       track_name,
       album_id,
       album_title,
       artist_id,
       artist_name,
       media_type_id,
       media_type_name,
       genre_id,
       genre_name,
       composer_name,
       duration_ms,
       duration_sec,
       duration_min,
       LPAD(TRUNC(duration_sec / 60), 2, '0') || ':' ||
       LPAD(MOD(TRUNC(duration_sec), 60), 2, '0') AS duration_mm_ss,
       file_bytes,
       ROUND(file_bytes / 1048576, 2) AS file_size_mb,
       unit_price,
       loaded_at
FROM trk_track_clean;

-- View over cleaned customer and support rep data
CREATE OR REPLACE VIEW v_trk_customer_directory AS
SELECT customer_id,
       first_name,
       last_name,
       full_name,
       company_name,
       CASE
         WHEN company_name = 'Individual' THEN 'B2C'
         ELSE 'B2B'
       END AS customer_segment,
       email,
       customer_city,
       customer_state,
       customer_country,
       postal_code,
       support_rep_id,
       support_rep_name,
       support_rep_title,
       loaded_at
FROM trk_customer_clean;

-- View over denormalized invoice lines with quarter and rolling context
CREATE OR REPLACE VIEW v_trk_sales_line_enriched AS
SELECT invoice_line_id,
       invoice_id,
       customer_id,
       track_id,
       invoice_date,
       invoice_year_month,
       invoice_year,
       invoice_year || '-Q' || TO_CHAR(invoice_date, 'Q') AS invoice_year_quarter,
       billing_country,
       billing_city,
       quantity,
       unit_price,
       line_amount,
       invoice_total,
       loaded_at
FROM trk_invoice_line_denorm;

--- view2

-- Detailed sales view joining fact_sales with customer and track dimensions
CREATE OR REPLACE VIEW v_mart_sales_detail AS
SELECT f.invoice_line_id,
       f.invoice_id,
       f.invoice_date,
       f.invoice_year,
       f.invoice_year_month,
       f.billing_country,
       f.billing_city,
       dc.customer_sk,
       dc.customer_id,
       dc.full_name        AS customer_name,
       dc.company_name,
       dc.customer_country,
       dc.support_rep_name,
       dt.track_sk,
       dt.track_id,
       dt.track_name,
       dt.album_title,
       dt.artist_name,
       dt.genre_name,
       dt.media_type_name,
       dt.duration_min,
       f.quantity,
       f.unit_price,
       f.line_amount
FROM fact_sales f
JOIN dim_customer dc
  ON f.customer_sk = dc.customer_sk
JOIN dim_track dt
  ON f.track_sk = dt.track_sk;

-- Top artists by gross revenue and track units sold
CREATE OR REPLACE VIEW v_mart_artist_performance AS
SELECT dt.artist_id,
       dt.artist_name,
       COUNT(DISTINCT dt.track_id)  AS distinct_tracks_sold,
       COUNT(DISTINCT f.invoice_id) AS invoice_count,
       SUM(f.quantity)              AS units_sold,
       SUM(f.line_amount)           AS gross_revenue,
       ROUND(AVG(f.line_amount), 2) AS avg_line_amount
FROM fact_sales f
JOIN dim_track dt
  ON f.track_sk = dt.track_sk
GROUP BY dt.artist_id,
         dt.artist_name;

-- Monthly genre revenue with month-over-month share per month
CREATE OR REPLACE VIEW v_mart_monthly_genre_share AS
SELECT invoice_year,
       invoice_year_month,
       billing_country,
       genre_name,
       order_count,
       units_sold,
       gross_revenue,
       ROUND(
         100 * gross_revenue / NULLIF(SUM(gross_revenue) OVER (PARTITION BY invoice_year_month), 0),
         2
       ) AS pct_of_month_revenue,
       avg_line_amount
FROM mart_monthly_genre_sales;

--------- multiple view table
--- Combines the sales detail mart view with the customer_segment (B2B / B2C) classification from the customer directory view

CREATE OR REPLACE VIEW v_mart_customer_ltv AS
SELECT cd.customer_id,
       cd.full_name                                     AS customer_name,
       cd.customer_segment,
       cd.company_name,
       cd.customer_country,
       cd.customer_city,
       cd.support_rep_name,
       COUNT(DISTINCT sd.invoice_id)                    AS total_orders,
       SUM(sd.quantity)                                 AS total_tracks_bought,
       SUM(sd.line_amount)                              AS lifetime_revenue,
       ROUND(AVG(sd.line_amount), 2)                    AS avg_line_spend,
       MIN(sd.invoice_date)                             AS first_purchase_date,
       MAX(sd.invoice_date)                             AS last_purchase_date
FROM v_trk_customer_directory cd
LEFT JOIN v_mart_sales_detail sd
       ON cd.customer_id = sd.customer_id
GROUP BY cd.customer_id,
         cd.full_name,
         cd.customer_segment,
         cd.company_name,
         cd.customer_country,
         cd.customer_city,
         cd.support_rep_name;


---- Joins the artist sales performance view with the full dim_track table to compare total catalog size against tracks actually sold

CREATE OR REPLACE VIEW v_mart_artist_catalog_kpi AS
SELECT dt.artist_id,
       dt.artist_name,
       COUNT(DISTINCT dt.album_id)                      AS total_albums,
       COUNT(DISTINCT dt.track_id)                      AS total_catalog_tracks,
       NVL(ap.distinct_tracks_sold, 0)                  AS tracks_sold_count,
       ROUND(
         100 * NVL(ap.distinct_tracks_sold, 0) / NULLIF(COUNT(DISTINCT dt.track_id), 0),
         2
       )                                                AS catalog_sell_through_pct,
       NVL(ap.invoice_count, 0)                         AS invoice_count,
       NVL(ap.units_sold, 0)                            AS units_sold,
       NVL(ap.gross_revenue, 0)                         AS gross_revenue
FROM dim_track dt
LEFT JOIN v_mart_artist_performance ap
       ON dt.artist_id = ap.artist_id
GROUP BY dt.artist_id,
         dt.artist_name,
         ap.distinct_tracks_sold,
         ap.invoice_count,
         ap.units_sold,
         ap.gross_revenue;

--- Combines transaction-level customer counts from v_mart_sales_detail with monthly aggregated revenue from mart_monthly_genre_sales

CREATE OR REPLACE VIEW v_mart_country_genre_summary AS
SELECT m.invoice_year,
       m.billing_country,
       m.genre_name,
       COUNT(DISTINCT sd.customer_id)                   AS active_customers,
       SUM(m.order_count)                               AS total_orders,
       SUM(m.units_sold)                                AS total_units_sold,
       SUM(m.gross_revenue)                             AS total_revenue,
       ROUND(
         SUM(m.gross_revenue) / NULLIF(COUNT(DISTINCT sd.customer_id), 0),
         2
       )                                                AS revenue_per_customer
FROM mart_monthly_genre_sales m
JOIN v_mart_sales_detail sd
  ON m.invoice_year_month = sd.invoice_year_month
 AND m.billing_country    = sd.billing_country
 AND m.genre_name         = sd.genre_name
GROUP BY m.invoice_year,
         m.billing_country,
         m.genre_name;



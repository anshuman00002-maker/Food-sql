-- =====================================================================
-- Food Delivery Operations & Customer Experience  |  Database: quickbite_da_portfolio
-- Requires MySQL 8.0+ (CTEs and window functions are used in the questions)
-- =====================================================================
-- STEP 1: replace C:/path/to/data/ in every LOAD DATA statement with your CSV folder
--         (use forward slashes, even on Windows, e.g. 'C:/projects/data/')
-- STEP 2: enable local file loading for your Workbench connection
-- If LOAD DATA is blocked on your machine, use Workbench's
--   "Table Data Import Wizard" (right-click the table -> Table Data Import Wizard)
-- If you edited the CSVs in Excel on Windows, change '\n' to '\r\n' in LINES TERMINATED BY.
-- This setup uses its own database and does not drop or overwrite quickbite.
-- No foreign keys are declared on orders so Q18 can show a clear EXPLAIN comparison.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS quickbite_da_portfolio CHARACTER SET utf8mb4;
USE quickbite_da_portfolio;

-- >>> Replace 'C:/path/to/data/' in every LOAD DATA statement below with your own folder path.

CREATE TABLE IF NOT EXISTS restaurants (
  restaurant_id INT PRIMARY KEY,
  city VARCHAR(30),
  area VARCHAR(40),
  cuisine VARCHAR(30),
  restaurant_name VARCHAR(60),
  commission_pct INT
);

CREATE TABLE IF NOT EXISTS delivery_partners (
  partner_id INT PRIMARY KEY,
  city VARCHAR(30),
  vehicle_type VARCHAR(20),
  join_date DATE
);

CREATE TABLE IF NOT EXISTS customers (
  customer_id INT PRIMARY KEY,
  city VARCHAR(30),
  signup_date DATE,
  device_type VARCHAR(20)
);

CREATE TABLE IF NOT EXISTS orders (
  order_id INT PRIMARY KEY,
  customer_id INT,
  restaurant_id INT,
  partner_id INT,
  order_placed_at DATETIME,
  delivered_at DATETIME,
  order_value INT,
  delivery_fee INT,
  discount_amount INT,
  payment_mode VARCHAR(20),
  order_status VARCHAR(20),
  cancellation_reason VARCHAR(30),
  customer_rating INT,
  distance_km DECIMAL(4,1)
);

-- ---------------------------------------------------------------
-- LOAD DATA (parents first, children last). Empty CSV cells become NULL.
-- ---------------------------------------------------------------
LOAD DATA LOCAL INFILE 'C:/path/to/data/restaurants.csv' IGNORE
INTO TABLE restaurants
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(restaurant_id, city, area, cuisine, restaurant_name, commission_pct);

LOAD DATA LOCAL INFILE 'C:/path/to/data/delivery_partners.csv' IGNORE
INTO TABLE delivery_partners
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(partner_id, city, vehicle_type, join_date);

LOAD DATA LOCAL INFILE 'C:/path/to/data/customers.csv' IGNORE
INTO TABLE customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(customer_id, city, signup_date, device_type);

LOAD DATA LOCAL INFILE 'C:/path/to/data/orders.csv' IGNORE
INTO TABLE orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, customer_id, restaurant_id, @partner_id, order_placed_at, @delivered_at, order_value, delivery_fee, discount_amount, payment_mode, order_status, @cancellation_reason, @customer_rating, distance_km)
SET partner_id = NULLIF(@partner_id, ''), delivered_at = NULLIF(@delivered_at, ''), cancellation_reason = NULLIF(@cancellation_reason, ''), customer_rating = NULLIF(@customer_rating, '');

-- ---------------------------------------------------------------
-- Quick check after loading
-- ---------------------------------------------------------------
SELECT 'restaurants' AS table_name, COUNT(*) AS row_count FROM restaurants
UNION ALL
SELECT 'delivery_partners' AS table_name, COUNT(*) AS row_count FROM delivery_partners
UNION ALL
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL
SELECT 'orders' AS table_name, COUNT(*) AS row_count FROM orders;

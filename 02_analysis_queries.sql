-- FOOD DELIVERY OPERATIONS ANALYSIS | MySQL 8.0+
-- Dataset: synthetic QuickBite orders across customers, partners, and restaurants.
USE quickbite_da_portfolio;

-- ----------------------------------------------------------------
-- Q1. Table sizes and date range   [A. Data Understanding & Preparation]
-- ----------------------------------------------------------------
SELECT 'restaurants' AS table_name, COUNT(*) AS row_count FROM restaurants
UNION ALL SELECT 'delivery_partners', COUNT(*) FROM delivery_partners
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'orders', COUNT(*) FROM orders;

SELECT MIN(order_placed_at) AS first_order, MAX(order_placed_at) AS last_order FROM orders;

-- ----------------------------------------------------------------
-- Q2. Data quality checks   [A. Data Understanding & Preparation]
-- ----------------------------------------------------------------
SELECT 'delivered but no delivered_at' AS check_name, COUNT(*) AS violations
FROM orders WHERE order_status = 'Delivered' AND delivered_at IS NULL
UNION ALL
SELECT 'cancelled but has delivered_at', COUNT(*)
FROM orders WHERE order_status = 'Cancelled' AND delivered_at IS NOT NULL
UNION ALL
SELECT 'delivered_at before order_placed_at', COUNT(*)
FROM orders WHERE delivered_at < order_placed_at
UNION ALL
SELECT 'delivered but no partner', COUNT(*)
FROM orders WHERE order_status = 'Delivered' AND partner_id IS NULL
UNION ALL
SELECT 'rating outside 1-5', COUNT(*)
FROM orders WHERE customer_rating IS NOT NULL AND customer_rating NOT BETWEEN 1 AND 5;

SELECT order_status, COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_orders
FROM orders
GROUP BY order_status;

-- ----------------------------------------------------------------
-- Q3. Enriched orders view   [A. Data Understanding & Preparation]
-- ----------------------------------------------------------------
CREATE OR REPLACE VIEW v_orders_enriched AS
SELECT o.order_id, o.customer_id, o.restaurant_id, o.partner_id,
       r.restaurant_name, r.cuisine, r.city, r.area, r.commission_pct,
       o.order_placed_at,
       DATE(o.order_placed_at)                   AS order_date,
       DATE_FORMAT(o.order_placed_at, '%Y-%m')   AS order_month,
       HOUR(o.order_placed_at)                   AS order_hour,
       DAYNAME(o.order_placed_at)                AS day_name,
       WEEKDAY(o.order_placed_at)                AS dow_num,
       CASE WHEN HOUR(o.order_placed_at) BETWEEN 12 AND 14
              OR HOUR(o.order_placed_at) BETWEEN 19 AND 21 THEN 1 ELSE 0 END AS is_peak,
       o.order_value, o.delivery_fee, o.discount_amount,
       ROUND(o.order_value * r.commission_pct / 100, 2) AS commission_amount,
       CASE WHEN o.order_status = 'Delivered'
            THEN ROUND(o.order_value * r.commission_pct / 100, 2) + o.delivery_fee - o.discount_amount
            ELSE 0 END                           AS platform_revenue,
       o.payment_mode, o.order_status, o.cancellation_reason, o.customer_rating, o.distance_km,
       TIMESTAMPDIFF(MINUTE, o.order_placed_at, o.delivered_at) AS delivery_minutes,
       CASE WHEN o.delivered_at IS NULL THEN NULL
            WHEN TIMESTAMPDIFF(MINUTE, o.order_placed_at, o.delivered_at) > 40 THEN 1
            ELSE 0 END                           AS sla_breached
FROM orders o
JOIN restaurants r ON r.restaurant_id = o.restaurant_id;

SELECT COUNT(*) AS rows_in_view FROM v_orders_enriched;

-- ----------------------------------------------------------------
-- Q4. Monthly performance   [B. Business Performance]
-- ----------------------------------------------------------------
SELECT order_month,
       COUNT(*) AS orders_placed,
       SUM(order_status = 'Delivered') AS delivered_orders,
       ROUND(100 * AVG(order_status = 'Cancelled'), 1) AS cancel_rate_pct,
       ROUND(SUM(CASE WHEN order_status = 'Delivered' THEN order_value ELSE 0 END), 0) AS gmv,
       ROUND(SUM(platform_revenue), 0) AS platform_revenue,
       ROUND(AVG(CASE WHEN order_status = 'Delivered' THEN order_value END), 0) AS aov,
       ROUND(AVG(delivery_minutes), 1) AS avg_delivery_min,
       ROUND(100 * AVG(sla_breached), 1) AS sla_breach_pct
FROM v_orders_enriched
GROUP BY order_month
ORDER BY order_month;

-- ----------------------------------------------------------------
-- Q5. City scorecard   [B. Business Performance]
-- ----------------------------------------------------------------
SELECT city,
       COUNT(*) AS orders_placed,
       ROUND(SUM(CASE WHEN order_status = 'Delivered' THEN order_value ELSE 0 END), 0) AS gmv,
       ROUND(SUM(platform_revenue), 0) AS platform_revenue,
       ROUND(100 * AVG(order_status = 'Cancelled'), 1) AS cancel_rate_pct,
       ROUND(AVG(delivery_minutes), 1) AS avg_delivery_min,
       ROUND(100 * AVG(sla_breached), 1) AS sla_breach_pct,
       ROUND(AVG(customer_rating), 2) AS avg_rating
FROM v_orders_enriched
GROUP BY city
ORDER BY platform_revenue DESC;

-- ----------------------------------------------------------------
-- Q6. Cuisine performance   [B. Business Performance]
-- ----------------------------------------------------------------
SELECT cuisine,
       COUNT(*) AS delivered_orders,
       ROUND(SUM(order_value), 0) AS gmv,
       ROUND(SUM(platform_revenue), 0) AS platform_revenue,
       ROUND(AVG(delivery_minutes), 1) AS avg_delivery_min,
       ROUND(AVG(customer_rating), 2) AS avg_rating,
       RANK() OVER (ORDER BY SUM(platform_revenue) DESC) AS revenue_rank
FROM v_orders_enriched
WHERE order_status = 'Delivered'
GROUP BY cuisine
ORDER BY revenue_rank;

-- ----------------------------------------------------------------
-- Q7. Payment modes and failures   [B. Business Performance]
-- ----------------------------------------------------------------
SELECT payment_mode,
       COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS share_pct,
       ROUND(100 * AVG(order_status = 'Cancelled'), 1) AS cancel_pct,
       SUM(cancellation_reason = 'Payment Failure') AS payment_failures
FROM orders
GROUP BY payment_mode
ORDER BY orders DESC;

-- ----------------------------------------------------------------
-- Q8. Hour-of-day pattern   [C. Operations Deep-Dive]
-- ----------------------------------------------------------------
SELECT order_hour,
       COUNT(*) AS orders_placed,
       ROUND(100 * AVG(order_status = 'Cancelled'), 1) AS cancel_pct,
       ROUND(AVG(delivery_minutes), 1) AS avg_delivery_min,
       ROUND(100 * AVG(sla_breached), 1) AS sla_breach_pct
FROM v_orders_enriched
GROUP BY order_hour
ORDER BY order_hour;

-- ----------------------------------------------------------------
-- Q9. Peak vs off-peak and weekday pattern   [C. Operations Deep-Dive]
-- ----------------------------------------------------------------
SELECT CASE WHEN is_peak = 1 THEN 'Peak' ELSE 'Off-peak' END AS period,
       COUNT(*) AS orders_placed,
       ROUND(AVG(delivery_minutes), 1) AS avg_delivery_min,
       ROUND(100 * AVG(sla_breached), 1) AS sla_breach_pct,
       ROUND(100 * AVG(order_status = 'Cancelled'), 1) AS cancel_pct
FROM v_orders_enriched
GROUP BY is_peak;

SELECT day_name, dow_num,
       COUNT(*) AS orders_placed,
       ROUND(100 * AVG(sla_breached), 1) AS sla_breach_pct
FROM v_orders_enriched
GROUP BY day_name, dow_num
ORDER BY dow_num;

-- ----------------------------------------------------------------
-- Q10. Distance and delivery time   [C. Operations Deep-Dive]
-- ----------------------------------------------------------------
SELECT CASE WHEN distance_km IS NULL THEN '5. Unknown'
            WHEN distance_km < 2 THEN '1. <2 km'
            WHEN distance_km < 4 THEN '2. 2-4 km'
            WHEN distance_km < 6 THEN '3. 4-6 km'
            ELSE '4. 6+ km' END AS distance_band,
       COUNT(*) AS delivered_orders,
       ROUND(AVG(delivery_minutes), 1) AS avg_delivery_min,
       ROUND(100 * AVG(sla_breached), 1) AS sla_breach_pct,
       ROUND(AVG(delivery_fee), 1) AS avg_fee,
       ROUND(AVG(customer_rating), 2) AS avg_rating
FROM v_orders_enriched
WHERE order_status = 'Delivered'
GROUP BY distance_band
ORDER BY distance_band;

-- ----------------------------------------------------------------
-- Q11. Cancellation reasons   [C. Operations Deep-Dive]
-- ----------------------------------------------------------------
SELECT cancellation_reason,
       COUNT(*) AS cancelled_orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_cancellations,
       SUM(is_peak) AS cancels_in_peak,
       ROUND(100 * SUM(is_peak) / COUNT(*), 1) AS pct_in_peak
FROM v_orders_enriched
WHERE order_status = 'Cancelled'
GROUP BY cancellation_reason
ORDER BY cancelled_orders DESC;

-- ----------------------------------------------------------------
-- Q12. Ten slowest restaurants   [C. Operations Deep-Dive]
-- ----------------------------------------------------------------
SELECT restaurant_id, restaurant_name, city, cuisine,
       COUNT(*) AS delivered_orders,
       ROUND(AVG(delivery_minutes), 1) AS avg_delivery_min,
       ROUND(100 * AVG(sla_breached), 1) AS sla_breach_pct,
       ROUND(AVG(customer_rating), 2) AS avg_rating
FROM v_orders_enriched
WHERE order_status = 'Delivered'
GROUP BY restaurant_id, restaurant_name, city, cuisine
HAVING COUNT(*) >= 50
ORDER BY avg_delivery_min DESC
LIMIT 10;

-- ----------------------------------------------------------------
-- Q13. Delay vs rating   [D. Customer Experience & Revenue at Risk]
-- ----------------------------------------------------------------
SELECT CASE WHEN delivery_minutes <= 30 THEN '1. <=30 min'
            WHEN delivery_minutes <= 40 THEN '2. 31-40 min'
            WHEN delivery_minutes <= 50 THEN '3. 41-50 min'
            ELSE '4. >50 min' END AS delivery_bucket,
       COUNT(*) AS delivered_orders,
       COUNT(customer_rating) AS rated_orders,
       ROUND(AVG(customer_rating), 2) AS avg_rating,
       ROUND(100 * AVG(CASE WHEN customer_rating IS NOT NULL THEN customer_rating <= 2 END), 1) AS pct_low_ratings
FROM v_orders_enriched
WHERE order_status = 'Delivered' AND delivery_minutes IS NOT NULL
GROUP BY delivery_bucket
ORDER BY delivery_bucket;

-- ----------------------------------------------------------------
-- Q14. Does a bad first experience kill repeat orders?   [D. Customer Experience & Revenue at Risk]
-- ----------------------------------------------------------------
WITH ranked AS (
  SELECT order_id, customer_id, order_placed_at, order_status, sla_breached,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_placed_at, order_id) AS rn
  FROM v_orders_enriched
),
first_o AS (
  SELECT * FROM ranked
  WHERE rn = 1 AND order_status = 'Delivered' AND order_placed_at < '2024-06-01'
),
second_o AS (
  SELECT customer_id, order_placed_at AS second_at FROM ranked WHERE rn = 2
)
SELECT CASE WHEN f.sla_breached = 1 THEN 'First order late (>40 min)'
            ELSE 'First order on time' END AS first_experience,
       COUNT(*) AS customers,
       SUM(s.second_at IS NOT NULL
           AND s.second_at <= DATE_ADD(f.order_placed_at, INTERVAL 30 DAY)) AS reordered_within_30d,
       ROUND(100 * AVG(s.second_at IS NOT NULL
           AND s.second_at <= DATE_ADD(f.order_placed_at, INTERVAL 30 DAY)), 1) AS reorder_rate_30d_pct
FROM first_o f
LEFT JOIN second_o s ON s.customer_id = f.customer_id
GROUP BY first_experience;

-- ----------------------------------------------------------------
-- Q15. Delivery partner performance   [D. Customer Experience & Revenue at Risk]
-- ----------------------------------------------------------------
WITH p AS (
  SELECT partner_id,
         COUNT(*) AS deliveries,
         AVG(delivery_minutes) AS avg_min,
         AVG(customer_rating)  AS avg_rating
  FROM v_orders_enriched
  WHERE order_status = 'Delivered' AND partner_id IS NOT NULL
  GROUP BY partner_id
  HAVING COUNT(*) >= 40
),
q AS (
  SELECT p.*, NTILE(4) OVER (ORDER BY avg_min, partner_id) AS speed_quartile FROM p
)
SELECT speed_quartile,
       COUNT(*) AS partners,
       ROUND(AVG(deliveries), 0) AS avg_deliveries,
       ROUND(AVG(avg_min), 1)    AS avg_delivery_min,
       ROUND(AVG(avg_rating), 2) AS avg_rating
FROM q
GROUP BY speed_quartile
ORDER BY speed_quartile;

SELECT city,
       COUNT(DISTINCT partner_id) AS active_partners,
       COUNT(*) AS delivered_orders,
       ROUND(COUNT(*) / COUNT(DISTINCT partner_id), 1) AS orders_per_partner
FROM v_orders_enriched
WHERE order_status = 'Delivered'
GROUP BY city
ORDER BY orders_per_partner DESC;

-- ----------------------------------------------------------------
-- Q16. Revenue lost to cancellations   [D. Customer Experience & Revenue at Risk]
-- ----------------------------------------------------------------
SELECT cancellation_reason,
       COUNT(*) AS cancelled_orders,
       ROUND(SUM(order_value), 0) AS lost_gmv,
       ROUND(SUM(commission_amount + delivery_fee), 0) AS lost_platform_revenue,
       ROUND(100 * SUM(order_value) / SUM(SUM(order_value)) OVER (), 1) AS share_of_lost_gmv_pct
FROM v_orders_enriched
WHERE order_status = 'Cancelled'
GROUP BY cancellation_reason
ORDER BY lost_gmv DESC;

SELECT CASE WHEN cancellation_reason IN ('Restaurant Delay', 'No Delivery Partner', 'Item Unavailable')
            THEN 'Operationally controllable'
            WHEN cancellation_reason = 'Payment Failure' THEN 'Payments & tech'
            ELSE 'Customer driven' END AS reason_group,
       COUNT(*) AS cancelled_orders,
       ROUND(SUM(order_value), 0) AS lost_gmv
FROM v_orders_enriched
WHERE order_status = 'Cancelled'
GROUP BY reason_group
ORDER BY lost_gmv DESC;

-- ----------------------------------------------------------------
-- Q17. Stored procedure: city scorecard   [E. Database Objects & Performance]
-- ----------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_city_scorecard;
DELIMITER //
CREATE PROCEDURE sp_city_scorecard(IN p_city VARCHAR(30), IN p_month VARCHAR(7))
BEGIN
  SELECT p_city AS city, p_month AS month,
         COUNT(*) AS orders_placed,
         ROUND(SUM(CASE WHEN order_status = 'Delivered' THEN order_value ELSE 0 END), 0) AS gmv,
         ROUND(100 * AVG(order_status = 'Cancelled'), 1) AS cancel_rate_pct,
         ROUND(AVG(delivery_minutes), 1) AS avg_delivery_min,
         ROUND(100 * AVG(sla_breached), 1) AS sla_breach_pct,
         ROUND(AVG(customer_rating), 2) AS avg_rating
  FROM v_orders_enriched
  WHERE city = p_city AND order_month = p_month;
END //
DELIMITER ;

CALL sp_city_scorecard('Bengaluru', '2024-06');

-- ----------------------------------------------------------------
-- Q18. Index and EXPLAIN   [E. Database Objects & Performance]
-- ----------------------------------------------------------------
EXPLAIN SELECT COUNT(*), AVG(customer_rating) FROM orders WHERE restaurant_id = 25 AND order_status = 'Delivered';

SET @portfolio_index_exists = (
  SELECT COUNT(*)
  FROM information_schema.statistics
  WHERE table_schema = DATABASE()
    AND table_name = 'orders'
    AND index_name = 'idx_orders_rest_status'
);
SET @portfolio_index_sql = IF(
  @portfolio_index_exists = 0,
  'CREATE INDEX idx_orders_rest_status ON orders(restaurant_id, order_status)',
  'SELECT ''idx_orders_rest_status already exists'' AS index_status'
);
PREPARE portfolio_index_stmt FROM @portfolio_index_sql;
EXECUTE portfolio_index_stmt;
DEALLOCATE PREPARE portfolio_index_stmt;

EXPLAIN SELECT COUNT(*), AVG(customer_rating) FROM orders WHERE restaurant_id = 25 AND order_status = 'Delivered';


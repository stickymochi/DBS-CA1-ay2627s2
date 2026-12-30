-- ============================================================
-- CA1: Admin dashboard functions (sales order summary)
-- Safe to run again. Run in the ecommerce database.
--
-- Every filter is OPTIONAL: pass NULL (or leave it out) to skip it.
-- Same idea as your notes:  (p_gender IS NULL OR m.gender = p_gender)
-- ============================================================

-- ------------------------------------------------------------
-- get_sale_order_summary
--
-- Filters : start date, end date, gender, category (product_type), status, min age, max age
-- Group by: 'detail' (one row per order item, like the mock-up table)
--           'product', 'member', 'category', 'gender', 'age_group', 'month'
-- Sort by : 'date_desc', 'date_asc', 'amount_desc', 'amount_asc',
--           'orders_desc', 'quantity_desc', 'label_asc'
--
-- Examples:
--   SELECT * FROM get_sale_order_summary();                                  -- everything, latest first
--   SELECT * FROM get_sale_order_summary(p_group_by => 'product', p_sort_by => 'quantity_desc');
--   SELECT * FROM get_sale_order_summary('2025-01-01', '2025-02-28', 'F');   -- filters in order
--
-- NEW: DEFAULT NULL on a parameter = it can be left out when calling.
-- NEW: name => value  (named arguments) = pass only the parameters you want.
-- ------------------------------------------------------------
-- NEW: DROP FUNCTION IF EXISTS = remove the old version first, because PostgreSQL will not
-- replace a function whose returned columns changed. This makes the file safe to re-run.
DROP FUNCTION IF EXISTS get_sale_order_summary(DATE, DATE, VARCHAR, VARCHAR, VARCHAR, INTEGER, INTEGER, VARCHAR, VARCHAR);
CREATE OR REPLACE FUNCTION get_sale_order_summary(
    p_start_date DATE    DEFAULT NULL,
    p_end_date   DATE    DEFAULT NULL,
    p_gender     VARCHAR DEFAULT NULL,
    p_category   VARCHAR DEFAULT NULL,
    p_status     VARCHAR DEFAULT NULL,
    p_min_age    INTEGER DEFAULT NULL,
    p_max_age    INTEGER DEFAULT NULL,
    p_group_by   VARCHAR DEFAULT 'detail',
    p_sort_by    VARCHAR DEFAULT 'date_desc'
) RETURNS TABLE (
    group_label     TEXT,       -- order number (detail) or the group name (product, member, ...)
    order_date      TIMESTAMP,  -- detail: the order date. grouped: the latest order date in the group
    customer_name   TEXT,       -- detail rows only
    gender          CHARACTER,  -- detail rows only
    product_name    TEXT,       -- detail rows only
    category        TEXT,       -- detail rows only
    quantity        NUMERIC,    -- total quantity
    unit_price      NUMERIC,    -- detail rows only
    total_amount    NUMERIC,    -- total spending
    status          TEXT,       -- detail rows only
    order_count     BIGINT,     -- number of different orders
    avg_order_value NUMERIC     -- total_amount / order_count
) AS $$
BEGIN
    -- validation: stop with a clear message if an option is not allowed
    IF p_group_by IS NULL OR p_group_by NOT IN
       ('detail', 'product', 'member', 'category', 'gender', 'age_group', 'month') THEN
        RAISE EXCEPTION 'Invalid group by. Use detail, product, member, category, gender, age_group or month';
    END IF;

    IF p_sort_by IS NULL OR p_sort_by NOT IN
       ('date_desc', 'date_asc', 'amount_desc', 'amount_asc', 'orders_desc', 'quantity_desc', 'label_asc') THEN
        RAISE EXCEPTION 'Invalid sort by. Use date_desc, date_asc, amount_desc, amount_asc, orders_desc, quantity_desc or label_asc';
    END IF;

    IF p_gender IS NOT NULL AND p_gender NOT IN ('M', 'F') THEN
        RAISE EXCEPTION 'Gender must be M or F';
    END IF;

    IF p_status IS NOT NULL AND p_status NOT IN ('COMPLETED', 'CANCELLED', 'PACKING') THEN
        RAISE EXCEPTION 'Status must be COMPLETED, CANCELLED or PACKING';
    END IF;

    IF p_start_date IS NOT NULL AND p_end_date IS NOT NULL AND p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Start date cannot be after end date';
    END IF;

    IF p_min_age IS NOT NULL AND p_max_age IS NOT NULL AND p_min_age > p_max_age THEN
        RAISE EXCEPTION 'Minimum age cannot be more than maximum age';
    END IF;

    -- The inner SELECT (inside FROM) joins the 4 tables, applies the filters and works out
    -- a label for each row. The outer SELECT then groups by that label and adds things up.
    -- NEW: a SELECT inside FROM needs a nickname (x). It is a subquery, like Practical 11.
    RETURN QUERY
    SELECT MAX(x.label),
           MAX(x.order_dt),
           CASE WHEN p_group_by = 'detail' THEN MAX(x.customer) END,
           CASE WHEN p_group_by = 'detail' THEN MAX(x.gender_code) END,
           CASE WHEN p_group_by = 'detail' THEN MAX(x.product) END,
           CASE WHEN p_group_by = 'detail' THEN MAX(x.product_type) END,
           SUM(x.qty),
           CASE WHEN p_group_by = 'detail' THEN MAX(x.price) END,
           SUM(x.line_total),
           CASE WHEN p_group_by = 'detail' THEN MAX(x.order_status) END,
           COUNT(DISTINCT x.order_id),
           SUM(x.line_total) / COUNT(DISTINCT x.order_id)
    FROM (
        SELECT so.id                 AS order_id,
               soi.id                AS line_id,
               so.order_datetime     AS order_dt,
               m.username            AS customer,
               m.gender              AS gender_code,
               p.name                AS product,
               p.product_type        AS product_type,
               soi.quantity          AS qty,
               p.unit_price          AS price,
               soi.quantity * p.unit_price AS line_total,
               so.status             AS order_status,
               -- NEW: CASE = pick one value depending on a test (like IF). Here it picks the label.
               CASE p_group_by
                   WHEN 'detail'   THEN CONCAT('#', so.id)
                   WHEN 'product'  THEN p.name
                   WHEN 'member'   THEN m.username
                   WHEN 'category' THEN p.product_type
                   WHEN 'gender'   THEN m.gender
                   -- NEW: TO_CHAR turns a date into text, e.g. 2025-01
                   WHEN 'month'    THEN TO_CHAR(so.order_datetime, 'YYYY-MM')
                   -- age = this year minus birth year (EXTRACT is in your notes)
                   ELSE CASE
                       WHEN EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM m.dob) < 25 THEN 'Under 25'
                       WHEN EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM m.dob) < 30 THEN '25-29'
                       WHEN EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM m.dob) < 35 THEN '30-34'
                       WHEN EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM m.dob) < 40 THEN '35-39'
                       ELSE '40 and above'
                   END
               END AS label
        FROM sale_order so
        JOIN member m            ON m.id = so.member_id
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        JOIN product p           ON p.id = soi.product_id
        WHERE (p_start_date IS NULL OR so.order_datetime >= p_start_date)
          AND (p_end_date   IS NULL OR so.order_datetime <  p_end_date + 1)   -- +1 day so the end date is included
          AND (p_gender     IS NULL OR m.gender = p_gender)
          AND (p_category   IS NULL OR p.product_type = p_category)
          AND (p_status     IS NULL OR so.status = p_status)
          AND (p_min_age    IS NULL OR EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM m.dob) >= p_min_age)
          AND (p_max_age    IS NULL OR EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM m.dob) <= p_max_age)
    ) x
    -- 'detail' = one group per order item, so every row is shown. Otherwise one group per label.
    GROUP BY CASE WHEN p_group_by = 'detail' THEN CONCAT(x.line_id) ELSE x.label END
    -- sorting: only the CASE that matches p_sort_by has a value, the others are NULL and do nothing
    ORDER BY CASE WHEN p_sort_by = 'date_desc'     THEN MAX(x.order_dt) END DESC,
             CASE WHEN p_sort_by = 'date_asc'      THEN MAX(x.order_dt) END ASC,
             CASE WHEN p_sort_by = 'amount_desc'   THEN SUM(x.line_total) END DESC,
             CASE WHEN p_sort_by = 'amount_asc'    THEN SUM(x.line_total) END ASC,
             CASE WHEN p_sort_by = 'orders_desc'   THEN COUNT(DISTINCT x.order_id) END DESC,
             CASE WHEN p_sort_by = 'quantity_desc' THEN SUM(x.qty) END DESC,
             CASE WHEN p_sort_by = 'label_asc'     THEN MAX(x.label) END ASC,
             MAX(x.label), MAX(x.line_id);
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------
-- get_sale_order_totals: the 4 boxes at the top of the dashboard
-- (total orders, total revenue, customers, average order value) using the SAME filters.
-- ------------------------------------------------------------
DROP FUNCTION IF EXISTS get_sale_order_totals(DATE, DATE, VARCHAR, VARCHAR, VARCHAR, INTEGER, INTEGER);
CREATE OR REPLACE FUNCTION get_sale_order_totals(
    p_start_date DATE    DEFAULT NULL,
    p_end_date   DATE    DEFAULT NULL,
    p_gender     VARCHAR DEFAULT NULL,
    p_category   VARCHAR DEFAULT NULL,
    p_status     VARCHAR DEFAULT NULL,
    p_min_age    INTEGER DEFAULT NULL,
    p_max_age    INTEGER DEFAULT NULL
) RETURNS TABLE (
    total_orders    BIGINT,
    total_revenue   NUMERIC,
    total_customers BIGINT,
    avg_order_value NUMERIC
) AS $$
BEGIN
    IF p_gender IS NOT NULL AND p_gender NOT IN ('M', 'F') THEN
        RAISE EXCEPTION 'Gender must be M or F';
    END IF;

    IF p_status IS NOT NULL AND p_status NOT IN ('COMPLETED', 'CANCELLED', 'PACKING') THEN
        RAISE EXCEPTION 'Status must be COMPLETED, CANCELLED or PACKING';
    END IF;

    IF p_start_date IS NOT NULL AND p_end_date IS NOT NULL AND p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Start date cannot be after end date';
    END IF;

    IF p_min_age IS NOT NULL AND p_max_age IS NOT NULL AND p_min_age > p_max_age THEN
        RAISE EXCEPTION 'Minimum age cannot be more than maximum age';
    END IF;

    RETURN QUERY
    SELECT COUNT(DISTINCT so.id),
           COALESCE(SUM(soi.quantity * p.unit_price), 0),
           COUNT(DISTINCT so.member_id),
           -- CASE avoids dividing by zero when no order matches the filters
           CASE WHEN COUNT(DISTINCT so.id) = 0 THEN 0
                ELSE SUM(soi.quantity * p.unit_price) / COUNT(DISTINCT so.id)
           END
    FROM sale_order so
    JOIN member m            ON m.id = so.member_id
    JOIN sale_order_item soi ON soi.sale_order_id = so.id
    JOIN product p           ON p.id = soi.product_id
    WHERE (p_start_date IS NULL OR so.order_datetime >= p_start_date)
      AND (p_end_date   IS NULL OR so.order_datetime <  p_end_date + 1)
      AND (p_gender     IS NULL OR m.gender = p_gender)
      AND (p_category   IS NULL OR p.product_type = p_category)
      AND (p_status     IS NULL OR so.status = p_status)
      AND (p_min_age    IS NULL OR EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM m.dob) >= p_min_age)
      AND (p_max_age    IS NULL OR EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM m.dob) <= p_max_age);
END;
$$ LANGUAGE plpgsql;
--
-- PostgreSQL database dump
--

\restrict bmRkoyR1MzTnwA5afA1JwDL7hfarq9mUXldmYjzyMwbrXzPVhvd90gUYeUvevAz

-- Dumped from database version 18.3
-- Dumped by pg_dump version 18.3

-- Started on 2027-01-02 18:28:42

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 250 (class 1255 OID 36738)
-- Name: create_comment(integer, integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_comment(p_member_id integer, p_review_id integer, p_parent_comment_id integer, p_comment_text text) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_id INTEGER;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM member WHERE id = p_member_id) THEN
        RAISE EXCEPTION 'Member does not exist';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM review WHERE id = p_review_id) THEN
        RAISE EXCEPTION 'Review does not exist';
    END IF;

    -- NEW: TRIM removes spaces at both ends, so "   " counts as empty
    IF p_comment_text IS NULL OR LENGTH(TRIM(p_comment_text)) = 0 THEN
        RAISE EXCEPTION 'Comment cannot be empty';
    END IF;

    IF p_parent_comment_id IS NULL THEN
        -- top-level comment: the review author may not comment on their own review
        IF EXISTS (SELECT 1 FROM review
                   WHERE id = p_review_id AND member_id = p_member_id) THEN
            RAISE EXCEPTION 'You cannot comment on your own review, but you can reply to other comments';
        END IF;
    ELSE
        -- reply: the parent comment must exist AND be on the same review
        IF NOT EXISTS (SELECT 1 FROM review_comment
                       WHERE id = p_parent_comment_id AND review_id = p_review_id) THEN
            RAISE EXCEPTION 'The comment you are replying to does not exist on this review';
        END IF;
    END IF;

    INSERT INTO review_comment (review_id, member_id, parent_comment_id, comment_text)
    VALUES (p_review_id, p_member_id, p_parent_comment_id, TRIM(p_comment_text))
    RETURNING id INTO v_id;

    RETURN v_id;
END;
$$;


--
-- TOC entry 249 (class 1255 OID 36657)
-- Name: create_review(integer, integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_review(p_member_id integer, p_product_id integer, p_rating integer, p_review_text text) RETURNS integer
    LANGUAGE plpgsql
    AS $$   -- gives back one number: the new review id
-- NEW: DECLARE = temporary variables used inside the function
DECLARE
    v_id INTEGER;
-- NEW: BEGIN ... END = the steps, run top to bottom
BEGIN
    IF NOT EXISTS (SELECT 1 FROM member WHERE id = p_member_id) THEN
        RAISE EXCEPTION 'Member does not exist';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM product WHERE id = p_product_id) THEN
        RAISE EXCEPTION 'Product does not exist';
    END IF;

    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5';
    END IF;

    -- member must have a COMPLETED order containing this product
    IF NOT EXISTS (
        SELECT 1
        FROM sale_order so
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review products from a completed order';
    END IF;

    IF EXISTS (SELECT 1 FROM review
               WHERE member_id = p_member_id AND product_id = p_product_id) THEN
        RAISE EXCEPTION 'You have already reviewed this product';
    END IF;

    -- NEW: RETURNING id INTO v_id = "give me the id just created and store it in v_id"
    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, p_review_text)
    RETURNING id INTO v_id;

    RETURN v_id;
END;
$$;


--
-- TOC entry 233 (class 1255 OID 36740)
-- Name: delete_comment(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.delete_comment(p_member_id integer, p_comment_id integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM review_comment WHERE id = p_comment_id) THEN
        RAISE EXCEPTION 'Comment does not exist';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM review_comment
                   WHERE id = p_comment_id AND member_id = p_member_id) THEN
        RAISE EXCEPTION 'You can only delete your own comments';
    END IF;

    DELETE FROM review_comment WHERE id = p_comment_id;

    RETURN p_comment_id;
END;
$$;


--
-- TOC entry 235 (class 1255 OID 36735)
-- Name: delete_review(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.delete_review(p_member_id integer, p_review_id integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM review WHERE id = p_review_id) THEN
        RAISE EXCEPTION 'Review does not exist';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM review
                   WHERE id = p_review_id AND member_id = p_member_id) THEN
        RAISE EXCEPTION 'You can only delete your own reviews';
    END IF;

    DELETE FROM review WHERE id = p_review_id;

    RETURN p_review_id;
END;
$$;


--
-- TOC entry 251 (class 1255 OID 36739)
-- Name: get_comments(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_comments(p_review_id integer) RETURNS TABLE(comment_id integer, review_id integer, member_id integer, username character varying, parent_comment_id integer, comment_text text, created_at timestamp without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM review WHERE id = p_review_id) THEN
        RAISE EXCEPTION 'Review does not exist';
    END IF;

    RETURN QUERY
    SELECT c.id, c.review_id, c.member_id, m.username,
           c.parent_comment_id, c.comment_text, c.created_at
    FROM review_comment c
    JOIN member m ON m.id = c.member_id
    WHERE c.review_id = p_review_id
    ORDER BY c.id;
END;
$$;


--
-- TOC entry 237 (class 1255 OID 36737)
-- Name: get_product_reviews(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_product_reviews(p_product_id integer) RETURNS TABLE(review_id integer, member_id integer, username character varying, rating integer, review_text text, updated_at timestamp without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM product WHERE id = p_product_id) THEN
        RAISE EXCEPTION 'Product does not exist';
    END IF;

    RETURN QUERY
    SELECT r.id, r.member_id, m.username, r.rating, r.review_text, r.updated_at
    FROM review r
    JOIN member m ON m.id = r.member_id
    WHERE r.product_id = p_product_id
    ORDER BY r.updated_at DESC;
END;
$$;


--
-- TOC entry 236 (class 1255 OID 36736)
-- Name: get_reviews(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_reviews(p_member_id integer) RETURNS TABLE(review_id integer, product_id integer, product_name character varying, rating integer, review_text text, updated_at timestamp without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM member WHERE id = p_member_id) THEN
        RAISE EXCEPTION 'Member does not exist';
    END IF;

    -- a normal SELECT with a JOIN (Practical 10)
    RETURN QUERY
    SELECT r.id, r.product_id, p.name, r.rating, r.review_text, r.updated_at
    FROM review r
    JOIN product p ON p.id = r.product_id
    WHERE r.member_id = p_member_id
    ORDER BY r.id DESC;
END;
$$;


--
-- TOC entry 252 (class 1255 OID 36741)
-- Name: get_sale_order_summary(date, date, character varying, character varying, character varying, integer, integer, character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_summary(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_gender character varying DEFAULT NULL::character varying, p_category character varying DEFAULT NULL::character varying, p_status character varying DEFAULT NULL::character varying, p_min_age integer DEFAULT NULL::integer, p_max_age integer DEFAULT NULL::integer, p_group_by character varying DEFAULT 'detail'::character varying, p_sort_by character varying DEFAULT 'date_desc'::character varying) RETURNS TABLE(group_label text, order_date timestamp without time zone, customer_name text, gender character, product_name text, category text, quantity numeric, unit_price numeric, total_amount numeric, status text, order_count bigint, avg_order_value numeric)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 253 (class 1255 OID 36743)
-- Name: get_sale_order_totals(date, date, character varying, character varying, character varying, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_totals(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_gender character varying DEFAULT NULL::character varying, p_category character varying DEFAULT NULL::character varying, p_status character varying DEFAULT NULL::character varying, p_min_age integer DEFAULT NULL::integer, p_max_age integer DEFAULT NULL::integer) RETURNS TABLE(total_orders bigint, total_revenue numeric, total_customers bigint, avg_order_value numeric)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 234 (class 1255 OID 36734)
-- Name: update_review(integer, integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_review(p_member_id integer, p_review_id integer, p_rating integer, p_review_text text) RETURNS integer
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM review WHERE id = p_review_id) THEN
        RAISE EXCEPTION 'Review does not exist';
    END IF;

    -- access control: the review must belong to this member
    IF NOT EXISTS (SELECT 1 FROM review
                   WHERE id = p_review_id AND member_id = p_member_id) THEN
        RAISE EXCEPTION 'You can only update your own reviews';
    END IF;

    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5';
    END IF;

    -- normal UPDATE; updated_at becomes the time of this edit (shown as "Last Updated")
    UPDATE review
    SET rating = p_rating,
        review_text = COALESCE(p_review_text, review_text),
        updated_at = NOW()
    WHERE id = p_review_id;

    RETURN p_review_id;
END;
$$;


--
-- TOC entry 219 (class 1259 OID 36545)
-- Name: member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    dob date NOT NULL,
    password character varying(255) NOT NULL,
    role integer NOT NULL,
    gender character(1) NOT NULL
);


--
-- TOC entry 220 (class 1259 OID 36555)
-- Name: member_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5092 (class 0 OID 0)
-- Dependencies: 220
-- Name: member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_id_seq OWNED BY public.member.id;


--
-- TOC entry 221 (class 1259 OID 36556)
-- Name: member_role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_role (
    id integer NOT NULL,
    name character varying(25)
);


--
-- TOC entry 222 (class 1259 OID 36560)
-- Name: member_role_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_role_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5093 (class 0 OID 0)
-- Dependencies: 222
-- Name: member_role_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_role_id_seq OWNED BY public.member_role.id;


--
-- TOC entry 223 (class 1259 OID 36561)
-- Name: product; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product (
    id integer NOT NULL,
    name character varying(255),
    description text,
    unit_price numeric NOT NULL,
    stock_quantity numeric DEFAULT 0 NOT NULL,
    country character varying(100),
    product_type character varying(50),
    image_url character varying(255) DEFAULT '/images/product.png'::character varying,
    manufactured_on timestamp without time zone
);


--
-- TOC entry 224 (class 1259 OID 36571)
-- Name: product_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5094 (class 0 OID 0)
-- Dependencies: 224
-- Name: product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_id_seq OWNED BY public.product.id;


--
-- TOC entry 230 (class 1259 OID 36628)
-- Name: review; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review (
    id integer NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    review_text text,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT review_rating_check CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- TOC entry 232 (class 1259 OID 36703)
-- Name: review_comment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review_comment (
    id integer NOT NULL,
    review_id integer NOT NULL,
    member_id integer NOT NULL,
    parent_comment_id integer,
    comment_text text NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL
);


--
-- TOC entry 231 (class 1259 OID 36702)
-- Name: review_comment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.review_comment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5095 (class 0 OID 0)
-- Dependencies: 231
-- Name: review_comment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.review_comment_id_seq OWNED BY public.review_comment.id;


--
-- TOC entry 229 (class 1259 OID 36627)
-- Name: review_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.review_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5096 (class 0 OID 0)
-- Dependencies: 229
-- Name: review_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.review_id_seq OWNED BY public.review.id;


--
-- TOC entry 225 (class 1259 OID 36572)
-- Name: sale_order; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order (
    id integer NOT NULL,
    member_id integer,
    order_datetime timestamp without time zone NOT NULL,
    status character varying(10)
);


--
-- TOC entry 226 (class 1259 OID 36577)
-- Name: sale_order_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5097 (class 0 OID 0)
-- Dependencies: 226
-- Name: sale_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_id_seq OWNED BY public.sale_order.id;


--
-- TOC entry 227 (class 1259 OID 36578)
-- Name: sale_order_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order_item (
    id integer NOT NULL,
    sale_order_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity numeric NOT NULL
);


--
-- TOC entry 228 (class 1259 OID 36587)
-- Name: sale_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5098 (class 0 OID 0)
-- Dependencies: 228
-- Name: sale_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_item_id_seq OWNED BY public.sale_order_item.id;


--
-- TOC entry 4896 (class 2604 OID 36588)
-- Name: member id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member ALTER COLUMN id SET DEFAULT nextval('public.member_id_seq'::regclass);


--
-- TOC entry 4897 (class 2604 OID 36589)
-- Name: member_role id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role ALTER COLUMN id SET DEFAULT nextval('public.member_role_id_seq'::regclass);


--
-- TOC entry 4898 (class 2604 OID 36590)
-- Name: product id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product ALTER COLUMN id SET DEFAULT nextval('public.product_id_seq'::regclass);


--
-- TOC entry 4903 (class 2604 OID 36631)
-- Name: review id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review ALTER COLUMN id SET DEFAULT nextval('public.review_id_seq'::regclass);


--
-- TOC entry 4906 (class 2604 OID 36706)
-- Name: review_comment id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_comment ALTER COLUMN id SET DEFAULT nextval('public.review_comment_id_seq'::regclass);


--
-- TOC entry 4901 (class 2604 OID 36591)
-- Name: sale_order id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order ALTER COLUMN id SET DEFAULT nextval('public.sale_order_id_seq'::regclass);


--
-- TOC entry 4902 (class 2604 OID 36592)
-- Name: sale_order_item id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item ALTER COLUMN id SET DEFAULT nextval('public.sale_order_item_id_seq'::regclass);


--
-- TOC entry 4910 (class 2606 OID 36594)
-- Name: member member_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_email_key UNIQUE (email);


--
-- TOC entry 4912 (class 2606 OID 36596)
-- Name: member member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_pkey PRIMARY KEY (id);


--
-- TOC entry 4916 (class 2606 OID 36598)
-- Name: member_role member_role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_pkey PRIMARY KEY (id);


--
-- TOC entry 4914 (class 2606 OID 36600)
-- Name: member member_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_username_key UNIQUE (username);


--
-- TOC entry 4918 (class 2606 OID 36602)
-- Name: product product_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product
    ADD CONSTRAINT product_pkey PRIMARY KEY (id);


--
-- TOC entry 4928 (class 2606 OID 36716)
-- Name: review_comment review_comment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_comment
    ADD CONSTRAINT review_comment_pkey PRIMARY KEY (id);


--
-- TOC entry 4930 (class 2606 OID 36718)
-- Name: review_comment review_comment_review_id_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_comment
    ADD CONSTRAINT review_comment_review_id_id_key UNIQUE (review_id, id);


--
-- TOC entry 4924 (class 2606 OID 36646)
-- Name: review review_member_id_product_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_member_id_product_id_key UNIQUE (member_id, product_id);


--
-- TOC entry 4926 (class 2606 OID 36644)
-- Name: review review_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_pkey PRIMARY KEY (id);


--
-- TOC entry 4922 (class 2606 OID 36604)
-- Name: sale_order_item sale_order_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_pkey PRIMARY KEY (id);


--
-- TOC entry 4920 (class 2606 OID 36606)
-- Name: sale_order sale_order_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_pkey PRIMARY KEY (id);


--
-- TOC entry 4931 (class 2606 OID 36607)
-- Name: member fk_member_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id);


--
-- TOC entry 4933 (class 2606 OID 36612)
-- Name: sale_order_item fk_sale_order_item_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4934 (class 2606 OID 36617)
-- Name: sale_order_item fk_sale_order_item_sale_order; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id);


--
-- TOC entry 4932 (class 2606 OID 36622)
-- Name: sale_order fk_sale_order_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4937 (class 2606 OID 36724)
-- Name: review_comment review_comment_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_comment
    ADD CONSTRAINT review_comment_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4938 (class 2606 OID 36719)
-- Name: review_comment review_comment_review_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_comment
    ADD CONSTRAINT review_comment_review_id_fkey FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE;


--
-- TOC entry 4939 (class 2606 OID 36729)
-- Name: review_comment review_comment_review_id_parent_comment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review_comment
    ADD CONSTRAINT review_comment_review_id_parent_comment_id_fkey FOREIGN KEY (review_id, parent_comment_id) REFERENCES public.review_comment(review_id, id) ON DELETE CASCADE;


--
-- TOC entry 4935 (class 2606 OID 36647)
-- Name: review review_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4936 (class 2606 OID 36652)
-- Name: review review_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.product(id);


-- Completed on 2027-01-02 18:28:43

--
-- PostgreSQL database dump complete
--

\unrestrict bmRkoyR1MzTnwA5afA1JwDL7hfarq9mUXldmYjzyMwbrXzPVhvd90gUYeUvevAz


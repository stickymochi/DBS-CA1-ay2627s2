-- ============================================================
-- CA1: Review + Comment tables and functions
-- Safe to run again. Run in the ecommerce database.
-- ============================================================

-- ------------------------------------------------------------
-- TABLES
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS review (
    id          SERIAL PRIMARY KEY,
    member_id   INTEGER NOT NULL REFERENCES member(id),
    product_id  INTEGER NOT NULL REFERENCES product(id),
    -- NEW: CHECK = the database rejects any value that breaks the rule
    rating      INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_text TEXT,
    -- NEW: DEFAULT NOW() = fill in the current date and time automatically
    created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMP NOT NULL DEFAULT NOW(),
    -- NEW: UNIQUE on two columns = the same member cannot review the same product twice
    UNIQUE (member_id, product_id)   -- assumption: one review per member per product
);

-- One row per comment. A reply is a comment whose parent_comment_id points at another comment.
-- parent_comment_id NULL = top-level comment on the review.
CREATE TABLE IF NOT EXISTS review_comment (
    id                SERIAL PRIMARY KEY,
    -- ON DELETE CASCADE (Practical 9): deleting a review deletes its comments
    review_id         INTEGER NOT NULL REFERENCES review(id) ON DELETE CASCADE,
    member_id         INTEGER NOT NULL REFERENCES member(id),
    parent_comment_id INTEGER,
    comment_text      TEXT NOT NULL,
    created_at        TIMESTAMP NOT NULL DEFAULT NOW(),
    -- needed so the foreign key below can point at the pair (review_id, id)
    UNIQUE (review_id, id),
    -- A reply must be on the SAME review as its parent. Deleting a comment deletes its replies.
    -- (When parent_comment_id is NULL this key is not checked.)
    FOREIGN KEY (review_id, parent_comment_id)
        REFERENCES review_comment (review_id, id) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- NEW: a stored function = saved code in the database. Run it with e.g.
--   SELECT create_review(2, 5, 4, 'Nice');
-- Inside a function:
--   IF ... THEN ... END IF  = only run the next lines when the test is true
--   RAISE EXCEPTION 'msg'   = stop and show this error message (the "validation")
--   EXISTS (subquery)       = true if the subquery returns at least one row
-- ------------------------------------------------------------

-- ------------------------------------------------------------
-- 1. create_review: validates, then inserts and returns the new review id
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION create_review(
    p_member_id  INTEGER,
    p_product_id INTEGER,
    p_rating     INTEGER,
    p_review_text TEXT
) RETURNS INTEGER AS $$   -- gives back one number: the new review id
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
$$ LANGUAGE plpgsql;   -- NEW: plpgsql = the language for functions with IF / variables / RAISE

-- ------------------------------------------------------------
-- 2. update_review: only the owner can change rating / text
--    If p_review_text is NULL the old text is kept (COALESCE, in your notes).
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION update_review(
    p_member_id   INTEGER,
    p_review_id   INTEGER,
    p_rating      INTEGER,
    p_review_text TEXT
) RETURNS INTEGER AS $$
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
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------
-- 3. delete_review: only the owner can delete.
--    Its comments are removed by ON DELETE CASCADE on review_comment.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION delete_review(
    p_member_id INTEGER,
    p_review_id INTEGER
) RETURNS INTEGER AS $$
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
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------
-- 4. get_reviews: all reviews of one member (newest id first), with product name
--    NEW: RETURNS TABLE(...) = the function gives back rows, like a SELECT.
--    NEW: RETURN QUERY = "return the rows of this SELECT".
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_reviews(
    p_member_id INTEGER
) RETURNS TABLE (
    review_id    INTEGER,
    product_id   INTEGER,
    product_name VARCHAR,
    rating       INTEGER,
    review_text  TEXT,
    updated_at   TIMESTAMP
) AS $$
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
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------
-- EXTRA (for the /product/retrieve page): all reviews of one product with the username
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_product_reviews(
    p_product_id INTEGER
) RETURNS TABLE (
    review_id   INTEGER,
    member_id   INTEGER,
    username    VARCHAR,
    rating      INTEGER,
    review_text TEXT,
    updated_at  TIMESTAMP
) AS $$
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
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------
-- 5. create_comment
--    p_parent_comment_id NULL  = top-level comment  -> the review author is NOT allowed
--    p_parent_comment_id given = reply to a comment -> anyone may reply (incl. the review author)
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION create_comment(
    p_member_id         INTEGER,
    p_review_id         INTEGER,
    p_parent_comment_id INTEGER,
    p_comment_text      TEXT
) RETURNS INTEGER AS $$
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
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------
-- 6. get_comments: every comment (and reply) on one review, as a flat list.
--    A parent always has a smaller id than its replies, so the page can build the
--    nested display in one pass using parent_comment_id.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_comments(
    p_review_id INTEGER
) RETURNS TABLE (
    comment_id        INTEGER,
    review_id         INTEGER,
    member_id         INTEGER,
    username          VARCHAR,
    parent_comment_id INTEGER,
    comment_text      TEXT,
    created_at        TIMESTAMP
) AS $$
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
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------
-- 7. delete_comment: only the comment's own author. Its replies are removed by the cascade.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION delete_comment(
    p_member_id  INTEGER,
    p_comment_id INTEGER
) RETURNS INTEGER AS $$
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
$$ LANGUAGE plpgsql;
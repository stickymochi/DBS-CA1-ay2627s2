const { query } = require("../config/database");

// Each function here only calls one database function.
// All the rules (completed order, one review per product, own review only) are inside the database.

const createReview = async (memberId, productId, rating, reviewText) => {
  // "AS review_id" names the returned column, so we can read it as rows[0].reviewId
  const result = await query(
    "SELECT * FROM create_review($1, $2, $3, $4) AS review_id",
    [memberId, productId, rating, reviewText]
  );
  return result.rows[0].reviewId;
};

const getReviewsByMember = async (memberId) => {
  const result = await query("SELECT * FROM get_reviews($1)", [memberId]);
  return result.rows;
};

const getReviewsByProduct = async (productId) => {
  const result = await query("SELECT * FROM get_product_reviews($1)", [productId]);
  return result.rows;
};

const updateReview = async (memberId, reviewId, rating, reviewText) => {
  const result = await query(
    "SELECT * FROM update_review($1, $2, $3, $4) AS review_id",
    [memberId, reviewId, rating, reviewText]
  );
  return result.rows[0].reviewId;
};

const deleteReview = async (memberId, reviewId) => {
  const result = await query(
    "SELECT * FROM delete_review($1, $2) AS review_id",
    [memberId, reviewId]
  );
  return result.rows[0].reviewId;
};

module.exports = { createReview, getReviewsByMember, getReviewsByProduct, updateReview, deleteReview };

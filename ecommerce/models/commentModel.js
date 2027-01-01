const { query } = require("../config/database");

// Like reviewModel: each function only calls one database function, which holds all the rules.

// parentCommentId is null for a top-level comment, or the id of the comment being replied to
const createComment = async (memberId, reviewId, parentCommentId, commentText) => {
  const result = await query(
    "SELECT * FROM create_comment($1, $2, $3, $4) AS comment_id",
    [memberId, reviewId, parentCommentId, commentText]
  );
  return result.rows[0].commentId;
};

const getCommentsByReview = async (reviewId) => {
  const result = await query("SELECT * FROM get_comments($1)", [reviewId]);
  return result.rows;
};

const deleteComment = async (memberId, commentId) => {
  const result = await query(
    "SELECT * FROM delete_comment($1, $2) AS comment_id",
    [memberId, commentId]
  );
  return result.rows[0].commentId;
};

module.exports = { createComment, getCommentsByReview, deleteComment };

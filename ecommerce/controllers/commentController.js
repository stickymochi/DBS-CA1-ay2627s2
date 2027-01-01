const commentModel = require("../models/commentModel");
const { sendError } = require("./errorHelper");

// As in reviewController, the member id comes from the token (req.user), never from req.body

const createComment = async (req, res) => {
  const { reviewId, parentCommentId, commentText } = req.body;
  try {
    const commentId = await commentModel.createComment(req.user.id, reviewId, parentCommentId, commentText);
    res.status(201).json({ success: true, message: "Comment added successfully.", commentId });
  } catch (err) {
    sendError(res, err);
  }
};

const getReviewComments = async (req, res) => {
  try {
    const comments = await commentModel.getCommentsByReview(req.params.reviewId);
    res.json({ success: true, comments });
  } catch (err) {
    sendError(res, err);
  }
};

const deleteComment = async (req, res) => {
  const { commentId } = req.body;
  try {
    const deletedId = await commentModel.deleteComment(req.user.id, commentId);
    res.json({ success: true, message: "Comment deleted successfully.", commentId: deletedId });
  } catch (err) {
    sendError(res, err);
  }
};

module.exports = { createComment, getReviewComments, deleteComment };

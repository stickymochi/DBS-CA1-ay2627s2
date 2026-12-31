const reviewModel = require("../models/reviewModel");
const { sendError } = require("./errorHelper");

// req.user is set by verifyToken from the JWT. The member id always comes from there,
// never from req.body, so a user cannot pretend to be another member.

const createReview = async (req, res) => {
  const { productId, rating, reviewText } = req.body;
  try {
    const reviewId = await reviewModel.createReview(req.user.id, productId, rating, reviewText);
    res.status(201).json({ success: true, message: "Review created successfully.", reviewId });
  } catch (err) {
    sendError(res, err);
  }
};

const getMyReviews = async (req, res) => {
  try {
    const reviews = await reviewModel.getReviewsByMember(req.user.id);
    res.json({ success: true, reviews });
  } catch (err) {
    sendError(res, err);
  }
};

const getProductReviews = async (req, res) => {
  try {
    const reviews = await reviewModel.getReviewsByProduct(req.params.productId);
    res.json({ success: true, reviews });
  } catch (err) {
    sendError(res, err);
  }
};

const updateReview = async (req, res) => {
  const { reviewId, rating, reviewText } = req.body;
  try {
    const updatedId = await reviewModel.updateReview(req.user.id, reviewId, rating, reviewText);
    res.json({ success: true, message: "Review updated successfully.", reviewId: updatedId });
  } catch (err) {
    sendError(res, err);
  }
};

const deleteReview = async (req, res) => {
  const { reviewId } = req.body;
  try {
    const deletedId = await reviewModel.deleteReview(req.user.id, reviewId);
    res.json({ success: true, message: "Review deleted successfully.", reviewId: deletedId });
  } catch (err) {
    sendError(res, err);
  }
};

module.exports = { createReview, getMyReviews, getProductReviews, updateReview, deleteReview };

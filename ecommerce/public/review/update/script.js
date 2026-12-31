document.addEventListener("DOMContentLoaded", () => {
  if (!checkLogin()) return;

  // NEW: URLSearchParams reads values from the URL, e.g. ?reviewId=3
  const reviewIdInput = document.getElementById("reviewId");
  reviewIdInput.value = new URLSearchParams(window.location.search).get("reviewId") || "";

  loadCurrentReview();
  reviewIdInput.addEventListener("change", loadCurrentReview);

  document.getElementById("reviewForm").addEventListener("submit", (e) => {
    e.preventDefault(); // stop the browser from reloading the page
    // Empty review text is sent as NULL, which makes update_review keep the old text
    submitReview("PUT", "/api/review/update", {
      reviewId: reviewIdInput.value || null,
      rating: document.getElementById("rating").value || null,
      reviewText: document.getElementById("reviewText").value.trim() || null,
    });
  });
});

// Fill in the current rating and text so the member can edit them.
// If the id is not one of the member's own reviews, the boxes are left empty.
async function loadCurrentReview() {
  const reviewId = Number(document.getElementById("reviewId").value);
  const data = await callApi("GET", "/api/review/mine");
  if (!data.success) {
    showMessage(data.message, "error");
    return;
  }
  const review = data.reviews.find((r) => r.reviewId === reviewId);
  document.getElementById("rating").value = review ? review.rating : "";
  document.getElementById("reviewText").value = (review && review.reviewText) || "";
}

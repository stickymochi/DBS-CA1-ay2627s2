document.addEventListener("DOMContentLoaded", () => {
  if (!checkLogin()) return;

  // The My Reviews page puts the id in the URL, e.g. ?reviewId=3
  const reviewIdInput = document.getElementById("reviewId");
  reviewIdInput.value = new URLSearchParams(window.location.search).get("reviewId") || "";

  document.getElementById("reviewForm").addEventListener("submit", (e) => {
    e.preventDefault(); // stop the browser from reloading the page
    submitReview("DELETE", "/api/review/delete", { reviewId: reviewIdInput.value || null });
  });
});

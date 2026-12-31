document.addEventListener("DOMContentLoaded", () => {
  if (!checkLogin()) return;

  // The product list page saves these two when "Write a Review" is clicked
  const selectedId = localStorage.getItem("selectedProductId") || "";
  const selectedName = localStorage.getItem("selectedProductName");

  const productIdInput = document.getElementById("productId");
  productIdInput.value = selectedId;

  // If the user types a different id, the saved name no longer matches, so show the id instead
  function updateTitle() {
    const id = productIdInput.value;
    let title = "Create Review";
    if (id && id === selectedId) title = `Create Review for ${selectedName}`;
    else if (id) title = `Create Review for Product ${id}`;
    document.getElementById("pageTitle").textContent = title;
  }
  updateTitle();
  productIdInput.addEventListener("input", updateTitle);

  document.getElementById("reviewForm").addEventListener("submit", (e) => {
    e.preventDefault(); // stop the browser from reloading the page
    // "|| null" sends an empty box as NULL, and the database function gives the error message
    submitReview("POST", "/api/review/create", {
      productId: productIdInput.value || null,
      rating: document.getElementById("rating").value || null,
      reviewText: document.getElementById("reviewText").value.trim() || null,
    });
  });
});

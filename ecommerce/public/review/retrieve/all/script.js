document.addEventListener("DOMContentLoaded", () => {
  if (!checkLogin()) return;
  loadReviews();
});

async function loadReviews() {
  const tbody = document.getElementById("reviewTableBody");
  const data = await callApi("GET", "/api/review/mine");

  tbody.innerHTML = "";
  if (!data.success) {
    showMessage(data.message, "error");
    return;
  }
  if (data.reviews.length === 0) {
    tbody.innerHTML = '<tr><td colspan="6">You have not written any reviews yet.</td></tr>';
    return;
  }

  data.reviews.forEach((r) => {
    const row = tbody.insertRow();
    addCell(row, r.reviewId);
    addCell(row, r.productName);
    addCell(row, "★".repeat(r.rating) + "☆".repeat(5 - r.rating), "stars");
    addCell(row, r.reviewText || "-", "review-text");
    addCell(row, new Date(r.updatedAt).toLocaleString("en-US")); // e.g. 4/3/2026, 4:30:16 PM

    // reviewId is a number from the database, so it is safe to put inside HTML
    const actions = addCell(row, "", "actions");
    actions.innerHTML = `
      <button class="btn-review" onclick="goToPage('update', ${r.reviewId})">Update</button>
      <button class="btn-review btn-delete" onclick="goToPage('delete', ${r.reviewId})">Delete</button>`;
  });
}

// NEW: textContent shows the value as plain text. If a member types HTML or a <script> in a
// review, it is displayed as text and never runs (this prevents XSS, cross-site scripting).
function addCell(row, text, className) {
  const cell = row.insertCell();
  cell.textContent = text;
  if (className) cell.className = className;
  return cell;
}

// The review id goes in the URL, e.g. /review/update?reviewId=3
function goToPage(page, reviewId) {
  window.location.href = `/review/${page}?reviewId=${reviewId}`;
}

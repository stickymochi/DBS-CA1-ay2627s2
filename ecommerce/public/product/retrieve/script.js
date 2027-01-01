let allProducts = [];

document.addEventListener("DOMContentLoaded", () => {
  // checkLogin, logout and callApi are in /review/common.js
  if (!checkLogin()) return;

  // ?productId=X in the URL means show one product, otherwise show the list
  const productId = new URLSearchParams(window.location.search).get("productId");
  if (productId) {
    loadSingleProduct(productId);
  } else {
    loadProducts();
  }
});

// =============================================================
// SINGLE-PRODUCT VIEW (?productId=X)
// =============================================================

// Make an HTML element with plain text inside. textContent is used (not innerHTML)
// so that HTML typed by a member is shown as text and never runs.
function makeElement(tag, className, text) {
  const el = document.createElement(tag);
  el.className = className;
  el.textContent = text;
  return el;
}

function makeButton(className, text, onClick) {
  const button = makeElement("button", className, text);
  button.onclick = onClick;
  return button;
}

async function loadSingleProduct(productId) {
  document.getElementById("listView").classList.add("hidden");
  document.getElementById("productView").classList.remove("hidden");

  const id = encodeURIComponent(productId); // makes the value safe to put in a URL
  const data = await callApi("GET", `/api/product/retrieve/${id}`);
  if (!data.success) {
    document.getElementById("productView").classList.add("hidden");
    showError(data.message);
    return;
  }
  showProductDetails(data.product);
  loadProductReviews(id);
}

function showProductDetails(p) {
  document.getElementById("pageTitle").textContent = p.name;
  document.getElementById("pageSubtitle").textContent = "Product details and reviews";

  const details = {
    "Product Id": p.id,
    "Name": p.name,
    "Description": p.description || "-",
    "Category": p.productType || "-",
    "Unit Price": `S$${parseFloat(p.unitPrice).toFixed(2)}`,
    "Stock Quantity": p.stockQuantity,
    "Country": p.country || "-",
  };
  const tbody = document.getElementById("productDetails");
  Object.entries(details).forEach(([label, value]) => {
    const row = tbody.insertRow();
    row.appendChild(makeElement("th", "", label));
    row.appendChild(makeElement("td", "", value));
  });
}

async function loadProductReviews(productId) {
  const list = document.getElementById("reviewList");
  const data = await callApi("GET", `/api/review/product/${productId}`);
  list.textContent = "";
  if (!data.success) {
    showError(data.message);
    return;
  }
  if (data.reviews.length === 0) {
    list.textContent = "No reviews for this product yet.";
    return;
  }
  data.reviews.forEach((r) => {
    list.appendChild(makeReviewCard(r));
    loadComments(r.reviewId);
  });
}

function makeReviewCard(r) {
  const card = makeElement("div", "review-card", "");
  card.appendChild(makeElement("strong", "", r.username));
  card.appendChild(makeElement("span", "stars", "★".repeat(r.rating) + "☆".repeat(5 - r.rating)));
  card.appendChild(makeElement("p", "review-text", r.reviewText || "-"));
  card.appendChild(makeElement("div", "small-note",
    `Review #${r.reviewId} · Last updated ${new Date(r.updatedAt).toLocaleString("en-US")}`));

  // Each review has its own message box and comment area, found again later by these ids
  card.appendChild(makeElement("h3", "comments-title", "Comments"));
  const message = makeElement("div", "message hidden", "");
  message.id = `message-${r.reviewId}`;
  card.appendChild(message);
  const comments = makeElement("div", "", "");
  comments.id = `comments-${r.reviewId}`;
  card.appendChild(comments);

  // null = no parent comment, so this box adds a top-level comment
  card.appendChild(makeCommentForm(r.reviewId, null, "Add comment"));
  return card;
}

// Show a success or error message inside one review's card
function showReviewMessage(reviewId, msg, type) {
  const el = document.getElementById(`message-${reviewId}`);
  el.textContent = msg;
  el.className = `message ${type}`;
}

// =============================================================
// COMMENTS
// =============================================================

// The server returns a flat list. This turns it into a tree, where replies sit inside their parent.
async function loadComments(reviewId) {
  const container = document.getElementById(`comments-${reviewId}`);
  const data = await callApi("GET", `/api/comment/review/${reviewId}`);
  container.textContent = "";
  if (!data.success) {
    showReviewMessage(reviewId, data.message, "error");
    return;
  }
  if (data.comments.length === 0) {
    container.appendChild(makeElement("p", "small-note", "No comments yet."));
    return;
  }

  // NEW: building a tree in one loop. repliesBoxes remembers the replies <div> of every comment
  // made so far. The list is ordered by id, so a parent is always made before its replies.
  const repliesBoxes = {};
  data.comments.forEach((c) => {
    const commentEl = makeComment(c);
    const repliesBox = makeElement("div", "replies", ""); // the CSS indents this box
    commentEl.appendChild(repliesBox);
    repliesBoxes[c.commentId] = repliesBox;

    const parentBox = c.parentCommentId ? repliesBoxes[c.parentCommentId] : container;
    parentBox.appendChild(commentEl);
  });
}

function makeComment(c) {
  const el = makeElement("div", "comment", "");
  el.appendChild(makeElement("strong", "", c.username));
  el.appendChild(makeElement("span", "small-note",
    ` · Comment #${c.commentId} · ${new Date(c.createdAt).toLocaleString("en-US")}`));
  el.appendChild(makeElement("p", "review-text", c.commentText));

  // Clicking Reply opens a reply box under this comment, clicking it again closes it
  const replyForm = makeCommentForm(c.reviewId, c.commentId, "Post reply");
  replyForm.classList.add("hidden");
  el.appendChild(makeButton("btn-small", "Reply", () => replyForm.classList.toggle("hidden")));

  // Hiding the button is only for display. The real check is in the delete_comment database function.
  if (c.memberId === Number(localStorage.getItem("memberId"))) {
    el.appendChild(makeButton("btn-small btn-small-delete", "Delete", () => deleteComment(c.reviewId, c.commentId)));
  }
  el.appendChild(replyForm);
  return el;
}

// A text box and a button, used for both top-level comments and replies
function makeCommentForm(reviewId, parentCommentId, buttonText) {
  const form = makeElement("form", "comment-form", "");
  const textarea = makeElement("textarea", "", "");
  textarea.rows = 2;
  textarea.placeholder = parentCommentId ? "Write a reply..." : "Write a comment...";
  form.appendChild(textarea);
  form.appendChild(makeElement("button", "btn-small", buttonText));

  form.addEventListener("submit", async (e) => {
    e.preventDefault(); // stop the browser from reloading the page
    const button = form.querySelector("button");
    button.disabled = true; // stops a double click from posting twice
    const success = await createComment(reviewId, parentCommentId, textarea.value);
    if (success) textarea.value = ""; // after an error, keep what the member typed
    button.disabled = false;
  });
  return form;
}

async function createComment(reviewId, parentCommentId, commentText) {
  const data = await callApi("POST", "/api/comment/create", { reviewId, parentCommentId, commentText });
  showReviewMessage(reviewId, data.message, data.success ? "success" : "error");
  if (data.success) await loadComments(reviewId);
  return data.success;
}

async function deleteComment(reviewId, commentId) {
  if (!confirm("Delete this comment and all its replies?")) return;
  const data = await callApi("DELETE", "/api/comment/delete", { commentId });
  showReviewMessage(reviewId, data.message, data.success ? "success" : "error");
  if (data.success) await loadComments(reviewId);
}

// =============================================================
// LIST VIEW (all products)
// =============================================================

async function loadProducts() {
  const token = localStorage.getItem("token");
  try {
    const res = await fetch("/api/product/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      allProducts = data.products;
      renderProducts(allProducts);
    } else {
      showError(data.message);
    }
  } catch (err) {
    showError("Failed to load products. Please try again.");
  }
}

function renderProducts(products) {
  const grid = document.getElementById("productGrid");
  const countEl = document.getElementById("productCount");

  countEl.textContent = `Showing ${products.length} product${products.length !== 1 ? "s" : ""}`;

  if (products.length === 0) {
    grid.innerHTML = `
      <div class="no-results">
        <div class="no-results-icon">🔍</div>
        <h3>No products found</h3>
        <p>Try adjusting your search or filter.</p>
      </div>`;
    return;
  }

  grid.innerHTML = products.map((p) => {
    const stockClass = p.stockQuantity === 0 ? "out" : p.stockQuantity < 20 ? "low" : "";
    const stockLabel = p.stockQuantity === 0 ? "Out of Stock" : `${p.stockQuantity} in stock`;
    return `
      <div class="product-card">
        <div class="product-image-wrapper">
          <div class="product-image-placeholder">🍶</div>
          <span class="product-type-badge">${p.productType || "Bottle"}</span>
        </div>
        <div class="product-body">
          <div class="product-name">${p.name}</div>
          <div class="product-description">${p.description || "No description available."}</div>
          <div class="product-country">🌏 Made in ${p.country || "N/A"}</div>
          <div class="product-meta">
            <span class="product-price">S$${parseFloat(p.unitPrice).toFixed(2)}</span>
            <span class="product-stock ${stockClass}">${stockLabel}</span>
          </div>
          <button class="btn-review" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}')">
            ✍️ Write a Review
          </button>
          <a class="btn-review btn-view-reviews" href="/product/retrieve?productId=${p.id}">💬 View Reviews</a>
        </div>
      </div>`;
  }).join("");
}

function filterProducts() {
  const search = document.getElementById("searchInput").value.toLowerCase();
  const category = document.getElementById("categoryFilter").value;
  const sort = document.getElementById("sortFilter").value;

  let filtered = allProducts.filter((p) => {
    const matchSearch =
      p.name.toLowerCase().includes(search) ||
      (p.description && p.description.toLowerCase().includes(search));
    const matchCategory = !category || p.productType === category;
    return matchSearch && matchCategory;
  });

  if (sort === "price-asc") filtered.sort((a, b) => a.unitPrice - b.unitPrice);
  else if (sort === "price-desc") filtered.sort((a, b) => b.unitPrice - a.unitPrice);
  else if (sort === "name-asc") filtered.sort((a, b) => a.name.localeCompare(b.name));

  renderProducts(filtered);
}

function goToReview(productId, productName) {
  localStorage.setItem("selectedProductId", productId);
  localStorage.setItem("selectedProductName", decodeURIComponent(productName));
  window.location.href = "/review/create";
}

function showError(msg) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = "message error";
}
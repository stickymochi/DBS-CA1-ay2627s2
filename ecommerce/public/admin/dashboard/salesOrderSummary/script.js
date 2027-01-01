document.addEventListener("DOMContentLoaded", () => {
  const token = localStorage.getItem("token");
  const role = localStorage.getItem("role");

  // Redirect non-admins away. This is only for convenience: the server checks the role
  // in the token again (verifyAdmin) before it sends any data.
  if (!token || parseInt(role) !== 1) {
    window.location.href = "/auth/login";
    return;
  }

  const username = localStorage.getItem("username") || "Admin";
  document.getElementById("navUsername").textContent = username;
});

// =============================================================
// TABLE COLUMNS
// Each column has a title and a function that gets its text from one row.
// PostgreSQL sends NUMERIC and COUNT values as text, so Number() converts them.
// =============================================================
const money = (value) => `S$${Number(value).toFixed(2)}`;

const DETAIL_COLUMNS = [
  { title: "Order ID", value: (r) => r.groupLabel },
  { title: "Order Date", value: (r) => new Date(r.orderDate).toLocaleString("en-US") },
  { title: "Customer Name", value: (r) => r.customerName },
  { title: "Gender", value: (r) => r.gender },
  { title: "Product Name", value: (r) => r.productName },
  { title: "Category", value: (r) => r.category },
  { title: "Qty", value: (r) => Number(r.quantity) },
  { title: "Unit Price", value: (r) => money(r.unitPrice) },
  { title: "Total Amount", value: (r) => money(r.totalAmount) },
  { title: "Status", value: (r) => r.status },
];

// Title of the first column in the grouped modes
const GROUP_TITLES = {
  product: "Product",
  member: "Member",
  category: "Category",
  gender: "Gender",
  age_group: "Age Group",
  month: "Month",
};

function getColumns(groupBy) {
  if (groupBy === "detail") return DETAIL_COLUMNS;
  return [
    { title: GROUP_TITLES[groupBy], value: (r) => r.groupLabel },
    { title: "Order Count", value: (r) => r.orderCount },
    { title: "Total Quantity", value: (r) => Number(r.quantity) },
    { title: "Total Amount", value: (r) => money(r.totalAmount) },
    { title: "Avg Order Value", value: (r) => money(r.avgOrderValue) },
  ];
}

// =============================================================
// LOAD AND DISPLAY
// =============================================================
async function loadSummary() {
  const messageEl = document.getElementById("message");
  const groupBy = document.getElementById("groupBy").value;

  // NEW: URLSearchParams builds the "?startDate=...&gender=..." part of the URL safely
  const params = new URLSearchParams({
    startDate: document.getElementById("startDate").value,
    endDate: document.getElementById("endDate").value,
    gender: document.getElementById("genderFilter").value,
    category: document.getElementById("productCategory").value,
    status: document.getElementById("statusFilter").value,
    minAge: document.getElementById("minAge").value,
    maxAge: document.getElementById("maxAge").value,
    groupBy,
    sortBy: document.getElementById("sortBy").value,
  });

  try {
    const res = await fetch(`/api/admin/dashboard/salesOrderSummary?${params}`, {
      headers: { Authorization: `Bearer ${localStorage.getItem("token")}` },
    });
    // 401 or 403 = the server says this is not a logged-in admin, so go back to login
    if (res.status === 401 || res.status === 403) {
      logout();
      return;
    }

    const data = await res.json();
    if (!data.success) {
      clearTable(); // do not leave old results under the new filters
      showMessage(messageEl, data.message, "error");
      return;
    }
    messageEl.className = "message hidden";
    renderTable(data.data.rows, groupBy);
    updateStatCards(data.data.totals);
  } catch (err) {
    console.error(err);
    clearTable();
    showMessage(messageEl, "Failed to load the summary. Is the app running?", "error");
  }
}

function renderHeader(columns) {
  const headerRow = document.querySelector("#summaryTable thead tr");
  headerRow.innerHTML = columns.map((col) => `<th>${col.title}</th>`).join("");
}

function renderTable(rows, groupBy) {
  const columns = getColumns(groupBy);
  const tbody = document.getElementById("summaryTableBody");

  renderHeader(columns);
  document.getElementById("resultCount").textContent = `${rows.length} row${rows.length !== 1 ? "s" : ""}`;
  if (rows.length === 0) {
    showPlaceholder("No orders match these filters.", columns.length);
    return;
  }

  tbody.innerHTML = "";
  rows.forEach((r) => {
    const tableRow = tbody.insertRow();
    columns.forEach((col) => {
      const cell = tableRow.insertCell();
      // textContent shows names as plain text, so HTML inside a username never runs
      cell.textContent = col.value(r);
      if (col.title === "Status") {
        cell.innerHTML = `<span class="status-badge status-${r.status.toLowerCase()}">${r.status}</span>`;
      }
    });
  });
}

// The totals are worked out by get_sale_order_totals, not here. Adding up the rows would be wrong,
// e.g. an order with 2 products has 2 rows but is only 1 order.
function updateStatCards(totals) {
  document.getElementById("statTotalOrders").textContent = totals.totalOrders;
  document.getElementById("statTotalRevenue").textContent = money(totals.totalRevenue);
  document.getElementById("statTotalCustomers").textContent = totals.totalCustomers;
  document.getElementById("statAvgOrder").textContent = money(totals.avgOrderValue);
}

// Show one message row in place of the data rows
function showPlaceholder(html, columnCount) {
  document.getElementById("summaryTableBody").innerHTML = `
    <tr>
      <td colspan="${columnCount}" class="table-placeholder">
        <div class="placeholder-content">
          <div class="placeholder-icon">📊</div>
          <p>${html}</p>
        </div>
      </td>
    </tr>`;
}

function clearTable() {
  document.getElementById("resultCount").textContent = "No data loaded";
  renderHeader(DETAIL_COLUMNS);
  showPlaceholder("Use the filters above and click <strong>Search</strong> to load data.", DETAIL_COLUMNS.length);

  // Reset stat cards
  ["statTotalOrders", "statTotalRevenue", "statTotalCustomers", "statAvgOrder"]
    .forEach((id) => {
      document.getElementById(id).textContent = "–";
    });
}

function resetFilters() {
  ["startDate", "endDate", "productCategory", "genderFilter", "statusFilter", "minAge", "maxAge"]
    .forEach((id) => {
      document.getElementById(id).value = "";
    });
  document.getElementById("groupBy").value = "detail";
  document.getElementById("sortBy").value = "date_desc";

  clearTable();
  document.getElementById("message").className = "message hidden";
}

// =============================================================
// EXPORT CSV: reads the HTML table, so the file always matches what is on the screen
// =============================================================
function exportCSV() {
  const messageEl = document.getElementById("message");
  if (document.querySelector("#summaryTableBody .table-placeholder")) {
    showMessage(messageEl, "There is no data to export. Click Search first.", "error");
    return;
  }

  const tableRows = [...document.getElementById("summaryTable").rows]; // header row + data rows
  const csv = tableRows
    .map((row) => [...row.cells].map((cell) => csvValue(cell.textContent)).join(","))
    .join("\r\n");

  // NEW: a Blob is a file made in the browser's memory. We give it a temporary link and click it.
  // "\uFEFF" at the start tells Excel that the file is UTF-8 text.
  const blob = new Blob(["\uFEFF" + csv], { type: "text/csv;charset=utf-8" });
  const link = document.createElement("a");
  link.href = URL.createObjectURL(blob);
  link.download = "sales_order_summary.csv";
  link.click();
  URL.revokeObjectURL(link.href); // free the memory
  messageEl.className = "message hidden";
}

// Quotes keep a value with a comma in one column. A quote inside the value is doubled.
// Excel runs text starting with = + - @ as a formula, so a ' is added in front
// (a member could choose a username like "=1+1").
function csvValue(text) {
  const safeText = /^[=+\-@]/.test(text) ? `'${text}` : text;
  return `"${safeText.replace(/"/g, '""')}"`;
}

function showMessage(el, msg, type) {
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}

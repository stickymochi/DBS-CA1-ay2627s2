const { query } = require("../config/database");

// All filtering, grouping, sorting and adding up is done inside the two database functions.
// A filter that is null is skipped.

const getSalesOrderSummary = async (f) => {
  const result = await query(
    "SELECT * FROM get_sale_order_summary($1, $2, $3, $4, $5, $6, $7, $8, $9)",
    [f.startDate, f.endDate, f.gender, f.category, f.status, f.minAge, f.maxAge, f.groupBy, f.sortBy]
  );
  return result.rows;
};

// The numbers for the 4 stat cards. Uses the same filters, and always returns exactly one row.
const getSalesOrderTotals = async (f) => {
  const result = await query(
    "SELECT * FROM get_sale_order_totals($1, $2, $3, $4, $5, $6, $7)",
    [f.startDate, f.endDate, f.gender, f.category, f.status, f.minAge, f.maxAge]
  );
  return result.rows[0];
};

module.exports = { getSalesOrderSummary, getSalesOrderTotals };

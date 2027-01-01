const adminModel = require("../models/adminModel");
const { sendError } = require("./errorHelper");

const getSalesOrderSummary = async (req, res) => {
  // req.query holds the values after the ? in the URL. An empty filter ("") becomes null.
  const q = req.query;
  const filters = {
    startDate: q.startDate || null,
    endDate: q.endDate || null,
    gender: q.gender || null,
    category: q.category || null,
    status: q.status || null,
    minAge: q.minAge || null,
    maxAge: q.maxAge || null,
    // The database function does not accept NULL for these two, so use its default values
    groupBy: q.groupBy || "detail",
    sortBy: q.sortBy || "date_desc",
  };
  try {
    const rows = await adminModel.getSalesOrderSummary(filters);
    const totals = await adminModel.getSalesOrderTotals(filters);
    res.json({ success: true, message: "Sales order summary loaded.", data: { rows, totals } });
  } catch (err) {
    sendError(res, err);
  }
};

module.exports = { getSalesOrderSummary };

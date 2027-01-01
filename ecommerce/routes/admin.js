const express = require("express");
const router = express.Router();
const adminController = require("../controllers/adminController");
const { verifyToken, verifyAdmin } = require("../middleware/auth");

// verifyToken runs first (who are you?), then verifyAdmin (is your role 1?)
router.get("/dashboard/salesOrderSummary", verifyToken, verifyAdmin, adminController.getSalesOrderSummary);

module.exports = router;

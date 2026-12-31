// Used in the catch block of the controllers that call our database functions.
// NEW: PostgreSQL gives every error a code. 'P0001' means it came from RAISE EXCEPTION
// in one of our own functions, so the message is safe and useful to show to the user.
const sendError = (res, err) => {
  if (err.code === "P0001") {
    return res.status(400).json({ success: false, message: err.message });
  }
  // Any other error is unexpected: log the details, but do not show them to the user
  console.log(err);
  res.status(500).json({ success: false, message: "Server error." });
};

module.exports = { sendError };

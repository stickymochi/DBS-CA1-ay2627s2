// Small helpers shared by the review pages and the product page (loaded before the page's own script.js)

// Go to the login page if there is no token, otherwise show the username in the navbar
function checkLogin() {
  if (!localStorage.getItem("token")) {
    window.location.href = "/auth/login";
    return false;
  }
  document.getElementById("navUsername").textContent = localStorage.getItem("username") || "User";
  return true;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}

function showMessage(msg, type) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = `message ${type}`;
}

// Send a request with the login token and return the JSON reply: { success, message, ... }
async function callApi(method, url, body) {
  const options = {
    method,
    headers: { Authorization: `Bearer ${localStorage.getItem("token")}` },
  };
  if (body) {
    options.headers["Content-Type"] = "application/json";
    options.body = JSON.stringify(body);
  }
  try {
    const res = await fetch(url, options);
    return await res.json();
  } catch (err) {
    return { success: false, message: "Cannot connect to server. Is the app running?" };
  }
}

// Used by the create, update and delete forms: send the request, then show the result.
// If it worked, go to the My Reviews page after 1 second.
async function submitReview(method, url, body) {
  const button = document.getElementById("submitBtn");
  button.disabled = true; // stops a double click from sending the request twice
  const data = await callApi(method, url, body);
  showMessage(data.message, data.success ? "success" : "error");
  if (data.success) {
    setTimeout(() => { window.location.href = "/review/retrieve/all"; }, 1000);
  } else {
    button.disabled = false;
  }
}

"use strict";
const form = document.querySelector("#credentials");
const accountStatus = document.querySelector("#account-status");
const signOut = document.querySelector("#sign-out");
const scoreStatus = document.querySelector("#score-status");
const table = document.querySelector("#scores");
const refresh = document.querySelector("#refresh");
const playBrowser = document.querySelector("#play-browser");
if (playBrowser) fetch("/api/play").then(response => response.json()).then(result => {
  playBrowser.hidden = !result.ready;
}).catch(() => {});

async function request(path, data) {
  const response = await fetch(path, data === undefined ? {} : {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(data)
  });
  if (response.status === 204) return null;
  const result = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(result.message || (response.status === 429
    ? "Too many attempts. Try again in a minute." : "The server could not complete the request."));
  return result;
}

function account(username) {
  form.hidden = Boolean(username);
  signOut.hidden = !username;
  accountStatus.textContent = username ? "Signed in as " + username : "";
}

async function scores() {
  refresh.disabled = true;
  try {
    const rows = await request("/api/scoreboard");
    const body = table.tBodies[0];
    body.replaceChildren(...rows.map((entry, index) => {
      const row = document.createElement("tr");
      [index + 1, entry.name, entry.wins, entry.losses].forEach(value => {
        row.insertCell().textContent = value;
      });
      return row;
    }));
    table.hidden = rows.length === 0;
    scoreStatus.textContent = rows.length ? "" : "No confirmed duels yet.";
  } catch {
    scoreStatus.textContent = "Could not load standings.";
  } finally {
    refresh.disabled = false;
  }
}

form.addEventListener("submit", async event => {
  event.preventDefault();
  const action = event.submitter?.value || "login";
  const fields = Object.fromEntries(new FormData(form));
  const buttons = [...form.querySelectorAll("button")];
  buttons.forEach(button => { button.disabled = true; });
  accountStatus.textContent = "Working…";
  try {
    if (action === "register") await request("/api/register", fields);
    const { username } = await request("/api/login", fields);
    form.reset();
    account(username);
  } catch (error) {
    accountStatus.textContent = error.message;
  } finally {
    buttons.forEach(button => { button.disabled = false; });
  }
});

signOut.addEventListener("click", async () => {
  try {
    await request("/api/logout", {});
    account(null);
  } catch (error) {
    accountStatus.textContent = error.message;
  }
});
refresh.addEventListener("click", scores);
request("/api/me").then(result => account(result.username))
  .catch(() => { accountStatus.textContent = "Could not check your sign-in."; });
scores();

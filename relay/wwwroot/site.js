"use strict";
const form = document.querySelector("#credentials");
const accountStatus = document.querySelector("#account-status");
const signOut = document.querySelector("#sign-out");
const scoreStatus = document.querySelector("#score-status");
const table = document.querySelector("#scores");
const refresh = document.querySelector("#refresh");
const playBrowser = document.querySelector("#play-browser");
const byId = id => document.getElementById(id);
const preloadGame = byId("preload-game");
const preloadStatus = byId("preload-status");
const guestAccount = byId("guest-account");
const resetForm = byId("reset-form");
const reviewForm = byId("feedback-form");
const feedbackStatus = byId("feedback-status");
const receivedFeedback = byId("received-feedback");
const captchaMount = byId("account-captcha");
let accountOptions = {};
let captchaWidget = null;
let currentUser = "";
let resetCode = "";

request("/api/play").then(({ ready, version }) => {
  playBrowser.hidden = !ready;
  if (!ready || !version || !("serviceWorker" in navigator)) return;
  preloadGame.hidden = false;
  preloadGame.addEventListener("click", async () => {
    preloadGame.disabled = true;
    preloadStatus.textContent = "Downloading the game data…";
    let timedOut;
    try {
      await import("/play/boot-cache.js");
      const worker = await window.SiegeBootCache.prepare(version);
      if (!worker) throw new Error("Preloading is unavailable.");
      const channel = new MessageChannel();
      try {
        const stored = await new Promise(resolve => {
          timedOut = setTimeout(() => resolve(false), 12 * 60_000);
          channel.port1.onmessage = event => resolve(event.data);
          worker.postMessage("preload", [channel.port2]);
        });
        if (!stored) throw new Error("Game data could not be saved.");
      } finally {
        channel.port1.close();
      }
      preloadStatus.textContent = "Game data ready in this browser.";
      preloadGame.hidden = true;
    } catch (error) {
      preloadStatus.textContent = error.message;
    } finally {
      clearTimeout(timedOut);
      preloadGame.disabled = false;
    }
  });
}).catch(() => {});

async function request(path, data) {
  const response = await fetch(path, data === undefined ? {} : {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(data)
  });
  if (response.status === 204 || response.status === 202) return null;
  const result = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(result.message || (response.status === 429
    ? "Too many attempts. Try again in a minute." : "The server could not complete the request."));
  return result;
}

function account({ username, recoveryEmailVerified }) {
  currentUser = username || "";
  guestAccount.hidden = Boolean(username || resetCode);
  resetForm.hidden = !resetCode;
  signOut.hidden = !username || Boolean(resetCode);
  byId("forgot-account").hidden = !accountOptions.recoveryEnabled;
  byId("recovery-account").hidden = !username || !accountOptions.recoveryEnabled || Boolean(resetCode);
  byId("recovery-state").textContent = recoveryEmailVerified ? "Recovery email verified." : "Add an email you can access.";
  byId("link-game").hidden = !username || Boolean(resetCode);
  byId("game-code-label").hidden = true;
  byId("game-code").hidden = true;
  byId("game-code").value = "";
  byId("duel-feedback").hidden = !username || Boolean(resetCode);
  reviewForm.hidden = true;
  reviewForm.reset();
  receivedFeedback.replaceChildren();
  accountStatus.textContent = username && !resetCode ? "Signed in as " + username : "";
  if (username && !resetCode) feedback();
  if (!username && !resetCode) setupCaptcha().catch(error => { accountStatus.textContent = error.message; });
}

async function setupCaptcha() {
  if (!accountOptions.captchaRequired || captchaWidget !== null) return;
  captchaMount.hidden = false;
  if (!accountOptions.captchaSiteKey) throw new Error("Account CAPTCHA is unavailable.");
  if (!window.turnstile) {
    await new Promise((resolve, reject) => {
      const script = document.createElement("script");
      script.src = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
      script.onload = resolve;
      script.onerror = () => { script.remove(); reject(new Error("Could not load CAPTCHA.")); };
      document.head.append(script);
    });
  }
  await new Promise(resolve => window.turnstile.ready(resolve));
  captchaWidget = window.turnstile.render(captchaMount, { sitekey: accountOptions.captchaSiteKey, action: "account" });
}

function captcha() {
  if (!accountOptions.captchaRequired) return "";
  const value = captchaWidget !== null && window.turnstile.getResponse(captchaWidget);
  if (!value) throw new Error("Complete the CAPTCHA and try again.");
  return value;
}

async function scores() {
  refresh.disabled = true;
  try {
    const rows = await request("/api/scoreboard");
    const body = table.tBodies[0];
    body.replaceChildren(...rows.map((entry, index) => {
      const row = document.createElement("tr");
      const rating = entry.ratings ? `${entry.rating.toFixed(1)} ★ (${entry.ratings})` : "—";
      [index + 1, entry.name, entry.wins, entry.losses, rating].forEach(value => {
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
    await request("/api/" + action, { ...fields, client: "web", captcha: captcha() });
    form.reset();
    account(await request("/api/me"));
  } catch (error) {
    accountStatus.textContent = error.message;
  } finally {
    if (captchaWidget !== null) window.turnstile.reset(captchaWidget);
    buttons.forEach(button => { button.disabled = false; });
  }
});

signOut.addEventListener("click", async () => {
  try {
    await request("/api/logout", {});
    account({});
  } catch (error) {
    accountStatus.textContent = error.message;
  }
});
byId("forgot-form").addEventListener("submit", async event => {
  event.preventDefault();
  const target = event.currentTarget;
  const button = target.querySelector("button");
  button.disabled = true;
  try {
    await request("/api/recovery/forgot", { ...Object.fromEntries(new FormData(target)), captcha: captcha() });
    accountStatus.textContent = "If that address is verified, a reset link will arrive shortly.";
    target.reset();
  } catch (error) {
    accountStatus.textContent = error.message;
  } finally {
    if (captchaWidget !== null) window.turnstile.reset(captchaWidget);
    button.disabled = false;
  }
});
byId("recovery-form").addEventListener("submit", async event => {
  event.preventDefault();
  const target = event.currentTarget;
  const button = target.querySelector("button");
  button.disabled = true;
  try {
    await request("/api/recovery/email", Object.fromEntries(new FormData(target)));
    accountStatus.textContent = "Check your email for a verification link.";
  } catch (error) {
    accountStatus.textContent = error.message;
  } finally {
    target.elements.password.value = "";
    button.disabled = false;
  }
});
resetForm.addEventListener("submit", async event => {
  event.preventDefault();
  const button = resetForm.querySelector("button");
  button.disabled = true;
  try {
    await request("/api/recovery/reset", { code: resetCode, password: resetForm.elements.password.value });
    resetCode = "";
    account({});
    accountStatus.textContent = "Password updated. Sign in with your new password.";
  } catch (error) {
    accountStatus.textContent = error.message;
  } finally {
    resetForm.reset();
    button.disabled = false;
  }
});
byId("get-game-code").addEventListener("click", async () => {
  try {
    const { code } = await request("/api/game-code", {});
    byId("game-code-label").hidden = false;
    const input = byId("game-code");
    input.hidden = false;
    input.value = code;
    input.select();
  } catch (error) {
    accountStatus.textContent = error.message;
  }
});

async function feedback() {
  const username = currentUser;
  const refreshFeedback = byId("refresh-feedback");
  refreshFeedback.disabled = true;
  try {
    const { opponents, received } = await request("/api/feedback");
    if (username !== currentUser) return;
    const eligible = opponents.filter(match => !match.reviewed);
    reviewForm.elements.opponent.replaceChildren(...eligible.map(match => new Option(match.name, match.name)));
    reviewForm.hidden = eligible.length === 0;
    feedbackStatus.textContent = eligible.length ? "Rate a recent opponent once." : "No recent opponents to review.";
    receivedFeedback.replaceChildren(...received.map(review => {
      const row = document.createElement("li");
      row.textContent = `${review.from} · ${review.stars}/5${review.comment ? "\n" + review.comment : ""}`;
      return row;
    }));
  } catch (error) {
    if (username === currentUser) feedbackStatus.textContent = error.message;
  } finally {
    refreshFeedback.disabled = false;
  }
}

reviewForm.addEventListener("submit", async event => {
  event.preventDefault();
  const button = reviewForm.querySelector("button");
  button.disabled = true;
  const fields = Object.fromEntries(new FormData(reviewForm));
  try {
    await request("/api/feedback", { ...fields, stars: Number(fields.stars) });
    reviewForm.reset();
    await feedback();
    feedbackStatus.textContent = "Feedback sent.";
    scores();
  } catch (error) {
    feedbackStatus.textContent = error.message;
  } finally {
    button.disabled = false;
  }
});

byId("refresh-feedback").addEventListener("click", feedback);
refresh.addEventListener("click", scores);
async function initializeAccount() {
  const action = /^(verify|reset)=([0-9a-f]{64})$/i.exec(location.hash.slice(1));
  if (action) {
    history.replaceState(null, "", "/#account-title");
    if (action[1] === "reset") resetCode = action[2];
  }
  accountOptions = await request("/api/account-options");
  account(await request("/api/me"));
  if (action?.[1] === "verify") {
    await request("/api/recovery/verify", { code: action[2] });
    account(await request("/api/me"));
    accountStatus.textContent = "Recovery email verified.";
  }
}
initializeAccount().catch(error => { accountStatus.textContent = error.message; });
scores();

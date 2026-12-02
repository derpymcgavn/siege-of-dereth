"use strict";

const assert = require("node:assert/strict");
const { randomBytes } = require("node:crypto");
const { readFileSync } = require("node:fs");
const { setTimeout } = require("node:timers/promises");

const [base, dataPath, phase] = process.argv.slice(2);
const origin = base.replace("http:", "https:");
const users = ["TufaRunner", "MireScout"];
const password = randomBytes(17).toString("hex");
const credentials = username => ({ username, password, client: "game" });

function request(path, data, headers = {}) {
  return fetch(base + path, {
    method: data === undefined ? "GET" : "POST",
    headers: { "Content-Type": "application/json", "X-Forwarded-Proto": "https", ...headers },
    body: data === undefined ? undefined : JSON.stringify(data)
  });
}

async function login(username) {
  const response = await request("/api/login", credentials(username));
  assert.equal(response.status, 200);
  return (await response.json()).token;
}

async function socket() {
  const ws = new WebSocket(base.replace("http:", "ws:") + "/duel");
  const pending = [];
  ws.addEventListener("message", event => pending.push(JSON.parse(event.data)));
  await new Promise((resolve, reject) => {
    ws.addEventListener("open", resolve, { once: true });
    ws.addEventListener("error", reject, { once: true });
  });
  return {
    send: info => ws.send(JSON.stringify(info)),
    close: () => ws.close(),
    receive: async () => {
      for (let retries = 0; retries < 80 && !pending.length; retries++) await setTimeout(25);
      assert(pending.length, "Waiting for a room response");
      return pending.shift();
    }
  };
}

async function leaderboard() {
  const response = await request("/api/scoreboard");
  assert.equal(response.status, 200);
  return response.json();
}

const unrated = [{ name: users[0], wins: 1, losses: 0, rating: null, ratings: 0 },
  { name: users[1], wins: 0, losses: 1, rating: null, ratings: 0 }];
const expected = [unrated[0], { ...unrated[1], rating: 5, ratings: 1 }];

async function main() {
  if (phase === "restart") {
    assert.deepEqual(await leaderboard(), expected);
    console.log("PASS standings survived a relay restart");
    return;
  }
  assert.match(await (await request("/")).text(), /Player account/i);
  assert.match(await (await request("/atlas")).text(), /Card Atlas/i);
  assert.equal((await request("/api/register", credentials("OtherOrigin"), { Origin: "https://ggprix.derptide.net" })).status, 403);
  for (const username of users)
    assert.equal((await request("/api/register", credentials(username), { Origin: origin })).status, 200);
  assert.equal((await request("/api/register", credentials(users[0].toLowerCase()))).status, 409);
  assert.equal((await request("/api/login", { ...credentials(users[0]), password: "IncorrectPassphrase" })).status, 401);
  const browser = await request("/api/login", { username: users[0], password }, { Origin: origin });
  const cookie = browser.headers.get("set-cookie");
  assert.match(cookie, /__Host-Siege=/);
  assert.match(cookie, /secure/i);
  assert.match(cookie, /samesite=strict/i);
  assert.match(cookie, /httponly/i);
  assert.equal((await (await request("/api/me", undefined, { Cookie: cookie.split(";")[0] })).json()).username, users[0]);
  const codeHeader = { Cookie: cookie.split(";")[0] };
  const code = (await (await request("/api/game-code", {}, codeHeader)).json()).code;
  assert.match(code, /^[A-F0-9]{32}$/);
  assert.equal((await request("/api/game-code/redeem", { code })).status, 200);
  assert.equal((await request("/api/game-code/redeem", { code })).status, 401);
  const tokens = [await login(users[0]), await login(users[1])];
  const hostToken = { Authorization: "Bearer " + tokens[0] };
  const guestToken = { Authorization: "Bearer " + tokens[1] };
  const review = { opponent: users[1], stars: 5, comment: "Good match <strong>well played</strong>" };
  assert.equal((await request("/api/feedback", review)).status, 401);
  assert.equal((await request("/api/feedback", review, hostToken)).status, 409);
  const [host, guest, privateRoom, third] = await Promise.all([socket(), socket(), socket(), socket()]);
  try {
    privateRoom.send({ type: "host", protocol: 1 });
    assert.equal((await privateRoom.receive()).type, "room");
    assert.deepEqual(await (await request("/api/rooms")).json(), []);
    host.send({ type: "host", protocol: 1, listed: true, battlefield: "tufa_menhir", token: tokens[0] });
    const room = await host.receive();
    assert.deepEqual(await (await request("/api/rooms")).json(), [{ code: room.code, host: users[0], battlefield: "tufa_menhir" }]);
    guest.send({ type: "join", protocol: 1, code: room.code, token: tokens[1] });
    assert.equal((await guest.receive()).type, "room");
    assert.deepEqual(await (await request("/api/rooms")).json(), []);
    third.send({ type: "join", protocol: 1, code: room.code });
    assert.equal((await third.receive()).type, "error");
    host.send({ type: "result", winner: 0 });
    await setTimeout(60);
    assert.deepEqual(await leaderboard(), []);
    guest.send({ type: "result", winner: 0 });
    for (let retry = 0; retry < 50 && (await leaderboard()).length === 0; retry++) await setTimeout(30);
    assert.deepEqual(await leaderboard(), unrated);
    guest.send({ type: "result", winner: 0 });
    host.send({ type: "result", winner: 1 });
    assert.deepEqual(await leaderboard(), unrated);
    assert.equal((await request("/api/feedback", { ...review, stars: 6 }, hostToken)).status, 400);
    assert.equal((await request("/api/feedback", review, hostToken)).status, 204);
    assert.equal((await request("/api/feedback", review, hostToken)).status, 409);
    assert.deepEqual(await leaderboard(), expected);
    const received = (await (await request("/api/feedback", undefined, guestToken)).json()).received;
    assert.equal(received[0].comment, review.comment);
    assert.deepEqual((await (await request("/api/feedback", undefined, hostToken)).json()).received, []);
    assert(!JSON.stringify(await leaderboard()).includes("well played"));
    assert(!readFileSync(dataPath, "utf8").includes(password));
  } finally {
    for (const client of [host, guest, privateRoom, third]) client.close();
  }
  const bearer = { Authorization: "Bearer " + tokens[1] };
  assert.equal((await request("/api/logout", {}, bearer)).status, 204);
  assert.equal((await (await request("/api/me", undefined, bearer)).json()).username, null);
  console.log("PASS portal, private/public rooms, account security, agreed results and sign-out");
}

main().catch(error => { console.error(error); process.exitCode = 1; });

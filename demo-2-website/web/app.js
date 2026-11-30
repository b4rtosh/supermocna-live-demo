// Demo page: nickname in sessionStorage, visits and stats via the function, congratulations from config.json.
// Visible text is in Polish because the page is for the course participants.
"use strict";

// sessionStorage: the nickname survives a page refresh but not closing the tab.
// Switch to localStorage to keep it after the tab is closed too.
const store = sessionStorage;

const STATS_POLL_MS = 5000;
const CONFIG_POLL_MS = 10000;
const CONFIG_RETRY_MS = 5000;

const $ = (id) => document.getElementById(id);
let config = null;

function newVisitorId() {
  if (crypto.randomUUID) return crypto.randomUUID();
  const b = crypto.getRandomValues(new Uint8Array(16));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  const h = [...b].map((x) => x.toString(16).padStart(2, "0")).join("");
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}

async function loadConfig() {
  const r = await fetch("config.json", { cache: "no-store" });
  if (!r.ok) throw new Error("config.json missing");
  return r.json();
}

function callApi(path, options = {}) {
  const base = config.apiUrl.replace(/\/$/, "");
  return fetch(base + path, { cache: "no-store", ...options });
}

function renderCongrats() {
  const section = $("congrats");
  if (config.congrats) {
    $("congrats-text").textContent = config.congratsMessage || "Gratulacje!";
    section.hidden = false;
  } else {
    section.hidden = true;
  }
}

function renderSocials() {
  const list = $("socials");
  list.replaceChildren();
  for (const s of config.socials || []) {
    if (!/^https:\/\//.test(s.url)) continue;
    const li = document.createElement("li");
    const a = document.createElement("a");
    a.href = s.url;
    a.textContent = s.name;
    a.target = "_blank";
    a.rel = "noopener noreferrer";
    li.append(a);
    list.append(li);
  }
  $("contact").hidden = list.children.length === 0;
}

function renderStats(data) {
  $("views").textContent = data.views;
  $("participants").textContent = data.participants;
  const mine = store.getItem("nick");
  const list = $("nick-list");
  list.replaceChildren();
  for (const nick of data.nicks || []) {
    const li = document.createElement("li");
    li.textContent = nick; // textContent: a nickname is never interpreted as HTML
    if (nick === mine) li.className = "mine";
    list.append(li);
  }
}

// Same normalization as the server (trim, collapse whitespace), so the own nickname matches the list.
const normalizeNick = (nick) => nick.trim().replace(/\s+/g, " ");

async function recordVisit(rawNick) {
  const nick = normalizeNick(rawNick);
  const visitorId = store.getItem("visitorId") || newVisitorId();
  let r;
  try {
    r = await callApi("/visit", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ visitorId, nick }),
    });
  } catch (_) {
    // Network failure, or a platform error (429/503) without CORS headers.
    throw new Error("Brak połączenia z serwerem. Spróbuj za chwilę.");
  }
  const data = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(data.error || "Nie udało się zapisać wizyty.");
  store.setItem("visitorId", visitorId);
  store.setItem("nick", nick);
  return data;
}

function enter(data) {
  $("nick-form").hidden = true;
  $("my-nick").textContent = store.getItem("nick");
  $("stats").hidden = false;
  renderStats(data);
}

async function refreshStats() {
  try {
    const r = await callApi("/stats");
    if (r.ok) renderStats(await r.json());
  } catch (_) { /* temporary network issue: retry on the next tick */ }
}

async function refreshConfig() {
  try {
    config = await loadConfig();
    renderCongrats();
  } catch (_) { /* same as above */ }
}

async function start() {
  try {
    config = await loadConfig();
  } catch (e) {
    // config.json doesn't exist yet (apply still running): show a message, keep the form hidden, retry.
    $("status").textContent = "Strona jeszcze się konfiguruje. Za chwilę spróbuję ponownie…";
    $("status").hidden = false;
    setTimeout(start, CONFIG_RETRY_MS);
    return;
  }
  $("status").hidden = true;
  if (config.title) {
    $("title").textContent = config.title;
    document.title = config.title;
  }
  renderCongrats();
  renderSocials();
  setInterval(refreshConfig, CONFIG_POLL_MS);

  $("nick-form").addEventListener("submit", async (ev) => {
    ev.preventDefault();
    const button = ev.target.querySelector("button");
    button.disabled = true;
    $("error").textContent = "";
    try {
      enter(await recordVisit($("nick").value));
    } catch (e) {
      $("error").textContent = e.message;
    } finally {
      button.disabled = false;
    }
  });

  const saved = store.getItem("nick");
  if (saved) {
    // Page refresh: count a view without asking for the nickname again.
    try {
      enter(await recordVisit(saved));
    } catch (e) {
      $("nick-form").hidden = false;
      $("error").textContent = e.message;
    }
  } else {
    $("nick-form").hidden = false;
    $("nick").focus();
  }

  setInterval(() => {
    if (!$("stats").hidden && !document.hidden) refreshStats();
  }, STATS_POLL_MS);
}

start();

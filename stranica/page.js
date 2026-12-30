// The upper half of the screen asks for the location, the rows below leave the page in different ways. Every answer goes to the server's log, so the test only has to tap.
const out = document.getElementById("out"), t0 = Date.now();
const state = () => navigator.permissions?.query({ name: "geolocation" }).then((s) => s.state, () => "?") ?? Promise.resolve("none");
const log = (o) => {
  const r = { page: document.title, host: location.hostname, icon: navigator.standalone === true, display: matchMedia("(display-mode: standalone)").matches, at: Date.now() - t0, ...o };
  out.textContent = JSON.stringify(r, null, 1);
  return fetch("/log", { method: "POST", body: JSON.stringify(r), keepalive: true }).catch(() => {});
};
let refused = false;
function ask(how) { // asked first, looked up after: waiting for anything here would lose the tap
  const t = performance.now(), ms = () => Math.round(performance.now() - t);
  navigator.geolocation.getCurrentPosition(
    async (p) => { const m = ms(); refused = false; log({ how, result: "ok", ms: m, lat: p.coords.latitude, state: await state() }); },
    async (e) => { const m = ms(); refused = e.code === 1; log({ how, result: "error", code: e.code, message: e.message, ms: m, state: await state() }); },
    { enableHighAccuracy: true, maximumAge: 0, timeout: 20000 });
}
let taps = 0;
document.getElementById("ask").onclick = () => {
  taps++;
  if (refused && taps === 2) { sessionStorage.setItem("again", "1"); location.reload(); return; } // a retry that opens the page anew
  ask("tap " + taps);
};
document.getElementById("again").onclick = () => location.reload();
for (const a of document.querySelectorAll("a")) a.addEventListener("click", () => log({ how: "left by " + a.id }));
state().then((s) => log({ how: "opened", state: s, agent: navigator.userAgent }));
if (sessionStorage.getItem("again")) { sessionStorage.removeItem("again"); ask("on load, no tap"); }
if (document.documentElement.dataset.sw !== undefined || document.querySelector("link[rel=manifest]")) navigator.serviceWorker?.register("sw.js").catch((e) => log({ how: "sw", result: String(e) }));

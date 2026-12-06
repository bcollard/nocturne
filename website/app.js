/* Nocturne site: theme toggle, copy buttons and the hero demo.
   No dependencies. Everything degrades to a static page without it. */
(() => {
  "use strict";
  const $ = (sel, root = document) => root.querySelector(sel);
  const root = document.documentElement;

  /* ---------- Theme toggle ---------- */
  const isDark = () =>
    root.dataset.theme === "dark" ||
    (root.dataset.theme === "auto" && matchMedia("(prefers-color-scheme: dark)").matches);

  $("#themeToggle")?.addEventListener("click", () => {
    const next = isDark() ? "light" : "dark";
    root.dataset.theme = next;
    try { localStorage.setItem("theme", next); } catch (e) { /* private mode: fine */ }
  });

  /* ---------- Copy buttons ---------- */
  function fallbackCopy(text) {
    const area = document.createElement("textarea");
    area.value = text;
    area.setAttribute("readonly", "");
    area.style.cssText = "position:fixed;left:-999px;top:0";
    document.body.appendChild(area);
    area.select();
    let ok = false;
    try { ok = document.execCommand("copy"); } catch (e) { ok = false; }
    area.remove();
    return ok;
  }

  document.querySelectorAll(".copy").forEach((button) => {
    button.addEventListener("click", async () => {
      const text = button.dataset.copy || "";
      let ok = false;
      try { await navigator.clipboard.writeText(text); ok = true; }
      catch (e) { ok = fallbackCopy(text); }
      const label = button.textContent;
      button.textContent = ok ? "Copied" : "Select & ⌘C";
      setTimeout(() => { button.textContent = label; }, 1400);
    });
  });

  /* ---------- Hero demo ----------
     Plays the real interaction on the mock menu: open, Stay Awake For → 1 Hour,
     then Keep Display On, then Allow Sleep. Skipped for reduced motion, paused
     while off-screen or in a background tab. */
  const mock = $("#mock");
  if (!mock || matchMedia("(prefers-reduced-motion: reduce)").matches) return;

  const menu = $("#mockMenu"), sub = $("#mockSub"), moon = $("#mockMoon");
  const status = $("#mockStatus"), toggle = $("#mockToggle"), forRow = $("#mockFor");
  const hour = $("#mockHour"), display = $("#mockDisplay"), assert = $("#mockAssert");

  let token = 0;
  const sleep = (ms, mine) => new Promise((resolve) => setTimeout(() => resolve(mine === token), ms));
  const hl = (row) => { mock.querySelectorAll(".row.hl").forEach((r) => r.classList.remove("hl")); if (row) row.classList.add("hl"); };
  const open = (on) => { menu.classList.toggle("open", on); moon.classList.toggle("open", on); if (!on) { sub.classList.remove("open"); hl(null); } };

  function state(active, minutes, displayOn) {
    mock.classList.toggle("active", active);
    toggle.firstChild.textContent = active ? "Allow Sleep" : "Stay Awake";
    display.classList.toggle("check", displayOn);
    status.textContent = !active ? "Sleep allowed"
      : minutes == null ? "Awake until you stop it"
      : `Awake for ${Math.floor(minutes / 60)} h ${String(minutes % 60).padStart(2, "0")} min more`;
    const kinds = active ? ["PreventUserIdleSystemSleep"].concat(displayOn ? ["PreventUserIdleDisplaySleep"] : []) : [];
    assert.innerHTML = kinds.length ? kinds.map((k) => `Nocturne: <span class="hit">${k}</span>`).join("<br>") : "(nothing held)";
  }

  async function loop(mine) {
    while (true) {
      state(false, null, false); open(false);
      if (!await sleep(1400, mine)) return;
      open(true);                       if (!await sleep(900, mine)) return;
      hl(toggle);                       if (!await sleep(350, mine)) return;
      hl(forRow); sub.classList.add("open"); if (!await sleep(700, mine)) return;
      hl(hour);                         if (!await sleep(650, mine)) return;
      open(false); state(true, 60, false); if (!await sleep(1800, mine)) return;
      open(true);                       if (!await sleep(800, mine)) return;
      hl(display);                      if (!await sleep(600, mine)) return;
      state(true, 59, true); open(false); if (!await sleep(2200, mine)) return;
      open(true);                       if (!await sleep(800, mine)) return;
      hl(toggle);                       if (!await sleep(650, mine)) return;
      open(false); state(false, null, true); if (!await sleep(2000, mine)) return;
    }
  }

  const start = () => { token += 1; loop(token); };
  const stop = () => { token += 1; };
  let onScreen = true;
  new IntersectionObserver(([entry]) => {
    onScreen = entry.isIntersecting;
    if (onScreen && !document.hidden) start(); else stop();
  }).observe(mock);
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) stop(); else if (onScreen) start();
  });
})();

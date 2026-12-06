/* Nocturne site: theme toggle, copy buttons, install tabs, section highlight
   in the sidebar, and the menu demo. No dependencies; the page works without it. */
(() => {
  "use strict";
  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];
  const root = document.documentElement;

  /* ---------- Theme ---------- */
  const isDark = () =>
    root.dataset.theme === "dark" ||
    (root.dataset.theme === "auto" && !matchMedia("(prefers-color-scheme: light)").matches);
  $("#themeToggle")?.addEventListener("click", () => {
    const next = isDark() ? "light" : "dark";
    root.dataset.theme = next;
    try { localStorage.setItem("theme", next); } catch (e) { /* private mode */ }
  });

  /* ---------- Copy buttons ---------- */
  function fallbackCopy(text) {
    const area = document.createElement("textarea");
    area.value = text;
    area.style.cssText = "position:fixed;left:-999px;top:0";
    document.body.appendChild(area);
    area.select();
    let ok = false;
    try { ok = document.execCommand("copy"); } catch (e) { ok = false; }
    area.remove();
    return ok;
  }
  $$(".copy").forEach((button) => {
    button.addEventListener("click", async () => {
      const text = button.dataset.copy || "";
      let ok = false;
      try { await navigator.clipboard.writeText(text); ok = true; } catch (e) { ok = fallbackCopy(text); }
      const label = button.textContent;
      button.textContent = ok ? "Copied" : "Select and ⌘C";
      setTimeout(() => { button.textContent = label; }, 1400);
    });
  });

  /* ---------- Install tabs ---------- */
  const tabs = $$('[role="tab"]');
  tabs.forEach((tab) => tab.addEventListener("click", () => {
    tabs.forEach((t) => {
      const selected = t === tab;
      t.setAttribute("aria-selected", String(selected));
      $("#" + t.getAttribute("aria-controls")).hidden = !selected;
    });
  }));

  /* ---------- Sidebar: mark the section in view ---------- */
  const links = $$(".toc a");
  const byId = new Map(links.map((a) => [a.getAttribute("href").slice(1), a]));
  const seen = new IntersectionObserver((entries) => {
    entries.forEach((entry) => {
      if (!entry.isIntersecting) return;
      links.forEach((a) => a.classList.remove("on"));
      byId.get(entry.target.id)?.classList.add("on");
    });
  }, { rootMargin: "-30% 0px -60% 0px" });
  byId.forEach((_, id) => { const el = document.getElementById(id); if (el) seen.observe(el); });

  /* ---------- Menu demo ----------
     Opens the menu, starts a 1-hour session, turns on Keep Display On, then
     Allow Sleep. Skipped for reduced motion; paused off-screen or in a
     background tab. */
  const mock = $("#mock");
  if (!mock || matchMedia("(prefers-reduced-motion: reduce)").matches) return;

  const menu = $("#mockMenu"), sub = $("#mockSub"), moon = $("#mockMoon");
  const status = $("#mockStatus"), toggle = $("#mockToggle"), forRow = $("#mockFor");
  const hour = $("#mockHour"), display = $("#mockDisplay"), assert = $("#mockAssert"), time = $("#mockTime");

  let token = 0;
  const wait = (ms, mine) => new Promise((resolve) => setTimeout(() => resolve(mine === token), ms));
  const hl = (item) => { $$(".item.hl", mock).forEach((r) => r.classList.remove("hl")); if (item) item.classList.add("hl"); };
  const open = (on) => { menu.classList.toggle("open", on); moon.classList.toggle("open", on); if (!on) { sub.classList.remove("open"); hl(null); } };

  function state(active, minutes, displayOn) {
    mock.classList.toggle("active", active);
    toggle.firstChild.textContent = active ? "Allow Sleep" : "Stay Awake";
    display.classList.toggle("check", displayOn);
    time.textContent = active && minutes != null ? `${Math.floor(minutes / 60)}:${String(minutes % 60).padStart(2, "0")}` : "";
    status.textContent = !active ? "Sleep allowed"
      : `Awake for ${Math.floor(minutes / 60)} h ${String(minutes % 60).padStart(2, "0")} min more`;
    const kinds = active ? ["PreventUserIdleSystemSleep"].concat(displayOn ? ["PreventUserIdleDisplaySleep"] : []) : [];
    assert.innerHTML = kinds.length ? kinds.map((k) => `Nocturne: <span class="hit">${k}</span>`).join("\n") : "(nothing held)";
  }

  async function loop(mine) {
    for (;;) {
      state(false, null, false); open(false);
      if (!await wait(1400, mine)) return;
      open(true);                            if (!await wait(900, mine)) return;
      hl(toggle);                            if (!await wait(350, mine)) return;
      hl(forRow); sub.classList.add("open"); if (!await wait(700, mine)) return;
      hl(hour);                              if (!await wait(650, mine)) return;
      open(false); state(true, 60, false);   if (!await wait(1800, mine)) return;
      open(true);                            if (!await wait(800, mine)) return;
      hl(display);                           if (!await wait(600, mine)) return;
      state(true, 59, true); open(false);    if (!await wait(2200, mine)) return;
      open(true);                            if (!await wait(800, mine)) return;
      hl(toggle);                            if (!await wait(650, mine)) return;
      open(false); state(false, null, true); if (!await wait(2000, mine)) return;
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

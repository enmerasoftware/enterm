/* Enterm site: the Library list. The server renders every card and the first filtered view; this script filters,
   sorts and copies in place and keeps the filters in the address (?q=&kind=&program=&tag=&shelf=&sort=). */
(function () {
  "use strict";
  var E = window.Enterm, t = E.t;
  var $ = function (s) { return document.querySelector(s); };
  var $$ = function (s) { return Array.prototype.slice.call(document.querySelectorAll(s)); };
  var KINDS = { prompt: 1, race: 1, skill: 1 };
  var grid = $("#grid"), cGrid = $("#comm-grid");
  if (!grid || !cGrid) return;
  var q = $("#q"), program = $("#program"), form = $("#lib-search");
  var revSection = $("#reviewed"), cSection = $("#community");
  var texts = {};
  try { texts = JSON.parse(($("#lib-texts") || {}).textContent || "{}"); } catch (e) {}

  // An old link to a dialog (/library#id) goes to the item's own page.
  try {
    var hash = decodeURIComponent(location.hash.slice(1));
    if (hash && document.querySelector('.item[data-id="' + hash.replace(/["\\]/g, "") + '"]')) {
      location.replace(location.pathname.replace(/\/?$/, "/") + encodeURIComponent(hash));
      return;
    }
  } catch (e) {}

  var cards = $$(".item[data-id]").map(function (el) {
    return {
      el: el, id: el.getAttribute("data-id"), kind: el.getAttribute("data-kind"), shelf: el.getAttribute("data-shelf"),
      programs: (el.getAttribute("data-programs") || "").split(" "), tags: (el.getAttribute("data-tags") || "").split(" "),
      votes: +el.getAttribute("data-votes") || 0, created: el.getAttribute("data-created") || "",
      order: +el.getAttribute("data-order") || 0, hay: el.getAttribute("data-hay") || ""
    };
  });

  function fold(s) {
    return s.replace(/ı/g, "i").replace(/İ/g, "i").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
  }

  var state = { q: "", kind: "all", program: "", tag: "", shelf: "all", sort: "top" };
  function readURL() {
    try {
      var p = new URLSearchParams(location.search);
      var shelf = p.get("shelf") || p.get("source");
      state.q = (p.get("q") || "").slice(0, 200).trim();
      state.kind = KINDS[p.get("kind")] ? p.get("kind") : "all";
      state.program = /^[a-z0-9-]{1,40}$/.test(p.get("program") || "") ? p.get("program") : "";
      state.tag = /^[a-z0-9-]{1,40}$/.test(p.get("tag") || "") ? p.get("tag") : "";
      state.shelf = shelf === "reviewed" || shelf === "community" ? shelf : "all";
      state.sort = p.get("sort") === "new" ? "new" : "top";
    } catch (e) {}
  }
  function query(change) {
    var s = {}, k;
    for (k in state) s[k] = state[k];
    for (k in change || {}) s[k] = change[k];
    var p = new URLSearchParams();
    if (s.q) p.set("q", s.q);
    if (s.kind !== "all") p.set("kind", s.kind);
    if (s.program) p.set("program", s.program);
    if (s.tag) p.set("tag", s.tag);
    if (s.shelf !== "all") p.set("shelf", s.shelf);
    if (s.sort !== "top") p.set("sort", s.sort);
    var str = p.toString();
    return location.pathname + (str ? "?" + str : "");
  }

  function matches(c) {
    if (state.kind !== "all" && c.kind !== state.kind) return false;
    if (state.tag && c.tags.indexOf(state.tag) < 0) return false;
    if (state.program && c.programs.indexOf(state.program) < 0) return false;
    var words = fold(state.q).split(/\s+/).filter(Boolean);
    for (var i = 0; i < words.length; i++) if (c.hay.indexOf(words[i]) < 0) return false;
    return true;
  }
  function order(a, b) {
    if (state.sort === "new") return b.created.localeCompare(a.created) || a.order - b.order;
    return b.votes - a.votes || (a.shelf === "community" ? b.created.localeCompare(a.created) : a.order - b.order);
  }

  function setCurrent(sel, attr, value, change) {
    $$(sel).forEach(function (a) {
      var v = a.getAttribute(attr);
      if (v === value) a.setAttribute("aria-current", "true"); else a.removeAttribute("aria-current");
      a.href = query(change(v));
    });
  }

  function apply(push) {
    var rev = cards.filter(function (c) { return c.shelf === "reviewed"; });
    var comm = cards.filter(function (c) { return c.shelf === "community"; });
    var pool = state.shelf === "reviewed" ? rev : state.shelf === "community" ? comm : cards;
    var counts = { all: pool.length, prompt: 0, race: 0, skill: 0 };
    pool.forEach(function (c) { counts[c.kind]++; });
    $$(".kinds [data-n]").forEach(function (b) { b.textContent = String(counts[b.getAttribute("data-n")]); });

    [[grid, rev, $("#result-line"), $("#state")], [cGrid, comm, $("#comm-line"), $("#comm-state")]].forEach(function (g) {
      var list = g[1].slice().sort(order), shown = 0;
      list.forEach(function (c) {
        var ok = matches(c);
        c.el.hidden = !ok;
        if (ok) shown++;
        g[0].appendChild(c.el);
      });
      if (g[2]) g[2].textContent = g[1].length ? t("lp_showing", "{n} of {total}").replace("{n}", shown).replace("{total}", g[1].length) : "";
      if (g[3] && g[1].length) g[3].hidden = shown > 0;
    });
    revSection.hidden = state.shelf === "community";
    cSection.hidden = state.shelf === "reviewed" || state.kind === "skill";

    setCurrent(".kinds [data-kind]", "data-kind", state.kind, function (v) { return { kind: v }; });
    setCurrent(".sources [data-shelf]", "data-shelf", state.shelf, function (v) { return { shelf: v }; });
    setCurrent(".sort [data-sort]", "data-sort", state.sort, function (v) { return { sort: v }; });
    setCurrent(".tags [data-tag]", "data-tag", state.tag, function (v) { return { tag: v === state.tag ? "" : v }; });
    if (program) program.value = state.program;
    $$("[data-clear]").forEach(function (a) { a.href = location.pathname; });

    try { history[push ? "pushState" : "replaceState"](null, "", query()); } catch (e) {}
    // The language switch keeps the filters.
    $$(".lang a[data-lang]").forEach(function (a) { a.href = a.getAttribute("href").split("?")[0] + location.search; });
  }

  // ---------- controls ----------
  function on(sel, attr, key, toggle) {
    document.addEventListener("click", function (e) {
      var a = e.target.closest && e.target.closest(sel);
      if (!a || e.metaKey || e.ctrlKey || e.shiftKey || e.button > 0) return;
      e.preventDefault();
      var v = a.getAttribute(attr);
      state[key] = toggle && state[key] === v ? "" : v;
      apply(true);
    });
  }
  on(".kinds [data-kind]", "data-kind", "kind");
  on(".sources [data-shelf]", "data-shelf", "shelf");
  on(".sort [data-sort]", "data-sort", "sort");
  on(".tags [data-tag]", "data-tag", "tag", true);
  document.addEventListener("click", function (e) {
    var a = e.target.closest && e.target.closest("[data-clear]");
    if (!a) return;
    e.preventDefault();
    state = { q: "", kind: "all", program: "", tag: "", shelf: "all", sort: state.sort };
    q.value = "";
    apply(true);
    q.focus();
  });

  var timer;
  q.addEventListener("input", function () {
    clearTimeout(timer);
    timer = setTimeout(function () { state.q = q.value.slice(0, 200).trim(); apply(false); }, 120);
  });
  form.addEventListener("submit", function (e) { e.preventDefault(); state.q = q.value.slice(0, 200).trim(); apply(true); });
  if (program) program.addEventListener("change", function () { state.program = program.value; apply(true); });
  window.addEventListener("popstate", function () { readURL(); q.value = state.q; apply(false); });
  document.addEventListener("keydown", function (e) {
    var a = document.activeElement;
    if (e.key === "/" && a !== q && !/INPUT|TEXTAREA|SELECT/.test((a && a.tagName) || "")) { e.preventDefault(); q.focus(); }
  });

  document.addEventListener("click", function (e) {
    var b = e.target.closest && e.target.closest("[data-copy-id]");
    if (!b) return;
    var text = texts[b.getAttribute("data-copy-id")];
    if (text) E.copy(text, b);
  });

  readURL();
  apply(false);
})();

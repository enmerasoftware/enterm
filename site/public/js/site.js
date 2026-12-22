/* Enterm site: shared behaviour (strings, GitHub numbers, copy, reveal, menu, cookie choice). */
(function () {
  "use strict";
  var doc = document.documentElement;
  doc.classList.add("js");

  var REPO = "enmerasoftware/enterm";
  var LANG_KEY = "enterm-lang";
  var TR = window.ENTERM_TR || {};
  var listeners = [];

  function store(key, value) {
    try {
      if (value === undefined) return localStorage.getItem(key);
      localStorage.setItem(key, value);
    } catch (e) { return null; }
    return null;
  }

  // The server renders each page in its language (/… English, /tr/… Turkish); tr.js carries the Turkish strings
  // the scripts need. The EN/TR switch is a plain link to the other page; the choice is remembered for later use.
  var lang = doc.lang === "tr" ? "tr" : "en";

  window.Enterm = {
    lang: function () { return lang; },
    t: function (key, en) { return lang === "tr" && TR[key] != null ? TR[key] : en; },
    onLang: function (fn) { listeners.push(fn); },
    reduced: function () { return window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches; },
    toast: toast
  };

  document.addEventListener("click", function (e) {
    var link = e.target.closest && e.target.closest(".lang a[data-lang]");
    if (link) store(LANG_KEY, link.getAttribute("data-lang"));
  });

  // ---------- toast ----------
  var toastEl, toastTimer;
  function toast(text) {
    if (!toastEl) {
      toastEl = document.createElement("div");
      toastEl.className = "toast";
      toastEl.setAttribute("role", "status");
      toastEl.setAttribute("aria-live", "polite");
      document.body.appendChild(toastEl);
    }
    toastEl.textContent = text;
    toastEl.classList.add("show");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { toastEl.classList.remove("show"); }, 1800);
  }

  // ---------- copy ----------
  function copyText(text) {
    if (navigator.clipboard && window.isSecureContext) return navigator.clipboard.writeText(text);
    return new Promise(function (resolve, reject) {
      var ta = document.createElement("textarea");
      ta.value = text;
      ta.setAttribute("readonly", "");
      ta.style.position = "fixed"; ta.style.opacity = "0";
      document.body.appendChild(ta);
      ta.select();
      try { document.execCommand("copy") ? resolve() : reject(); } catch (err) { reject(err); }
      document.body.removeChild(ta);
    });
  }
  window.Enterm.copy = function (text, btn) {
    return copyText(text).then(function () {
      toast(window.Enterm.t("copied", "Copied"));
      if (btn) { btn.classList.add("done"); setTimeout(function () { btn.classList.remove("done"); }, 1500); }
    }, function () { toast(window.Enterm.t("copy_failed", "Could not copy; select the text instead")); });
  };
  document.addEventListener("click", function (e) {
    var btn = e.target.closest && e.target.closest("[data-copy], [data-copy-target]");
    if (!btn) return;
    var target = btn.getAttribute("data-copy-target");
    var node = target && document.getElementById(target);
    var text = node ? node.textContent : btn.getAttribute("data-copy");
    if (text != null) window.Enterm.copy(target ? text : text.replace(/\\n/g, "\n"), btn);
  });

  // ---------- cookie choice (Google Tag Manager is set up in layout.html; race pages have no gtag) ----------
  var CONSENT_KEY = "enterm-consent";
  function askConsent() {
    if (document.querySelector(".consent")) return;
    var t = window.Enterm.t;
    var box = document.createElement("section");
    box.className = "consent";
    box.setAttribute("aria-label", t("ck_label", "Cookie choice"));
    var p = document.createElement("p");
    p.textContent = t("ck_text", "May we use analytics cookies to count visits? No ads.") + " ";
    var more = document.createElement("a");
    more.href = lang === "tr" ? "/tr/privacy" : "/privacy";
    more.textContent = t("ft_privacy", "Privacy");
    p.appendChild(more);
    box.appendChild(p);
    [["no", t("ck_no", "Decline")], ["yes", t("ck_yes", "Allow")]].forEach(function (c) {
      var b = document.createElement("button");
      b.type = "button";
      b.className = "btn btn-small";
      b.textContent = c[1];
      b.addEventListener("click", function () {
        store(CONSENT_KEY, c[0]);
        window.gtag("consent", "update", { analytics_storage: c[0] === "yes" ? "granted" : "denied" });
        box.remove();
      });
      box.appendChild(b);
    });
    document.body.appendChild(box);
  }
  if (window.gtag) {
    if (!store(CONSENT_KEY)) askConsent();
    document.addEventListener("click", function (e) {
      if (e.target.closest && e.target.closest("[data-consent-open]")) askConsent();
    });
  }

  // ---------- header ----------
  var top = document.querySelector(".top");
  function onScroll() { if (top) top.classList.toggle("scrolled", window.scrollY > 8); }
  window.addEventListener("scroll", onScroll, { passive: true });
  onScroll();

  var menuBtn = document.querySelector(".menu-btn");
  var nav = document.getElementById("nav");
  if (menuBtn && nav) {
    var setMenu = function (open) {
      nav.classList.toggle("open", open);
      menuBtn.setAttribute("aria-expanded", open ? "true" : "false");
    };
    menuBtn.addEventListener("click", function () { setMenu(!nav.classList.contains("open")); });
    nav.addEventListener("click", function (e) { if (e.target.closest("a")) setMenu(false); });
    document.addEventListener("keydown", function (e) {
      if (e.key === "Escape" && nav.classList.contains("open")) { setMenu(false); menuBtn.focus(); }
    });
  }

  // ---------- reveal ----------
  var reveals = document.querySelectorAll(".reveal");
  if ("IntersectionObserver" in window && !window.Enterm.reduced()) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (en) {
        if (en.isIntersecting) { en.target.classList.add("in"); io.unobserve(en.target); }
      });
    }, { rootMargin: "0px 0px -8% 0px", threshold: 0.08 });
    for (var r = 0; r < reveals.length; r++) io.observe(reveals[r]);
  } else {
    for (var s = 0; s < reveals.length; s++) reveals[s].classList.add("in");
  }

  // ---------- GitHub numbers (cached, fail silently) ----------
  function cached(key, maxAgeMs, url) {
    var raw = store(key);
    if (raw) {
      try {
        var obj = JSON.parse(raw);
        if (obj && Date.now() - obj.at < maxAgeMs) return Promise.resolve(obj.data);
      } catch (e) {}
    }
    return fetch(url, { headers: { Accept: "application/vnd.github+json" } })
      .then(function (res) { if (!res.ok) throw new Error(res.status); return res.json(); })
      .then(function (data) { store(key, JSON.stringify({ at: Date.now(), data: data })); return data; });
  }

  function compact(n) {
    if (n >= 10000) return Math.round(n / 1000) + "k";
    if (n >= 1000) return (Math.round(n / 100) / 10).toString().replace(/\.0$/, "") + "k";
    return String(n);
  }

  cached("enterm-repo", 30 * 60 * 1000, "https://api.github.com/repos/" + REPO)
    .then(function (repo) {
      var n = repo && typeof repo.stargazers_count === "number" ? repo.stargazers_count : null;
      if (n == null || n < 10) return; // a tiny count says little; show it once it means something
      document.querySelectorAll(".star-count").forEach(function (el) {
        el.textContent = compact(n);
        el.setAttribute("title", n.toLocaleString());
      });
    })
    .catch(function () {});

  cached("enterm-release", 30 * 60 * 1000, "https://api.github.com/repos/" + REPO + "/releases/latest")
    .then(function (rel) {
      var tag = rel && typeof rel.tag_name === "string" ? rel.tag_name : "";
      if (!/^v?\d+(\.\d+){1,3}[\w.-]*$/.test(tag)) return;
      var v = tag.charAt(0) === "v" ? tag : "v" + tag;
      document.querySelectorAll(".version").forEach(function (el) { el.textContent = v; });
      var dmg = (rel.assets || []).filter(function (a) {
        return a && /\.dmg$/i.test(a.name || "") && /^https:\/\/github\.com\//.test(a.browser_download_url || "");
      })[0];
      if (dmg) document.querySelectorAll("[data-dmg]").forEach(function (a) { a.href = dmg.browser_download_url; });
    })
    .catch(function () {});
})();

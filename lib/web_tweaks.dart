/// Small changes the app makes to gokonek.com pages so they feel like an app, not a browser.
/// Nothing on the website changes for people using a normal browser.
class WebTweaks {
  /// Hidden inside the app because the app has its own bottom menu.
  static const hideCss = '''
.footer-bottom-bar,            /* gokonek.com (Sngine) mobile bottom bar */
.ga-bnav,                      /* GoAuto bottom bar */
.ag-mobile-dock,               /* AgarwoodHub bottom bar */
.gp-bnav, .gb-bnav,            /* GoProperty / GoBusiness bottom bars, if present */
header.ga > div:first-child,   /* GoAuto "gokonek.com home" strip */
.pwa_install_banner, #PWAInstallBanner, #gkapp-promo   /* "install the website" / "get the app" boxes: already in the app */
{ display: none !important; }
body { padding-bottom: 0 !important; -webkit-tap-highlight-color: transparent; }
.ga-foot { padding-bottom: 20px !important; }
''';

  /// A <style> added before the page is drawn (each id once per page).
  static String style(String id, String css) => '''
(function(){
  if (document.getElementById('$id')) return;
  var s = document.createElement('style'); s.id = '$id'; s.textContent = ${_jsString(css)};
  (document.head || document.documentElement).appendChild(s);
})();
''';
  static String _jsString(String v) => '"${v.replaceAll('\\', '\\\\').replaceAll('"', '\\"').replaceAll('\n', ' ')}"';

  /// Runs at the start of every page: adds the CSS before anything is drawn (no flash of the website menus).
  static const atStart = '''
(function(){
  window.__gkNative = 1; /* this app can hold calls itself, so they survive page changes */
  if (window.__gkStyle) return; window.__gkStyle = 1;
  var s = document.createElement('style'); s.id = 'gk-app-style'; s.textContent = `$hideCss`;
  (document.head || document.documentElement).appendChild(s);
})();
''';

  /// Runs when the page is ready: sends the member's own gokonek.com menu (profile, wallet, ...) to the app.
  static const atEnd = '''
(function(){
  try {
    var links = [];
    document.querySelectorAll('.footer-bottom-bar .dropdown-menu a[href]').forEach(function(a){
      var h = a.getAttribute('href') || '';
      var t = (a.textContent || '').replace(/\\s+/g, ' ').trim();
      if (!t || h === '#' || h.indexOf('javascript') === 0 || h.indexOf('signout') > -1) return;
      links.push({label: t.slice(0, 40), url: a.href});
    });
    var signedIn = !!document.querySelector('.footer-bottom-bar') || !!document.querySelector('[href*="/signout"]');
    var site = [], group = '', seen = {};
    var side = document.querySelector('.main-side-nav-card');
    if (side) side.querySelectorAll('li').forEach(function(li){
      var a = li.querySelector(':scope > a'), t = ((a || li).textContent || '').replace(/\\s+/g, ' ').trim();
      if (!a) { if (t && t.length < 30 && !li.querySelector('a')) group = t; return; }
      var h = a.getAttribute('href') || '';
      if (h.charAt(0) === '#') { if (li.querySelector('ul,.collapse')) group = t; return; }
      if (!t || !h || h.indexOf('javascript') === 0 || seen[a.href]) return;
      var up = li.parentElement && li.parentElement.closest('li'), g = up && up.querySelector(':scope > a');
      seen[a.href] = 1; site.push({label: t.slice(0, 40), url: a.href, group: g ? g.textContent.replace(/\\s+/g, ' ').trim() : group});
    });
    if (window.flutter_inappwebview) window.flutter_inappwebview.callHandler('gkMenu', {links: links, signedIn: signedIn, site: site});
  } catch (e) {}
  /* the page's Night Mode, so the app's bars match (and follow later switches) */
  try {
    var b = document.body, send = function(){
      if (window.flutter_inappwebview) window.flutter_inappwebview.callHandler('gkTheme', b.classList.contains('night-mode'));
    };
    send();
    if (!window.__gkThemeObs) { window.__gkThemeObs = new MutationObserver(send); window.__gkThemeObs.observe(b, {attributes: true, attributeFilter: ['class']}); }
  } catch (e) {}
  /* a window of the page (create post, ringing call...) is open: the app must not cover it with its own feed */
  try {
    var m = document.body, was = null, tell = function(){
      var on = m.classList.contains('modal-open') || !!document.querySelector('.modal.show');
      if (on !== was && window.flutter_inappwebview) { was = on; window.flutter_inappwebview.callHandler('gkModal', on); }
    };
    tell();
    if (!window.__gkModalObs) { window.__gkModalObs = new MutationObserver(tell); window.__gkModalObs.observe(m, {attributes: true, attributeFilter: ['class']}); }
  } catch (e) {}
  try {
/* Reels: next / previous by swipe, mouse wheel, drag or arrow keys (backs up the website's own swipe) */
(function () {
  if (!/^\\/reels/.test(location.pathname) || window.__gkReels) return; window.__gkReels = 1;
  /* the website puts an empty <script> between reels, which stops its own next/previous from finding the next reel */
  function clean() { document.querySelectorAll('.reels-wrapper > script').forEach(function (s) { s.remove(); }); }
  clean();
  var w = document.querySelector('.reels-wrapper');
  if (w && window.MutationObserver) new MutationObserver(clean).observe(w, {childList: true});
  function cur() { return document.querySelector('.reel-container:not(.hidden)'); }
  var busy = 0;
  function move(dir) {
    var c = cur(); if (!c || busy || !window.jQuery) return;
    if (dir > 0 && typeof window.next_reel === 'function') window.next_reel(jQuery(c));
    if (dir < 0 && typeof window.prev_reel === 'function') window.prev_reel(jQuery(c));
    busy = 1; setTimeout(function () { busy = 0; }, 650);
  }
  window.addEventListener('wheel', function (e) { if (Math.abs(e.deltaY) > 25) move(e.deltaY > 0 ? 1 : -1); }, {passive: true});
  window.addEventListener('keydown', function (e) { if (e.key === 'ArrowDown' || e.key === 'PageDown') move(1); if (e.key === 'ArrowUp' || e.key === 'PageUp') move(-1); });
  var y0 = null, t0 = 0, before = null;
  function start(y) { y0 = y; t0 = Date.now(); before = cur(); }
  function end(y) {
    if (y0 === null) return; var dy = y0 - y, dt = Date.now() - t0; y0 = null;
    if (Math.abs(dy) < 50 || dt > 900) return;
    var was = before;
    setTimeout(function () { if (cur() === was) move(dy > 0 ? 1 : -1); }, 380); /* only if the website did not move already */
  }
  document.addEventListener('touchstart', function (e) { if (e.touches.length === 1) start(e.touches[0].clientY); }, {passive: true});
  document.addEventListener('touchend', function (e) { if (e.changedTouches.length) end(e.changedTouches[0].clientY); }, {passive: true});
  document.addEventListener('mousedown', function (e) { if (e.target.closest('.reel-video-wrapper')) start(e.clientY); });
  document.addEventListener('mouseup', function (e) { end(e.clientY); });
})();
  } catch (e) {}
  /* who is signed in, for push notifications (same cookies as the page) */
  try {
    if (/(^|\\.)gokonek\\.com\$/.test(location.hostname) && !window.__gkMe) {
      window.__gkMe = 1;
      fetch('/gkapp/app.php?me=1', {credentials: 'same-origin'}).then(function(r){ return r.json(); }).then(function(j){
        if (window.flutter_inappwebview) window.flutter_inappwebview.callHandler('gkUser', j);
      }).catch(function(){});
    }
  } catch (e) {}
})();
''';

  /// Opens one of gokonek.com's own "create" windows (post, story, product...) that the website menu would open.
  static String openModal(String dataUrl) => '''
(function(u){
  /* while a video uploads, the page you see is inside a frame */
  var f = document.querySelector('.lq-upload-browse:not([hidden]) iframe'), d = (f && f.contentDocument) || document;
  var e = d.querySelector('.footer-bottom-bar [data-url="' + u + '"]') || d.querySelector('[data-url="' + u + '"]');
  if (e) { e.click(); return true; }
  return false;
})(${_q(dataUrl)});
''';

  /// Calls gokonek.com's gkShare (gkapp/site.js): shared pictures go into the site's own post window.
  static String share(String call) => '''
(function(){
  var f = document.querySelector('.lq-upload-browse:not([hidden]) iframe'), w = (f && f.contentWindow) || window;
  return !!(w.gkShare && w.gkShare.$call);
})();
''';

  /// While a My Day, reel or video is uploading, gokonek.com opens the next page on top so the upload is not cut.
  static String openDuringUpload(String url) => '''
(function(u){
  try { var l = window.LumaqodeDirectUploads; return !!(l && l.open && l.active() && l.open(u)); } catch (e) { return false; }
})(${_q(url)});
''';

  /// Is a My Day, reel or video still uploading?
  static const uploading = '''
(function(){
  try { var l = window.LumaqodeDirectUploads; return !!(l && l.active && l.active()); } catch (e) { return false; }
})();
''';

  /// Pull to refresh during an upload: refresh only the page on top.
  static const reloadDuringUpload = '''
(function(){
  try { var l = window.LumaqodeDirectUploads; return !!(l && l.reload && l.active() && l.reload()); } catch (e) { return false; }
})();
''';

  /// Uses gokonek.com's own Night Mode switch (it saves the choice); falls back to this page only.
  static String toggleNight(bool on) => '''
(function(on){
  var b = document.body; if (!b) return;
  if (b.classList.contains('night-mode') === on) return;
  var e = document.querySelector('.js_theme-mode');
  if (e) { e.click(); return; }
  b.classList.toggle('night-mode', on);
})($on);
''';

  static String _q(String s) => "'${s.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'";
}

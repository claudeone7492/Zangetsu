/// The page a phone opens to change this device's settings.
///
/// One string, served as-is: no build step, no asset loading, no framework. It
/// has to work in whatever browser a phone has, so it is plain HTML, CSS and
/// `fetch`, and every value it draws comes from `/api/state` rather than being
/// baked in here. The code lives in `localStorage` after the first success, so
/// reloading the page does not ask again.
String phoneLinkPage(String deviceName) => '''
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#0b0b0d">
<title>${_escape(deviceName)} — edit your settings</title>
<style>
  :root { color-scheme: dark; --accent: #ff4d57; --bg: #0b0b0d; --card: #17171a;
          --line: #26262b; --ink: #f4f4f5; --dim: #9b9ba3; }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  body { margin: 0; background: var(--bg); color: var(--ink);
         font: 16px/1.45 -apple-system, system-ui, "Segoe UI", Roboto, sans-serif; }
  header { padding: 20px 18px 8px; }
  h1 { margin: 0; font-size: 20px; letter-spacing: -0.01em; }
  .sub { color: var(--dim); font-size: 13px; margin-top: 4px; }
  .wrap { padding: 8px 12px 40px; }
  .card { background: var(--card); border: 1px solid var(--line); border-radius: 14px;
          margin: 10px 0; overflow: hidden; }
  .row { display: flex; align-items: center; gap: 12px; padding: 14px 16px;
         border-bottom: 1px solid var(--line); }
  .row:last-child { border-bottom: 0; }
  .row .name { flex: 1; min-width: 0; }
  .row .name small { display: block; color: var(--dim); font-size: 12px; }
  select, input[type=number] { background: #101013; color: var(--ink);
      border: 1px solid var(--line); border-radius: 9px; padding: 8px 10px; font: inherit; }
  input[type=range] { width: 132px; accent-color: var(--accent); }
  .switch { position: relative; width: 50px; height: 30px; flex: none; }
  .switch input { opacity: 0; width: 100%; height: 100%; margin: 0; }
  .track { position: absolute; inset: 0; background: #34343a; border-radius: 999px;
           pointer-events: none; transition: background .15s; }
  .track::after { content: ""; position: absolute; top: 3px; left: 3px; width: 24px;
                  height: 24px; border-radius: 50%; background: #fff; transition: transform .15s; }
  .switch input:checked + .track { background: var(--accent); }
  .switch input:checked + .track::after { transform: translateX(20px); }
  .code { display: flex; flex-direction: column; gap: 12px; padding: 20px 16px; }
  .code input { font-size: 30px; letter-spacing: 12px; text-align: center;
                background: #101013; color: var(--ink); border: 1px solid var(--line);
                border-radius: 12px; padding: 14px; width: 100%; }
  button { background: var(--accent); color: #16070a; border: 0; border-radius: 12px;
           padding: 14px; font: inherit; font-weight: 700; }
  button:disabled { opacity: .5; }
  .say { margin: 12px 4px; color: var(--dim); font-size: 13px; min-height: 18px; }
  .say.bad { color: var(--accent); }
  .hide { display: none; }
</style>
</head>
<body>
<header>
  <h1 id="title">${_escape(deviceName)}</h1>
  <div class="sub" id="sub">Change this device's settings from your phone.</div>
</header>
<div class="wrap">
  <div class="card code" id="gate">
    <div class="sub">Type the code shown on the TV.</div>
    <input id="code" inputmode="numeric" autocomplete="one-time-code" maxlength="6" placeholder="000000">
    <button id="go">Connect</button>
  </div>
  <div id="panel" class="hide"></div>
  <div class="say" id="say"></div>
</div>
<script>
(function () {
  var code = localStorage.getItem('phoneLinkCode') || '';
  var gate = document.getElementById('gate');
  var panel = document.getElementById('panel');
  var sayEl = document.getElementById('say');
  var input = document.getElementById('code');
  var busy = false;

  function say(text, bad) {
    sayEl.textContent = text || '';
    sayEl.className = 'say' + (bad ? ' bad' : '');
  }

  function api(path, body) {
    var init = { headers: { 'x-link-code': code } };
    if (body !== undefined) {
      init.method = 'POST';
      init.headers['content-type'] = 'application/json';
      init.body = JSON.stringify(body);
    }
    return fetch(path, init).then(function (r) {
      return r.json().then(function (j) {
        if (!r.ok) { throw new Error((j && j.error) || ('HTTP ' + r.status)); }
        return j;
      });
    });
  }

  function num(v) { var n = parseFloat(v); return isFinite(n) ? n : 0; }

  function draw(list, lastChange) {
    panel.textContent = '';
    var card = document.createElement('div');
    card.className = 'card';
    list.forEach(function (s) {
      var row = document.createElement('div');
      row.className = 'row';
      var name = document.createElement('div');
      name.className = 'name';
      name.textContent = s.label;
      row.appendChild(name);

      if (s.kind === 'toggle') {
        var sw = document.createElement('label');
        sw.className = 'switch';
        var cb = document.createElement('input');
        cb.type = 'checkbox';
        cb.checked = s.value === 'true';
        cb.addEventListener('change', function () { set(s.id, cb.checked ? 'true' : 'false'); });
        sw.appendChild(cb);
        sw.appendChild(document.createElement('span')).className = 'track';
        row.appendChild(sw);
      } else if (s.kind === 'number') {
        var r = document.createElement('input');
        r.type = 'range';
        r.min = s.min === undefined ? 0 : s.min;
        r.max = s.max === undefined ? 100 : s.max;
        r.step = s.step === undefined ? 0.05 : s.step;
        r.value = num(s.value);
        var out = document.createElement('small');
        out.textContent = s.value;
        name.appendChild(out);
        r.addEventListener('input', function () { out.textContent = r.value; });
        r.addEventListener('change', function () { set(s.id, r.value); });
        row.appendChild(r);
      } else {
        var sel = document.createElement('select');
        (s.choices || []).forEach(function (c) {
          var o = document.createElement('option');
          o.value = c;
          o.textContent = c;
          if (c === s.value) o.selected = true;
          sel.appendChild(o);
        });
        sel.addEventListener('change', function () { set(s.id, sel.value); });
        row.appendChild(sel);
      }
      card.appendChild(row);
    });
    panel.appendChild(card);
    panel.classList.remove('hide');
    gate.classList.add('hide');
    if (lastChange) say('Last change — ' + lastChange);
  }

  function set(id, value) {
    if (busy) return;
    busy = true;
    api('/api/set', { id: id, value: String(value) })
      .then(function (res) {
        say('Last change — ' + res.lastChange);
        return refresh();
      })
      .catch(function (e) { say(e.message, true); })
      .then(function () { busy = false; });
  }

  function refresh() {
    return api('/api/state').then(function (state) {
      draw(state.settings, state.lastChange);
      localStorage.setItem('phoneLinkCode', code);
      return state;
    });
  }

  document.getElementById('go').addEventListener('click', function () {
    code = (input.value || '').replace(/[^0-9]/g, '');
    if (code.length !== 6) { say('The code is six digits.', true); return; }
    refresh().then(function () { say(''); })
      .catch(function (e) { localStorage.removeItem('phoneLinkCode'); say(e.message, true); });
  });

  input.addEventListener('keydown', function (e) {
    if (e.key === 'Enter') document.getElementById('go').click();
  });

  if (code) {
    refresh().catch(function () {
      localStorage.removeItem('phoneLinkCode');
      code = '';
      gate.classList.remove('hide');
    });
  }

  setInterval(function () {
    if (!code || busy || document.hidden) return;
    api('/api/state').then(function (state) {
      if (!document.activeElement || document.activeElement.tagName === 'BODY') {
        draw(state.settings, state.lastChange);
      }
    }).catch(function () {});
  }, 2500);
})();
</script>
</body>
</html>
''';

/// Text inside HTML, safe to interpolate.
String _escape(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

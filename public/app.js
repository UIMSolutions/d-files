const $ = id => document.getElementById(id);
const query = values => new URLSearchParams(values);
const element = (tag, text = '', click) => {
  const e = document.createElement(tag);
  e.textContent = text;
  if (click) e.onclick = click;
  return e;
};
const button = (text, label, click) => {
  const b = element('button', text, click);
  b.className = 'btn btn-sm';
  b.title = label;
  b.setAttribute('aria-label', label);
  return b;
};

/* Languages: one file each, loaded when needed. Missing texts fall back to English. */
let languages, english, texts;
const t = key => texts[key] ?? english[key] ?? key;
const load = async name => (await fetch(`/i18n/${name}.json`)).json();
const locale = () => $('lang').value === 'cnr' ? 'sr-Latn-ME' : $('lang').value;

function preferredLanguage() {
  let saved = null;
  try { saved = localStorage.getItem('language') } catch { /* storage may be blocked */ }
  for (const wanted of [saved, ...navigator.languages]) {
    if (!wanted) continue;
    const code = wanted.toLowerCase(), short = code.split('-')[0];
    if (short === 'nb' || short === 'nn') return 'no';
    if (/^sr\b.*-me$/.test(code)) return 'cnr';
    if (languages[short]) return short;
  }
  return 'en';
}

async function translate() {
  const code = $('lang').value;
  texts = code === 'en' ? english : await load(code);
  document.documentElement.lang = locale();
  for (const e of document.querySelectorAll('[data-text]')) e.textContent = t(e.dataset.text);
  for (const e of document.querySelectorAll('[data-placeholder]')) {
    e.placeholder = t(e.dataset.placeholder) + (e.dataset.suffix ?? '');
    e.setAttribute('aria-label', e.placeholder);
  }
  for (const e of document.querySelectorAll('[data-label]')) {
    e.title = t(e.dataset.label);
    e.setAttribute('aria-label', e.title);
  }
}

const bytes = n => {
  const units = ['byte', 'kilobyte', 'megabyte', 'gigabyte', 'terabyte'];
  let i = 0;
  while (n >= 1024 && i < units.length - 1) { n /= 1024; i++ }
  return new Intl.NumberFormat(locale(), { style: 'unit', unit: units[i], maximumFractionDigits: i ? 1 : 0 }).format(n);
};
const days = iso => new Intl.NumberFormat(locale(), { style: 'unit', unit: 'day' })
  .format(Math.max(0, Math.floor((Date.now() - new Date(iso)) / 86400000)));
const date = value => new Date(value).toLocaleString(locale());

/* API */
let me = null;

function showError(text) {
  const dialog = document.querySelector('dialog[open] .dialog-message');
  const box = dialog ?? $('message');
  box.textContent = text;
  box.hidden = !text;
  if (text && !dialog) box.scrollIntoView({ block: 'nearest' });
}

/// Returns the response. On errors it shows a message and throws, which ends the action.
async function api(path, { method = 'GET', json, body, quiet } = {}) {
  const headers = { 'X-Requested-With': 'd-files' };
  if (json) { headers['Content-Type'] = 'application/json'; body = JSON.stringify(json) }
  if (!quiet) showError('');
  let key = 'internal';
  try {
    const r = await fetch('/api/v1/' + path, { method, headers, body });
    if (r.ok) return r;
    key = (await r.json()).error;
  } catch { /* no connection or no JSON: keep the general message */ }
  if (key === 'session' && me) showLogin();
  if (!quiet) showError(t('err.' + key));
  const error = new Error(key);
  error.shown = true;
  throw error;
}
addEventListener('unhandledrejection', e => { if (e.reason?.shown) e.preventDefault() });
const get = async path => (await api(path)).json();

/* Paths */
const base = p => p.split('/').pop();
const parentOf = p => p.split('/').slice(0, -1).join('/');
const join = (dir, name) => dir ? dir + '/' + name : name;
const copyName = p => p.replace(/(\.[^./]*)?$/, '-copy$1');

/* Browsing */
let cwd = '', selected = null;
const opened = new Set(), marked = new Set();

async function refresh() {
  $('cwd').textContent = '/' + cwd;
  $('truncated').hidden = true;
  await Promise.all([fillTree($('tree'), ''), get('files?' + query({ path: cwd })).then(showList)]);
}

async function open(entry) {
  if (entry.dir) { cwd = entry.path; await refresh() }
  else if (mayLeave()) await showFile(entry.path);
  else return;
  await showDetails(entry.path);
}

function showList(entries) {
  marked.clear();
  $('all').checked = false;
  showMarked();
  $('list').replaceChildren(...entries.map(entry => {
    const row = element('tr'), name = element('td'), actions = element('td');
    const link = element('a', (entry.dir ? '📁 ' : '📄 ') + entry.path, e => { e.preventDefault(); open(entry) });
    link.href = '#';
    const box = element('input');
    box.type = 'checkbox';
    box.className = 'form-check-input me-2';
    box.setAttribute('aria-label', entry.path);
    box.onchange = () => { box.checked ? marked.add(entry.path) : marked.delete(entry.path); showMarked() };
    name.append(box, link);
    actions.className = 'text-end text-nowrap';
    actions.append(
      button('⧉', t('copy'), async () => {
        const to = prompt(t('copy'), copyName(entry.path));
        if (to) { await api('files/transfer', { method: 'POST', json: { from: entry.path, to } }); refresh() }
      }), ' ',
      button('✕', t('delete'), () => bulkDelete([entry.path])));
    row.append(name, element('td', entry.dir ? '' : bytes(entry.size)), element('td', days(entry.modified)), actions);
    dragFrom(row, entry.path);
    if (entry.dir) dropOn(row, () => entry.path);
    return row;
  }));
}

async function fillTree(box, dir) {
  const entries = await get('files?' + query({ path: dir }));
  box.replaceChildren(...entries.map(entry => {
    const label = element('span', (entry.dir ? '📁 ' : '📄 ') + base(entry.path), e => { e.preventDefault(); open(entry) });
    dragFrom(label, entry.path);
    if (!entry.dir) { const line = element('div'); line.append(label); return line }
    dropOn(label, () => entry.path);
    const node = element('details'), summary = element('summary'), children = element('div');
    summary.append(label);
    node.append(summary, children);
    node.ontoggle = () => {
      if (!node.open) { opened.delete(entry.path); return }
      opened.add(entry.path);
      fillTree(children, entry.path);
    };
    node.open = opened.has(entry.path);
    return node;
  }));
}

async function showDetails(path) {
  selected = path;
  const d = await get('files/info?' + query({ path }));
  const rows = [['name', d.name || '/'], ['type', d.type], ['size', d.dir ? '' : bytes(d.size)],
    ['modified', date(d.modified)], ['items', d.items < 0 ? '' : d.items], ['permissions', d.permissions]];
  $('details').replaceChildren(...rows.filter(r => r[1] !== '')
    .flatMap(([key, value]) => [element('dt', t(key)), element('dd', value)]));
  $('download').hidden = d.dir;
  $('download').href = '/api/v1/files/content?' + query({ path });
}

/* Viewing and editing */
let dirty = false, doc = null, comic = null;
const isText = p => /\.(txt|log|csv|json|ya?ml|sdl|puml|plantuml|xml|ini|toml|d|md|html?)$/i.test(p);
const hasPreview = p => /\.(md|html?|puml|plantuml)$/i.test(p);
const mayLeave = () => !dirty || confirm(t('unsaved'));

function closeViews() {
  $('preview').src = 'about:blank';
  $('preview').hidden = $('editor').hidden = $('comic').hidden = true;
  dirty = false;
  doc = comic = null;
}
function forget() {
  closeViews();
  selected = null;
  $('details').replaceChildren();
  $('download').hidden = true;
}
function preview(path) {
  $('preview').hidden = false;
  $('preview').src = '/api/v1/files/preview?' + query({ path, t: Date.now() });
}
/// Previews are sandboxed and cannot be read here. Only an error of the API can.
$('preview').onload = () => {
  const content = $('preview').contentDocument;
  if (content?.contentType !== 'application/json') return;
  $('preview').hidden = true;
  let key = 'internal';
  try { key = JSON.parse(content.body.textContent).error } catch { /* keep the general message */ }
  showError(t('err.' + key));
};
async function showFile(path) {
  closeViews();
  if (/\.cb[rz]$/i.test(path)) return openComic(path, 0);
  if (isText(path)) {
    const d = await get('files/text?' + query({ path }));
    doc = { path, version: d.version };
    $('source').value = d.content;
    $('editor-name').textContent = path;
    $('editor').hidden = false;
    if (!hasPreview(path)) return;
  }
  preview(path);
}
async function saveText() {
  const sent = $('source').value;
  const r = await api('files/text', { method: 'PUT', json: { ...doc, content: sent } });
  doc.version = (await r.json()).version;
  dirty = $('source').value !== sent; // typed while saving
  if (hasPreview(doc.path)) preview(doc.path);
}
async function openComic(path, page) {
  comic = { path, page, names: await get('comics/pages?' + query({ path })) };
  $('comic').hidden = false;
  turn(0);
}
function turn(step) {
  const last = comic.names.length - 1;
  comic.page = Math.max(0, Math.min(last, comic.page + step));
  $('page-number').textContent = (last < 0 ? 0 : comic.page + 1) + ' / ' + (last + 1);
  if (last < 0) $('page').removeAttribute('src');
  else $('page').src = '/api/v1/comics/page?' + query({ path: comic.path, name: comic.names[comic.page], t: Date.now() });
}
async function deletePage() {
  const { path, names, page } = comic, name = names[page];
  if (!name || !confirm(t('delete') + ': ' + name + '?')) return;
  const r = await api('comics/page?' + query({ path, name }), { method: 'DELETE' });
  const changed = (await r.json()).path;
  await refresh();
  openComic(changed, page);
}

/* Creating, copying, moving, deleting */
async function create(dir) {
  const name = prompt(t(dir ? 'newFolder' : 'newFile'));
  if (!name) return;
  await api('files', { method: 'POST', json: { path: join(cwd, name), dir } });
  refresh();
}
function showMarked() {
  for (const b of document.querySelectorAll('[data-bulk]')) b.disabled = !marked.size;
  $('count').textContent = marked.size || '';
}
/// Runs an action for each path and reports all failures together.
async function batch(paths, action) {
  if (!mayLeave()) return;
  const failed = [];
  // What is inside a selected folder goes along with it
  for (const p of paths.filter(p => !paths.some(o => p.startsWith(o + '/'))))
    try { await action(p) } catch (e) { failed.push(p + ': ' + t('err.' + e.message)) }
  forget();
  await refresh();
  if (failed.length) showError(failed.join(' · '));
}
const transfer = (paths, dir, move) => batch(paths, async from => {
  let to = join(dir, base(from));
  if (to === from) { if (move) return; to = copyName(from) }
  await api('files/transfer', { method: 'POST', json: { from, to, move }, quiet: true });
});
function bulkDelete(paths) {
  const shown = paths.slice(0, 15).join('\n') + (paths.length > 15 ? '\n…' : '');
  if (confirm(`${t('delete')} (${paths.length}):\n${shown}`))
    batch(paths, p => api('files?' + query({ path: p }), { method: 'DELETE', quiet: true }));
}
function bulk(action) {
  const paths = [...marked];
  if (!paths.length) return;
  if (action === 'delete') return bulkDelete(paths);
  const dir = prompt(t(action) + ' → /', cwd);
  if (dir !== null) transfer(paths, dir.replace(/^\/+|\/+$/g, ''), action === 'move');
}
function dragFrom(e, path) {
  e.draggable = true;
  e.ondragstart = v => {
    v.stopPropagation();
    v.dataTransfer.setData('text/x-path', JSON.stringify(marked.has(path) ? [...marked] : [path]));
  };
}
function dropOn(e, dir) {
  e.ondragover = v => v.preventDefault();
  e.ondrop = v => {
    v.preventDefault();
    v.stopPropagation();
    const paths = v.dataTransfer.getData('text/x-path');
    if (paths) transfer(JSON.parse(paths), dir(), true);
    else if (v.dataTransfer.files.length) upload([...v.dataTransfer.files], dir());
  };
}
async function upload(files, dir) {
  const failed = [];
  $('progress').hidden = false;
  for (const [i, file] of files.entries()) {
    $('progress').value = i / files.length;
    try { await api('files/content?' + query({ path: join(dir, file.name) }), { method: 'PUT', body: file, quiet: true }) }
    catch (e) { failed.push(file.name + ': ' + t('err.' + e.message)) }
  }
  $('progress').hidden = true;
  await refresh();
  if (failed.length) showError(failed.join(' · '));
}

/* Users */
async function showUsers() {
  const users = await get('users');
  $('user-list').replaceChildren(...users.map(u => {
    const row = element('tr'), actions = element('td');
    const change = async json => { await api('users/' + u.name, { method: 'PATCH', json }); showUsers() };
    if (u.editable) {
      const role = element('select');
      role.className = 'form-select form-select-sm d-inline-block w-auto';
      role.setAttribute('aria-label', t('role'));
      for (const r of ['user', 'admin']) role.add(new Option(t(r), r, false, r === u.role));
      role.onchange = () => change({ role: role.value });
      const label = element('label'), disabled = element('input');
      label.className = 'form-check form-check-inline m-0';
      disabled.type = 'checkbox';
      disabled.className = 'form-check-input';
      disabled.checked = u.disabled;
      disabled.onchange = () => change({ disabled: disabled.checked });
      label.append(disabled, ' ' + t('disabled'));
      const password = element('form'), input = element('input');
      password.className = 'd-inline-flex gap-1';
      input.type = 'password';
      input.minLength = 12;
      input.required = true;
      input.autocomplete = 'new-password';
      input.placeholder = t('newPassword');
      input.className = 'form-control form-control-sm';
      password.append(input, button('✓', t('save')));
      password.onsubmit = e => { e.preventDefault(); change({ password: input.value }) };
      actions.className = 'd-flex flex-wrap gap-2 align-items-center';
      actions.append(role, label, password, button('✕', t('delete'), async () => {
        if (!confirm(t('delete') + ': ' + u.name + '?')) return;
        await api('users/' + u.name, { method: 'DELETE' });
        showUsers();
      }));
    } else actions.textContent = u.role;
    row.append(element('td', u.tenant), element('td', u.name), actions);
    return row;
  }));
}

/* Own account */
async function showTokens() {
  const tokens = await get('tokens');
  $('token-list').replaceChildren(...tokens.map(k => {
    const row = element('tr'), actions = element('td');
    actions.append(button('✕', t('delete'), async () => {
      if (!confirm(t('delete') + ': ' + k.label + '?')) return;
      await api('tokens/' + k.id, { method: 'DELETE' });
      showTokens();
    }));
    row.append(element('td', k.label), element('td', k.readOnly ? t('readOnly') : ''),
      element('td', t('expires') + ' ' + new Date(k.expires * 1000).toLocaleDateString(locale())), actions);
    return row;
  }));
}

/* Start */
function showLogin() {
  me = null;
  for (const d of document.querySelectorAll('dialog[open]')) d.close();
  $('app').hidden = true;
  for (const id of ['logout', 'open-account', 'open-users']) $(id).hidden = true;
  $('login').hidden = false;
}
async function start() {
  try { me = await (await api('me', { quiet: true })).json() } catch { showLogin(); return }
  const server = me.mode === 'server';
  $('login').hidden = true;
  $('app').hidden = false;
  $('logout').hidden = $('open-account').hidden = !server;
  $('open-users').hidden = !server || me.role === 'user';
  $('user-add').elements.tenant.hidden = me.role !== 'root';
  $('user-add').elements.tenant.required = me.role === 'root';
  $('about').textContent = `– ${me.name}` + (server ? ` (${me.tenant})` : '');
  await refresh();
}

function onSubmit(id, action) {
  $(id).onsubmit = async e => {
    e.preventDefault();
    const send = e.submitter;
    if (send) send.disabled = true;
    try { await action(Object.fromEntries(new FormData(e.target)), e.target) }
    finally { if (send) send.disabled = false }
  };
}
onSubmit('login', async (json, form) => {
  await api('session', { method: 'POST', json });
  form.reset();
  cwd = '';
  opened.clear();
  forget();
  await start();
});
onSubmit('search', async values => {
  if (!mayLeave()) return;
  const r = await get('files/search?' + query({ ...values, path: cwd }));
  showList(r.entries);
  $('truncated').hidden = !r.truncated;
});
onSubmit('user-add', async (json, form) => { await api('users', { method: 'POST', json }); form.reset(); await showUsers() });
onSubmit('password-change', async (json, form) => {
  $('password-saved').hidden = true;
  await api('me/password', { method: 'PUT', json });
  form.reset();
  $('password-saved').hidden = false;
});
onSubmit('token-add', async (values, form) => {
  const days = Math.ceil((new Date(values.until + 'T23:59:59') - Date.now()) / 86400000);
  const r = await api('tokens', { method: 'POST', json: { label: values.label, days, readOnly: !!values.readOnly } });
  $('token-value').textContent = (await r.json()).token;
  $('token-new').hidden = false;
  form.elements.label.value = '';
  await showTokens();
});

$('logout').onclick = async () => { if (mayLeave()) { await api('session', { method: 'DELETE' }); showLogin(); forget() } };
$('open-help').onclick = () => $('help').showModal();
$('open-users').onclick = async () => { await showUsers(); $('users').showModal() };
$('open-account').onclick = async () => {
  $('token-new').hidden = $('password-saved').hidden = true;
  const until = $('token-add').elements.until, day = n => new Date(Date.now() + n * 86400000).toISOString().slice(0, 10);
  [until.min, until.max, until.value] = [day(1), day(365), day(90)];
  await showTokens();
  $('account').showModal();
};
for (const d of document.querySelectorAll('dialog')) d.onclose = () => {
  showError('');
  $('token-value').textContent = '';
  for (const m of document.querySelectorAll('.dialog-message')) m.hidden = true;
};
$('home').onclick = async () => { cwd = ''; await refresh(); showDetails('') };
$('up').onclick = () => { cwd = parentOf(cwd); refresh() };
$('new-folder').onclick = () => create(true);
$('new-file').onclick = () => create(false);
$('file').onchange = async e => { await upload([...e.target.files], cwd); e.target.value = '' };
$('all').onchange = e => $('list').querySelectorAll('input').forEach(b => { if (b.checked !== e.target.checked) b.click() });
$('source').oninput = () => { dirty = true };
$('save').onclick = saveText;
$('page-back').onclick = () => turn(-1);
$('page-on').onclick = () => turn(1);
$('page-delete').onclick = deletePage;
for (const b of document.querySelectorAll('[data-bulk]')) b.onclick = () => bulk(b.dataset.bulk);
dropOn($('up'), () => parentOf(cwd));
dropOn($('home'), () => '');
dropOn($('list'), () => cwd);
addEventListener('beforeunload', e => { if (dirty) e.preventDefault() });

[languages, english] = await Promise.all([load('languages'), load('en')]);
for (const [code, name] of Object.entries(languages)) $('lang').add(new Option(name, code));
$('lang').value = preferredLanguage();
$('lang').onchange = async () => {
  try { localStorage.setItem('language', $('lang').value) } catch { /* storage may be blocked */ }
  await translate();
  if (me) { await refresh(); if (selected !== null) showDetails(selected) }
};
await translate();
await start();

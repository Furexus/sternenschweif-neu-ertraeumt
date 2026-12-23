import { $t } from './i18n.js';
// Gemeinsame Dienste aller Arbeitsbereiche: Server, Meldungen, Dialoge, Reiter.

export const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const $ = s => document.querySelector(s);

export async function api(method, url, body) {
  const r = await fetch(url, { method, headers: body ? { 'Content-Type': 'application/json' } : {}, body: body ? JSON.stringify(body) : undefined });
  const data = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(data.error || r.statusText);
  return data;
}

export function toast(msg, kind = '') {
  const t = $('#toast');
  t.textContent = msg;
  t.className = 'show ' + kind;
  clearTimeout(toast.h);
  toast.h = setTimeout(() => { t.className = ''; }, 2600);
}

// Dialog mit Eingabefeldern; liefert die Werte oder null bei Abbruch.
export function modal(title, fields, okLabel = 'OK') {
  return new Promise(resolve => {
    const d = $('#modal');
    const form = document.createElement('form');
    form.method = 'dialog';
    form.innerHTML = `<h3>${esc(title)}</h3>`;
    const inputs = {};
    for (const f of fields) {
      if (f.text) {
        const p = document.createElement('p');
        p.textContent = f.text;
        form.append(p);
        continue;
      }
      const lab = document.createElement('label');
      lab.className = 'row';
      lab.innerHTML = `<span class="lbl">${esc(f.label)}</span>`;
      let inp;
      if (f.options) {
        inp = document.createElement('select');
        for (const [v, l] of f.options) inp.append(new Option(l, v, false, v === f.value));
      } else {
        inp = document.createElement('input');
        inp.type = 'text';
        inp.value = f.value || '';
        inp.placeholder = f.placeholder || '';
      }
      inputs[f.key] = inp;
      lab.append(inp);
      form.append(lab);
    }
    const bar = document.createElement('div');
    bar.className = 'modalbar';
    bar.innerHTML = $t('<button value="cancel" formnovalidate>Abbrechen</button><button value="ok" class="primary">{0}</button>', esc(okLabel));
    form.append(bar);
    d.replaceChildren(form);
    let done = false;
    const finish = ok => {
      if (done) return;
      done = true;
      if (d.open) d.close();
      resolve(ok ? Object.fromEntries(Object.entries(inputs).map(([k, i]) => [k, i.value.trim()])) : null);
    };
    form.addEventListener('submit', e => { e.preventDefault(); finish(e.submitter?.value === 'ok'); });
    d.oncancel = e => { e.preventDefault(); finish(false); };
    d.showModal();
    Object.values(inputs)[0]?.focus();
  });
}

export const confirmBox = async (title, text, ok = 'Ja') => (await modal(title, [{ text }], ok)) !== null;

// Reiter-Verwaltung
export const shell = {
  active: 'events',
  dirty: {},          // Arbeitsbereich -> () => bool
  onShow: {},         // Arbeitsbereich -> Funktion beim Einblenden
  isTyping: () => /INPUT|TEXTAREA|SELECT/.test(document.activeElement?.tagName),
};

export function showWorkspace(name) {
  shell.active = name;
  document.querySelectorAll('.ws').forEach(w => w.classList.toggle('hidden', w.id !== 'ws-' + name));
  document.querySelectorAll('#tabs button').forEach(b => b.classList.toggle('active', b.dataset.ws === name));
  shell.onShow[name]?.();
}

// Einfacher Undo-Stapel über JSON-Schnappschüsse
export class History {
  constructor(get, set, limit = 150) { this.get = get; this.set = set; this.limit = limit; this.undo = []; this.redo = []; }
  snapshot() {
    const s = JSON.stringify(this.get());
    if (this.undo[this.undo.length - 1] === s) return;
    this.undo.push(s);
    if (this.undo.length > this.limit) this.undo.shift();
    this.redo = [];
  }
  back() { return this.move(this.undo, this.redo); }
  forward() { return this.move(this.redo, this.undo); }
  move(from, to) {
    if (!from.length) return false;
    to.push(JSON.stringify(this.get()));
    this.set(JSON.parse(from.pop()));
    return true;
  }
  clear() { this.undo = []; this.redo = []; }
}

// Automatisches Ebenen-Layout von oben nach unten (vereinfachtes Sugiyama).
// dims: { id: { w, h, ports: { port: xOffset } } }, edges: [{ from, port, to }]
// Ergebnis: { pos: { id: {x, y} }, back: Set("from|port") }

const GAP_X = 50;
const GAP_Y = 80;

export function layout(ids, edges, dims, rootId) {
  const out = new Map(ids.map(id => [id, []]));
  const indeg = new Map(ids.map(id => [id, 0]));
  for (const e of edges) { out.get(e.from).push(e); indeg.set(e.to, indeg.get(e.to) + 1); }

  // 1. Tiefensuche: Rückwärtskanten (Zyklen) finden, Entdeckungsreihenfolge merken
  const state = new Map(); // 1 = auf dem Stapel, 2 = fertig
  const back = new Set();
  const order = [];
  const roots = [rootId, ...ids.filter(id => id !== rootId && indeg.get(id) === 0), ...ids];
  for (const r of roots) {
    if (!out.has(r) || state.has(r)) continue;
    const stack = [[r, 0]];
    state.set(r, 1); order.push(r);
    while (stack.length) {
      const top = stack[stack.length - 1];
      const list = out.get(top[0]);
      if (top[1] >= list.length) { state.set(top[0], 2); stack.pop(); continue; }
      const e = list[top[1]++];
      const s = state.get(e.to);
      if (s === 1) back.add(e.from + '|' + e.port);
      else if (!s) { state.set(e.to, 1); order.push(e.to); stack.push([e.to, 0]); }
    }
  }
  const dag = edges.filter(e => !back.has(e.from + '|' + e.port));

  // 2. Ebenen = längster Pfad (topologische Reihenfolge nach Kahn)
  const parents = new Map(ids.map(id => [id, []]));
  const children = new Map(ids.map(id => [id, []]));
  const deg = new Map(ids.map(id => [id, 0]));
  for (const e of dag) { parents.get(e.to).push(e); children.get(e.from).push(e); deg.set(e.to, deg.get(e.to) + 1); }
  const layer = new Map(ids.map(id => [id, 0]));
  const queue = order.filter(id => deg.get(id) === 0);
  while (queue.length) {
    const id = queue.shift();
    for (const e of children.get(id)) {
      layer.set(e.to, Math.max(layer.get(e.to), layer.get(id) + 1));
      deg.set(e.to, deg.get(e.to) - 1);
      if (deg.get(e.to) === 0) queue.push(e.to);
    }
  }

  // 3. Reihenfolge je Ebene: Entdeckungsreihenfolge, dann Schwerpunkt-Verfahren
  const layers = [];
  for (const id of order) {
    const l = layer.get(id);
    (layers[l] = layers[l] || []).push(id);
  }
  for (let l = 0; l < layers.length; l++) layers[l] = layers[l] || [];
  const index = new Map();
  const reindex = () => layers.forEach(ls => ls.forEach((id, i) => index.set(id, i)));
  reindex();
  const portFrac = e => {
    const ports = Object.keys(dims[e.from].ports);
    const i = ports.indexOf(e.port);
    return ports.length > 1 ? i / (ports.length - 1) - 0.5 : 0;
  };
  for (let sweep = 0; sweep < 4; sweep++) {
    for (let l = 1; l < layers.length; l++) {
      const key = new Map();
      layers[l].forEach((id, i) => {
        const ps = parents.get(id);
        key.set(id, ps.length ? ps.reduce((s, e) => s + index.get(e.from) + portFrac(e) * 0.9, 0) / ps.length : i);
      });
      layers[l].sort((a, b) => key.get(a) - key.get(b));
      reindex();
    }
  }

  // 4. Koordinaten
  const pos = {};
  const portX = e => dims[e.from].ports[e.port] ?? dims[e.from].w / 2;

  // Legt eine Ebene von links nach rechts ohne Überlappung und verschiebt sie
  // dann als Ganzes, sodass sie im Mittel an den Wunschpositionen liegt.
  const place = (ls, wunschX) => {
    let right = -Infinity;
    const treffer = [];
    for (const id of ls) {
      const w = wunschX(id);
      let x = w ?? (right === -Infinity ? (pos[id].x ?? 0) : right + GAP_X);
      if (x < right + GAP_X) x = right + GAP_X;
      if (w != null) treffer.push([id, w]);
      pos[id].x = x;
      right = x + dims[id].w;
    }
    if (treffer.length) {
      const shift = treffer.reduce((s, [id, w]) => s + (w - pos[id].x), 0) / treffer.length;
      for (const id of ls) pos[id].x += shift;
    }
  };

  // a) von oben: unter den Ausgängen der Eltern
  let y = 0;
  for (let l = 0; l < layers.length; l++) {
    for (const id of layers[l]) pos[id] = { x: 0, y };
    place(layers[l], id => {
      const ps = parents.get(id).filter(e => l > 0 && layer.get(e.from) < l);
      if (!ps.length) return null;
      return ps.reduce((s, e) => s + pos[e.from].x + portX(e), 0) / ps.length - dims[id].w / 2;
    });
    y += Math.max(0, ...layers[l].map(id => dims[id].h)) + GAP_Y;
  }
  // b) von unten: Eltern über ihren Kindern zentrieren (ergibt saubere Bäume)
  for (let l = layers.length - 2; l >= 0; l--) {
    place(layers[l], id => {
      const cs = children.get(id);
      if (!cs.length) return pos[id].x;
      return cs.reduce((s, e) => s + pos[e.to].x + dims[e.to].w / 2 - portX(e), 0) / cs.length;
    });
  }
  return { pos, back };
}

// A stand-in for React, just large enough to mount one GlassLayer (vendor/glass-layer.tsx) without it.
// The files in vendor/ are the kit's own, byte for byte; the bundler points their `react` import here.
//
// It knows a component that is mounted once, updated by hand and removed: the hooks GlassLayer calls, and an
// element tree of fragments, plain functions, one <canvas> and one <style>. It is no general renderer.

let now = null;
const cell = make => { const at = now.at++; return now.cells[at] ??= make(); };
const changed = (a, b) => !a || !b || a.length !== b.length || a.some((value, i) => !Object.is(value, b[i]));

export const useRef = value => cell(() => ({current: value}));
export const useMemo = (make, deps) => { const it = cell(() => ({})); if (changed(it.deps, deps)) Object.assign(it, {value: make(), deps}); return it.value; };
export const useEffect = (run, deps) => { const it = cell(() => ({effect: true})); if (changed(it.deps, deps)) { it.deps = deps; now.due.push(() => { it.stop?.(); it.stop = run() ?? null; }); } };
export const useLayoutEffect = useEffect;
export const useState = value => { const it = cell(() => ({value: typeof value === 'function' ? value() : value})), {draw} = now; return [it.value, next => { it.value = typeof next === 'function' ? next(it.value) : next; draw(); }]; };
export const useSyncExternalStore = (subscribe, read) => read();
export const createContext = value => ({value, Provider: ({children}) => children});
export const useContext = context => context.value;
export const isValidElement = it => !!it && typeof it === 'object' && 'type' in it && 'props' in it;

export const Fragment = Symbol('fragment');
export const jsx = (type, props, key) => ({type, props, key});
export const jsxs = jsx;

function place(tree, host) {
 if (tree == null || typeof tree !== 'object') return;
 if (Array.isArray(tree)) return tree.forEach(it => place(it, host));
 const {type, props} = tree;
 if (type === Fragment) return place(props.children, host);
 if (typeof type === 'function') return place(type(props), host);
 if (type === 'style') {
  if (document.querySelector(`style[data-href="${props.href}"]`)) return;
  const style = document.createElement('style'); style.dataset.href = props.href; style.textContent = props.children;
  return document.head.prepend(style);
 }
 const node = document.createElement(type), {ref, style, children, ...rest} = props;
 for (const [name, value] of Object.entries(rest)) if (value != null && value !== false) node.setAttribute(name, value === true ? 'true' : value);
 Object.assign(node.style, style);
 if (ref) ref.current = node;
 host.prepend(node); now.nodes.push(node);
}

/** Mounts a component as the first child of `host`. `update` hands it other props, `remove` takes it away again. */
export function mount(Component, props, host) {
 const it = {cells: [], nodes: [], due: [], at: 0};
 it.draw = () => {
  const before = now, first = !it.cells.length;
  Object.assign(it, {at: 0, due: []}); now = it;
  try { const tree = Component(props); if (first) place(tree, host); } finally { now = before; }
  for (const run of it.due) run();
 };
 it.draw();
 return {
  update(next) { props = {...props, ...next}; it.draw(); },
  remove() { for (const c of it.cells) if (c.effect) c.stop?.(); for (const node of it.nodes) node.remove(); }
 };
}

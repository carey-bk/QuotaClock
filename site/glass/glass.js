// Liquid Glass on the website: which elements are glass, and when they are not.
//
// The drawing is bilalgursen/liquid-glass (vendor/, MIT). Every element marked `data-glass` looks finished without
// this file: styles.css gives it a frosted CSS look. app.js decides who gets this file at all (see "Liquid Glass" there).
import {GlassLayer} from './vendor/glass-layer';
import {GlassLens} from './vendor/glass-lens';
import {GLOW, GLOW_SMALL, getGlassEngine} from './vendor/engine';
import {mount} from './react.js';

const KINDS = {
 // The header: a milky bar in the colour of the paper. It answers what goes by underneath, so its links stay readable.
 bar: {surface: 'frosted', floating: true, swell: false, except: '.site-header', look: {amount: .3, color: 'rgb(246 245 241 / .5)', adaptive: true}},
 // A download button: painted in its own CSS colour. It swells under the pointer, grows under a press and springs back.
 button: {material: 'tinted', pull: false, optics: {inner: .3, fresnel: .8, shadow: .8}},
 // A service: a clear pane that goes by over the turning dial, so it reads the dial, and only that, on every frame. What lies behind bends at its rim; the paper in it keeps the text ahead.
 card: {surface: 'clear', swell: false, live: true, backdrop: '[data-parade]', except: '.service-row,.service-halt', look: {color: 'rgb(253 252 248 / .7)', adaptive: true}}
};

// A press lights a button from inside. The kit's flash turns our dark gold pale, and the white label with it.
GLOW.amount = GLOW_SMALL.amount = .55;

const layers = new Map();

/**
 * A row of choices whose mark slides as a lens over the labels, bends them and settles. The mark is an element of the
 * chosen one (`data-glass-highlight`), so it moves along with `aria-selected` or `aria-checked`, whoever sets them.
 */
function lens(host) {
 const choices = [...host.querySelectorAll('[role=tab],[role=radio]')], mark = document.createElement('i');
 const chosen = () => choices.findIndex(choice => choice.matches('[aria-selected=true],[aria-checked=true]'));
 mark.dataset.glassHighlight = '';
 choices[chosen()]?.prepend(mark);
 const layer = mount(GlassLens, {value: chosen(), orientation: 'horizontal'}, host);
 const watch = new MutationObserver(() => { const now = choices[chosen()]; if (now && mark.parentNode !== now) { now.prepend(mark); layer.update({value: chosen()}); } });
 watch.observe(host, {subtree: true, attributeFilter: ['aria-selected', 'aria-checked']});
 return {update: layer.update, remove() { watch.disconnect(); layer.remove(); mark.remove(); }};
}

function clear() {
 for (const [host, layer] of layers) { layer.remove(); delete host.dataset.glassHost; }
 layers.clear();
}

/** Glazes the page; false without WebGL2. */
function start() {
 if (!getGlassEngine()) return false;
 for (const host of document.querySelectorAll('[data-glass]')) {
  if (layers.has(host)) continue;
  host.dataset.glassHost = '';
  layers.set(host, host.dataset.glass === 'lens' ? lens(host) : mount(GlassLayer, KINDS[host.dataset.glass], host));
 }
 return true;
}

window.QuotaClockGlass = {start, clear, tune: (host, props) => layers.get(host)?.update(props)};

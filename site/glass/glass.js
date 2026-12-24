// Liquid Glass on the website: which elements are glass, and when they are not.
//
// The drawing is bilalgursen/liquid-glass (vendor/, MIT). Every element marked `data-glass` looks finished without
// this file: styles.css gives it a frosted CSS look. app.js decides who gets this file at all (see "Liquid Glass" there).
import {GlassLayer} from './vendor/glass-layer';
import {GLOW, GLOW_SMALL, getGlassEngine} from './vendor/engine';
import {mount} from './react.js';

const KINDS = {
 // The header: a milky bar in the colour of the paper. It answers what goes by underneath, so its links stay readable.
 bar: {surface: 'frosted', floating: true, swell: false, except: '.site-header', look: {amount: .3, color: 'rgb(246 245 241 / .5)', adaptive: true}},
 // A download button: painted in its own CSS colour. It swells under the pointer, grows under a press and springs back.
 button: {material: 'tinted', pull: false, optics: {inner: .3, fresnel: .8, shadow: .8}},
 // A service: a clear pane that keeps still. What lies behind bends at its rim; the paper in it keeps the text ahead.
 card: {surface: 'clear', swell: false, look: {color: 'rgb(253 252 248 / .7)', adaptive: true}}
};

// A press lights a button from inside. The kit's flash turns our dark gold pale, and the white label with it.
GLOW.amount = GLOW_SMALL.amount = .55;

const layers = new Map();

function clear() {
 for (const layer of layers.values()) layer.remove();
 layers.clear();
}

/** Glazes the page; false without WebGL2. */
function start() {
 if (!getGlassEngine()) return false;
 for (const host of document.querySelectorAll('[data-glass]')) {
  if (layers.has(host)) continue;
  host.dataset.glassHost = '';
  layers.set(host, mount(GlassLayer, KINDS[host.dataset.glass], host));
 }
 return true;
}

window.QuotaClockGlass = {start, clear, tune: (host, props) => layers.get(host)?.update(props)};

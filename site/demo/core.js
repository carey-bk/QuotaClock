// Shared by every replica of the app: figures, wording, numbers, and one small world of accounts.
// Hours and days in the figures count from now, so the page always shows today's dates.
const language = document.documentElement.dataset.locale || 'en', root = document.documentElement.dataset.root || '';
const reduced = matchMedia('(prefers-reduced-motion: reduce)'), phone = matchMedia('(max-width: 640px)'), opened = Date.now();
// Words of the app come from its own tables (Scripts/demo-words.py), words of the page from locales.json.
function t(key, ...values) {
 const word = words[key]?.[{'zh-CN': 0, 'zh-TW': 1}[language]] ?? (words[key] ? key : (window.QuotaClockText || (value => value))(key));
 let next = 0;
 return word.replace(/%(?:(\d)\$)?([@d%])/g, (_, place, kind) => kind === '%' ? '%' : values[place ? place - 1 : next++]);
}
const clamp = (value, low, high) => Math.min(high, Math.max(low, value));
const sum = values => values.reduce((total, value) => total + value, 0);
const range = count => [...Array(count).keys()];
const two = value => String(value).padStart(2, '0');
const at = hours => new Date(opened + hours * 36e5);
const day = date => `${two(date.getMonth() + 1)}/${two(date.getDate())}`;
const clock = date => `${two(date.getHours())}:${two(date.getMinutes())}`;
const stamp = hours => `${day(at(hours))} ${clock(at(hours))}`;
const ago = days => { const date = new Date(opened); date.setHours(12, 0, 0, 0); date.setDate(date.getDate() - days); return date; };
const tokens = value => value >= 1e9 ? `${(value / 1e9).toFixed(2)}B` : value >= 1e6 ? `${(value / 1e6).toFixed(1)}M` : value >= 1e3 ? `${Math.round(value / 1e3)}K` : String(Math.round(value));
const dollars = (value, whole = 1000) => value < .005 ? '—' : '$' + value.toLocaleString('en-US', value >= whole ? {maximumFractionDigits: 0} : {minimumFractionDigits: 2, maximumFractionDigits: 2});
/** Hours left of a moment, going on while the page is open. */
const remains = hours => Math.max(1 / 60, hours - (Date.now() - opened) / 36e5);
function countdown(hours) {
 const minutes = Math.ceil(remains(hours) * 60), whole = Math.floor(minutes / 60), rest = minutes % 60;
 if (whole >= 24) return whole % 24 ? `${Math.floor(whole / 24)}d ${whole % 24}h` : `${whole / 24}d`;
 return whole ? rest ? `${whole}h${rest}min` : `${whole}h` : `${rest}min`;
}

// MARK: Markup
const make = (tag, className, text) => {
 const node = document.createElement(tag);
 if (className) node.className = className;
 if (text !== undefined) node.textContent = text;
 return node;
};
const picture = file => `-webkit-mask-image:url(${root}assets/${file}.svg);mask-image:url(${root}assets/${file}.svg)`;
const mark = file => `<i class="q-mark" style="${picture(file)}"></i>`;
const bar = (value, extra = '') => `<i class="q-bar" ${extra}><b style="width:${clamp(value, 0, 100)}%"></b></i>`;
const icons = {
 grid: '<path d="M2.5 2.5h4.4v4.4H2.5zM9.1 2.5h4.4v4.4H9.1zM2.5 9.1h4.4v4.4H2.5zM9.1 9.1h4.4v4.4H9.1z"/>',
 refresh: '<path d="M12.9 8.6A5 5 0 1 1 8 3.5h1.6M7.7 1.3l2.2 2.2-2.2 2.2"/>',
 gear: '<circle cx="8" cy="8" r="2.1"/><path d="M8 1.6l1 1.9 2-.6.6 2 2 .9-.8 2 .8 2-2 .9-.6 2-2-.6-1 1.9-1-1.9-2 .6-.6-2-2-.9.8-2-.8-2 2-.9.6-2 2 .6z"/>',
 power: '<path d="M8 1.8v5.6M4.7 3.9a5.3 5.3 0 1 0 6.6 0"/>',
 sliders: '<path d="M2 4.2h5.4M10.6 4.2H14M2 8h2.4M7.6 8H14M2 11.8h6.4M11.6 11.8H14"/><circle cx="9" cy="4.2" r="1.5"/><circle cx="6" cy="8" r="1.5"/><circle cx="10" cy="11.8" r="1.5"/>',
 star: '<path d="M8 1.9l1.8 3.9 4.2.5-3.1 2.9.8 4.2L8 11.3l-3.7 2.1.8-4.2L2 6.3l4.2-.5z"/>',
 swap: '<path d="M13.5 5.2h-11M5 2.6L2.4 5.2 5 7.8M2.5 10.8h11M11 8.2l2.6 2.6-2.6 2.6"/>',
 check: '<path d="M3 8.8l3.3 3.6L13 3.8"/>',
 chevron: '<path d="M6 3.4L10.6 8 6 12.6"/>',
 info: '<circle cx="8" cy="8" r="6"/><path d="M8 7.4v3.6M8 4.9v.2"/>',
 plus: '<path d="M8 2.5v11M2.5 8h11"/>',
 sidebar: '<rect x="1.4" y="2.6" width="13.2" height="10.8" rx="2.2"/><path d="M6 2.6v10.8M3.2 5.3h1M3.2 7.3h1M3.2 9.3h1"/>',
 wifi: '<path d="M1.6 6.2a9.2 9.2 0 0 1 12.8 0M4 8.8a5.7 5.7 0 0 1 8 0M6.4 11.3a2.3 2.3 0 0 1 3.2 0"/>'
};
const icon = (name, extra = '') => `<svg class="q-icon ${extra}" viewBox="0 0 16 16" aria-hidden="true">${icons[name]}</svg>`;
const spinner = '<i class="q-spinner" aria-hidden="true"></i>';
/** The gauge of the menu bar: an open ring that fills up, and a hand at its end. */
function gauge(value) {
 const turn = share => { const angle = (135 + 270 * share) * Math.PI / 180; return [9 + 7 * Math.cos(angle), 9 + 7 * Math.sin(angle)]; };
 const arc = (from, to) => { const [a, b] = turn(from), [c, d] = turn(to); return `M${a.toFixed(2)} ${b.toFixed(2)}A7 7 0 ${(to - from) * 270 > 180 ? 1 : 0} 1 ${c.toFixed(2)} ${d.toFixed(2)}`; };
 const share = clamp(value / 100, .02, 1), [x, y] = turn(share);
 return `<svg class="q-gauge" viewBox="0 0 18 18" aria-hidden="true"><path d="${arc(0, 1)}" opacity=".28"/><path d="${arc(0, share)}"/><circle cx="9" cy="9" r="1.9"/><path class="hand" d="M9 9L${(9 + (x - 9) * .6).toFixed(2)} ${(9 + (y - 9) * .6).toFixed(2)}"/></svg>`;
}

// MARK: Accounts
const looks = {'claude-code': ['claude', 'claude'], codex: ['codex', 'codex'], antigravity: ['antigravity', 'antigravity'], 'engine-cursor': ['grok', 'grok-build']};
const ids = ['claude', 'alpha', 'beta', 'antigravity', 'grok'];
const sources = figures.sources.map((source, index) => {
 const [ink, file] = looks[source.service];
 return {...source, id: ids[index], ink: `var(--q-${ink})`, file, full: [source.title, source.name].filter(Boolean).join(' '), alone: source.five === undefined};
});
const sourceOf = id => sources.find(source => source.id === id);
const services = [...new Set(sources.map(source => source.service))];
const membersOf = service => sources.filter(source => source.service === service);
const named = (source, tag = 'em') => source.name ? `${source.title} <${tag}>${source.name}</${tag}>` : source.title;
/** One set of logins. Choosing the featured card or another login anywhere shows everywhere. */
function makeWorld(first) {
 const state = {hero: 'claude', current: 'alpha', icon: 'clock', five: {}, ...first}, listeners = new Set();
 return {
  state,
  set(change) { Object.assign(state, change); listeners.forEach(listener => listener(state)); },
  on(listener) { listeners.add(listener); listener(state); },
  five: source => state.five[source.id] ?? source.five,
  /** The figure a card shows large: five hours, or the only quota there is. */
  main: source => state.five[source.id] ?? source.five ?? source.left,
  signIn(id) { const change = {current: id}; if (sourceOf(state.hero).service === sourceOf(id).service) change.hero = id; this.set(change); }
 };
}
const tone = value => value <= 10 ? 'is-critical' : value <= 20 ? 'is-caution' : '';
/** Where the present pace leads: what is left at the reset, or the hour at which nothing is. */
function pace(left, spent, reset) {
 const rate = (100 - left) / spent, end = left - rate * reset;
 return end >= 0 ? {hours: reset, left: end} : {hours: left / rate, left: 0, empty: true};
}

// MARK: Days and models
const models = figures.models.map(model => ({...model, days: model.days.map(value => value * 1000)}));
const recorded = models[0].days.length;
const chosen = service => service ? models.filter(model => model.service === service) : models;
/** What was used from so many days ago up to so many days ago, both included. */
function used(service, from, to = 0) {
 let count = 0, price = 0;
 for (const model of chosen(service)) for (let ago = to; ago <= Math.min(from, recorded - 1); ago++) { const value = model.days[recorded - 1 - ago]; count += value; price += value * model.rate / 1e6; }
 return {tokens: count, usd: price};
}
const daily = (service, days) => range(days).map(index => ({ago: days - 1 - index, ...used(service, days - 1 - index, days - 1 - index)}));
const ranked = (service, from, unit) => chosen(service).map(model => { const count = sum(model.days.slice(-from - 1)); return {...model, tokens: count, usd: count * model.rate / 1e6}; }).filter(model => model.tokens).sort((a, b) => b[unit] - a[unit]);
const show = (entry, unit, whole) => unit === 'usd' ? dollars(entry.usd, whole) : tokens(entry.tokens);

// MARK: Choosing
/** A row of buttons of which one is chosen (role radio), with a click or the arrow keys. Returns how to show the choice. */
function radios(buttons, choose) {
 buttons.forEach((button, index) => {
  button.addEventListener('click', () => choose(button));
  button.addEventListener('keydown', event => { const next = {ArrowRight: buttons[(index + 1) % buttons.length], ArrowDown: buttons[(index + 1) % buttons.length], ArrowLeft: buttons.at(index - 1), ArrowUp: buttons.at(index - 1)}[event.key]; if (next) { event.preventDefault(); choose(next); next.focus(); } });
 });
 return chosen => { for (const button of buttons) { button.setAttribute('aria-checked', String(button === chosen)); button.tabIndex = button === chosen ? 0 : -1; } };
}

// MARK: Sizes
/** Things keep the measures of the app, in points, and are enlarged or made smaller as a whole. `measure` gives width and height. */
function fit(outer, inner, measure) {
 const apply = () => {
  const [width, height] = measure(), scale = outer.clientWidth / width; if (!scale) return;
  inner.style.width = `${width}px`; inner.style.height = `${height}px`; inner.style.transform = `scale(${scale})`; outer.style.height = `${height * scale}px`;
 };
 inner.classList.add('q-fitted');
 new ResizeObserver(apply).observe(outer); apply();
}
/** Where the pointer is, in the measures of the node and not of the screen. */
function pointIn(node, event) { const box = node.getBoundingClientRect(), scale = box.width / node.offsetWidth || 1; return [(event.clientX - box.left) / scale, (event.clientY - box.top) / scale]; }
/** Draws a node anew and leaves the focus where it was. */
function rewrite(node, html) {
 const key = node.contains(document.activeElement) && document.activeElement.dataset.key;
 node.innerHTML = html;
 if (key) node.querySelector(`[data-key="${key}"]`)?.focus({preventScroll: true});
}
const pause = time => new Promise(resolve => setTimeout(resolve, time));
const world = makeWorld();

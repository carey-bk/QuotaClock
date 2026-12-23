// The menu bar with its panel. Rows, order and heights follow Sources/QuotaClockApp's MenuPanel.
function statusItem(world) {
 const source = sourceOf(world.state.hero), main = world.main(source), minutes = Math.ceil(remains(source.fiveReset ?? source.reset) * 60);
 if (world.state.icon === 'detailed') return `<span class="q-detailed"><span>${mark(source.file)}<i><b style="width:${source.left}%"></b></i></span><span><span>${main}%</span><span>${minutes >= 1440 ? `${Math.floor(minutes / 1440)}d` : `${Math.floor(minutes / 60)}:${two(minutes % 60)}`}</span></span></span>`;
 return `${world.state.icon === 'provider' ? mark(source.file) : gauge(main)}<span>${main}%</span>`;
}
function menuBar(world, label) {
 const node = make('div', 'q-menubar');
 node.innerHTML = `<b>${label}</b><button type="button" class="q-status" data-status aria-expanded="false"></button><span>${icon('wifi')}</span><time></time>`;
 const button = node.querySelector('button'), time = node.querySelector('time');
 const tick = () => {
  const now = new Date();
  const text = language === 'en' ? `${now.toLocaleDateString('en-US', {weekday: 'short'})} ${now.toLocaleDateString('en-US', {month: 'short', day: 'numeric'})}  ${now.toLocaleTimeString('en-US', {hour: 'numeric', minute: '2-digit'})}` : `${now.getMonth() + 1}月${now.getDate()}日 ${now.toLocaleDateString(language, {weekday: 'short'})}  ${clock(now)}`;
  if (time.textContent !== text) time.textContent = text;
 };
 tick(); setInterval(tick, 5000);
 world.on(() => { button.innerHTML = statusItem(world); button.setAttribute('aria-label', `QuotaClock: ${sourceOf(world.state.hero).full}, ${world.main(sourceOf(world.state.hero))}%`); });
 return {node, button};
}

function menuPanel(world, options = {}) {
 const node = make('div', 'q-panel'), hero = make('div', 'q-glass q-top'), list = make('div', 'q-glass q-list'), tools = make('div', 'q-tools');
 node.append(hero, list, tools);
 const state = {open: null, asking: null, busy: null, note: null, refreshing: null, pointed: null};
 let run = 0;
 const cell = (value, note) => `<span class="q-cell"><b class="${tone(value)}">${value}%</b><small>${note}</small>${bar(value)}</span>`;
 function row(source, grouped) {
  const five = world.five(source), current = world.state.current === source.id, switchable = source.service === 'codex' && !current;
  const name = grouped ? `<em>${source.name}</em>` : named(source);
  if (state.asking === source.id) return `<div class="q-row is-asking" data-row="${source.id}"><p><b>${t('Switch to %@?', `<em>${source.name}</em>`)}</b><small>${t('This restarts Codex and interrupts running tasks.')}</small></p><button type="button" class="q-button" data-key="cancel" data-do="cancel">${t('Cancel')}</button><button type="button" class="q-button is-main" data-key="confirm" data-do="confirm">${t('Switch')}</button></div>`;
  const badge = grouped ? current ? icon('check') : '' : mark(source.file);
  if (state.busy?.id === source.id) return `<div class="q-row" data-row="${source.id}"><div class="q-line is-busy"><span class="q-badge">${badge || mark(source.file)}</span><span class="q-who"><b>${name}</b><small>${source.label}</small></span><span class="q-wait">${spinner}${t(state.busy.text)}</span></div></div>`;
  const label = `${source.full}, ${source.five === undefined ? '' : `${t('5-hour')} ${five}%, `}${t(source.monthly ? 'Total' : 'Weekly')} ${source.left}%`;
  const act = (what, symbol, text) => `<button type="button" data-do="${what}" data-key="${what}-${source.id}">${symbol}${t(text)}</button>`;
  return `<div class="q-row ${state.open === source.id ? 'is-open' : ''} ${state.pointed === source.id ? 'is-pointed' : ''} ${switchable ? 'can-switch' : ''}" data-row="${source.id}"><div class="q-line"><button type="button" class="q-expand" data-do="toggle" data-key="${source.id}" aria-expanded="${state.open === source.id}" aria-label="${label}"></button><span class="q-badge">${badge}</span>${switchable ? `<button type="button" class="q-switch" data-do="ask" data-key="ask-${source.id}" aria-label="${t('Switch to This Account')}: ${source.name}" title="${t('Switch to This Account')}">${icon('swap')}</button>` : ''}<span class="q-who"><b>${name}</b><small>${source.label}</small></span>${source.monthly ? cell(source.left, countdown(source.reset)) + '<span class="q-cell"></span>' : cell(five, source.fiveReset && five < 100 ? countdown(source.fiveReset) : '') + cell(source.left, countdown(source.reset))}${icon('chevron')}</div>
   <div class="q-more"><div ${state.open === source.id ? '' : 'inert'}>${mediumCard(source, world)}<div class="q-actions">${act('refresh', state.refreshing === source.id ? spinner : icon('refresh'), 'Refresh')}${act('details', icon('sliders'), 'Details')}${act('feature', icon('star'), 'Feature')}</div></div></div></div>`;
 }
 function draw() {
  const featured = sourceOf(world.state.hero);
  hero.innerHTML = mediumCard(featured, world);
  const groups = services.map(service => membersOf(service).filter(source => source !== featured)).filter(group => group.length);
  rewrite(list, `<p class="q-heads"><span>${t('5H')}</span><span>${t('RESETS')}</span><span>${t('WEEKLY')}</span><span>${t('RESETS')}</span></p>` + groups.map(group => group.length > 1 ? `<p class="q-group">${mark(group[0].file)}<b>${group[0].title}</b><small>${t('%d accounts', group.length)}</small></p>${group.map(source => row(source, true)).join('')}` : row(group[0], false)).join(''));
  rewrite(tools, `<button type="button" class="q-glass q-say ${state.note ? 'is-long' : ''}" data-do="main" data-key="main">${state.note || t(state.refreshing ? 'Refreshing…' : 'Updated just now')}</button>${[['refresh-all', state.refreshing ? spinner : icon('refresh'), 'Refresh'], ['main', icon('grid'), 'Details'], ['settings', icon('gear'), 'Settings'], ['quit', icon('power'), 'Quit']].map(([what, symbol, name]) => `<button type="button" class="q-glass" data-do="${what}" data-key="tool-${what}" aria-label="${t(name)}" title="${t(name)}" ${state.busy && /refresh|quit/.test(what) ? 'disabled' : ''}>${symbol}</button>`).join('')}`);
 }
 /** Opens or closes a row in place, so that its card can unfold. */
 function toggle(id) {
  state.open = state.open === id ? null : id;
  list.querySelectorAll('.q-row').forEach(node => { const open = node.dataset.row === state.open; node.classList.toggle('is-open', open); node.querySelector('.q-expand')?.setAttribute('aria-expanded', String(open)); node.querySelector('.q-more > div')?.toggleAttribute('inert', !open); });
 }
 async function refresh(id) {
  const mine = ++run; state.refreshing = id; state.note = null; draw();
  await pause(1100); if (mine !== run) return;
  state.refreshing = null; draw();
 }
 function ask(id) { run++; Object.assign(state, {asking: id, open: null, note: null, refreshing: null, pointed: null}); draw(); options.on?.('asked'); }
 function cancel() { run++; const id = state.asking; state.asking = null; draw(); list.querySelector(`[data-key="${id}"]`)?.focus({preventScroll: true}); options.on?.('rest'); }
 async function confirm() {
  const id = state.asking, mine = ++run; if (!id) return;
  Object.assign(state, {asking: null, busy: {id, text: 'Closing Codex…'}}); draw(); options.on?.('busy');
  await pause(reduced.matches ? 500 : 1000); if (mine !== run) return;
  state.busy.text = 'Opening Codex…'; draw();
  await pause(reduced.matches ? 500 : 1300); if (mine !== run) return;
  state.busy = null; state.note = t('Codex login saved and app reopened. Verify the signed-in account in Codex.');
  world.signIn(id); options.on?.('done');
 }
 const acts = {
  toggle: id => toggle(id), ask, cancel, confirm, refresh, 'refresh-all': () => refresh('all'),
  details: id => options.open?.(id), main: () => options.open?.('overview'), settings: () => options.open?.('settings'), quit: () => options.quit?.(),
  feature: id => { state.open = null; world.set({hero: id}); }
 };
 node.addEventListener('click', event => {
  const button = event.target.closest('[data-do]'); if (!button) return;
  options.touched?.(); acts[button.dataset.do](button.closest('[data-row]')?.dataset.row);
 });
 node.addEventListener('keydown', event => { if (event.key !== 'Escape') return; if (state.asking) { event.stopPropagation(); options.touched?.(); cancel(); } else if (state.open) { event.stopPropagation(); toggle(state.open); } });
 world.on(() => draw());
 return {
  node, ask, cancel, confirm,
  point(id) { state.pointed = id; list.querySelectorAll('.q-row').forEach(node => node.classList.toggle('is-pointed', node.dataset.row === id)); },
  reset() { run++; Object.assign(state, {open: null, asking: null, busy: null, note: null, refreshing: null, pointed: null}); draw(); }
 };
}

/** A piece of a desktop with the menu bar and the panel under its icon. On a phone there is little desktop around the panel. */
function desk(host, world, height, options = {}) {
 const stage = make('div', 'q-desk'), bar = menuBar(world, 'Finder'), holder = make('div', 'q-holder');
 const panel = menuPanel(world, {...options, quit() { set(false); bar.button.hidden = true; again.hidden = false; again.focus({preventScroll: true}); }});
 const again = make('button', 'q-again'); again.type = 'button'; again.hidden = true;
 again.innerHTML = `<img src="${root}assets/app-icon.png" width="72" height="72" alt=""><span>${t('Open QuotaClock again')}</span>`;
 again.addEventListener('click', () => { again.hidden = true; bar.button.hidden = false; set(true); bar.button.focus({preventScroll: true}); });
 function set(open) { holder.classList.toggle('is-closed', !open); holder.inert = !open; bar.button.setAttribute('aria-expanded', String(open)); }
 bar.button.addEventListener('click', () => { options.touched?.(); set(holder.classList.contains('is-closed')); });
 holder.append(panel.node); stage.append(bar.node, holder, again); host.replaceChildren(stage);
 fit(host, stage, () => phone.matches ? [388, height === 700 ? 690 : height] : [520, height]);
 set(true);
 return {stage, panel, set, bar};
}

for (const host of document.querySelectorAll('[data-menu]')) {
 desk(host, world, 700, {open: page => openAccount(page)});
 // The three kinds of icon change the one in the menu bar.
 const styles = document.querySelector('[data-icon-styles]'), buttons = [...styles.querySelectorAll('button')];
 for (const button of buttons) {
  const sample = button.querySelector('[data-sample]'), own = {...world, get state() { return {...world.state, icon: button.dataset.icon}; }};
  world.on(state => { sample.innerHTML = statusItem(own); button.setAttribute('aria-pressed', String(state.icon === button.dataset.icon)); });
  button.addEventListener('click', () => world.set({icon: button.dataset.icon}));
 }
}

// Changing the Codex account, with accounts of its own: Alpha is nearly used up here. It plays once by itself.
for (const host of document.querySelectorAll('[data-switching]')) {
 const own = makeWorld({hero: 'alpha', current: 'alpha', five: {alpha: 6}}), replay = document.querySelector('[data-switch-replay]'), says = document.querySelector('[data-switch-status]');
 const messages = {rest: 'Codex Alpha has 6% left. Codex Beta is full.', asked: 'Switch to Codex Beta? This restarts Codex and interrupts running tasks.', busy: 'Codex restarts with the other account.', done: 'Codex Beta is signed in, with 100% left.'};
 let run = 0, playing = false;
 const pointer = make('div', 'q-pointer');
 pointer.innerHTML = '<svg viewBox="0 0 24 30" aria-hidden="true"><path d="M2 2v23l6-6 4 9 4-2-4-8h9Z" fill="#fff" stroke="#20211f" stroke-width="1.5"/></svg>';
 function tell(step) {
  document.querySelectorAll('[data-step]').forEach(node => node.dataset.step === step ? node.setAttribute('aria-current', 'step') : node.removeAttribute('aria-current'));
  if (!playing) says.textContent = messages[step];
  replay.textContent = step === 'done' ? 'Play it again' : 'Play it';
 }
 const stop = () => { run++; playing = false; stage.classList.remove('is-playing'); panel.point(null); };
 const {stage, panel} = desk(host, own, 548, {on: tell, touched: stop, open: page => openAccount(page)});
 stage.append(pointer);
 function aim(selector, x = .55, y = .6) {
  const target = stage.querySelector(selector); if (!target) return;
  const box = target.getBoundingClientRect(), frame = stage.getBoundingClientRect(), scale = frame.width / stage.offsetWidth;
  pointer.style.transform = `translate(${(box.left - frame.left + box.width * x) / scale}px,${(box.top - frame.top + box.height * y) / scale}px)`;
 }
 async function play() {
  const mine = ++run, wait = async time => { await pause(time); return run !== mine; };
  own.set({hero: 'alpha', current: 'alpha'}); panel.reset(); playing = !reduced.matches; tell('rest');
  if (playing) { pointer.style.transform = 'translate(330px,440px)'; stage.classList.add('is-playing'); }
  if (await wait(700)) return; aim('[data-row=beta] .q-badge');
  if (await wait(700)) return; panel.point('beta');
  if (await wait(1000)) return; panel.ask('beta');
  if (await wait(500)) return; aim('[data-do=confirm]');
  if (await wait(1500)) return;
  stage.classList.remove('is-playing'); playing = false; panel.confirm();
 }
 replay.addEventListener('click', play);
 tell('rest');
 const seen = new IntersectionObserver(entries => { if (!entries.some(entry => entry.isIntersecting)) return; seen.disconnect(); if (!run && !reduced.matches) play(); }, {threshold: .6});
 seen.observe(host);
}

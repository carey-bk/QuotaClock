// The screen saver on the display of the opening, and the widgets. Placed by the rules of Sources/QuotaCore's saver layout.
for (const host of document.querySelectorAll('[data-saver]')) {
 const stage = make('div', 'q-saver'), face = make('div', 'q-clock'), card = make('div', 'q-tile q-hero'), list = make('div', 'q-tile q-rail');
 stage.append(card, face, list);
 host.replaceChildren(stage);
 let shown = null;
 const width = 1280, height = 720;
 {
  const inset = Math.max(24, height * .055), gap = height * .025, rows = sources.length - 1, room = width - 2 * inset;
  const place = (node, x, y, w, h, base) => { node.style.cssText = `left:${x}px;top:${y}px;width:${w}px;height:${h}px;--scale:${w / base}`; };
  const share = .72, hero = Math.min(height * .82, (room - gap) / (1 + share)), rail = hero * share, x = (width - hero - gap - rail) / 2, y = (height - hero) / 2, h = Math.min(hero * share, rail * (40 + rows * 41) / 360);
  place(card, x, y, hero, hero, 360);
  place(list, x + hero + gap, y + hero - h, rail, h, 360);
  place(face, x + hero + gap, y, rail, hero - h - gap, 1); face.style.setProperty('--time', `${Math.min(rail * .2, (hero - h - gap) * .34)}px`);
 }
 function time() {
  // As the app does: twelve hours in English and in Taiwan, twenty-four in mainland China.
  const now = new Date(), hour = now.toLocaleTimeString(language, language === 'zh-CN' ? {hour: '2-digit', minute: '2-digit', hourCycle: 'h23'} : {hour: 'numeric', minute: '2-digit', hour12: true});
  const date = language === 'en' ? now.toLocaleDateString('en-US', {weekday: 'long', month: 'short', day: 'numeric'}) : `${now.getMonth() + 1}月${now.getDate()}日 ${now.toLocaleDateString(language, {weekday: 'long'})}`;
  if (face.dataset.now !== hour + date) { face.dataset.now = hour + date; face.innerHTML = `<b>${hour}</b><span>${date}</span>`; }
 }
 function fill(state) {
  const hero = sourceOf(state.hero);
  card.innerHTML = `<div class="q-scaled">${fullCard(hero, world)}</div>`;
  rewrite(list, `<div class="q-scaled"><p class="q-heads"><span>${t('Quota')}</span><span>${t('5-hour')}</span><span>${t('Weekly')}</span></p>${sources.filter(source => source !== hero).map(source => `<button type="button" class="q-line" data-key="${source.id}" data-feature="${source.id}" aria-label="${t('Feature')}: ${source.full}, ${world.main(source)}%">${listRow(source, world)}</button>`).join('')}</div>`);
 }
 async function change(state) {
  if (shown === state.hero) return;
  const first = shown === null; shown = state.hero;
  if (first || reduced.matches) return fill(state);
  // As in the app: the old cards fade a little smaller, the new ones come up in their place.
  stage.classList.add('is-changing'); await pause(200);
  fill(world.state); stage.classList.remove('is-changing');
 }
 list.addEventListener('click', event => { const id = event.target.closest('[data-feature]')?.dataset.feature; if (id) { stay(); world.set({hero: id}); } });

 // MARK: Unlocking
 // Three seconds after the display comes into view the Mac unlocks: the screen saver gives way to the desktop with the app's window.
 // Whoever picks an account or steps in with the keyboard keeps the screen saver, a click beside the cards unlocks at once.
 const desk = make('div', 'studio-desk'), words = host.closest('figure').querySelector('figcaption'), caption = make('span'), turn = make('button', 'saver-turn'), name = host.getAttribute('aria-label');
 desk.inert = true; host.append(desk);
 turn.type = 'button'; turn.hidden = true; caption.textContent = words.textContent.trim(); words.replaceChildren(caption, turn);
 const saver = caption.textContent;
 let due = 0, kept = false, seen = false;
 const furnish = () => { if (desk.firstChild) return; mainWindow(desk, false, true); desk.querySelectorAll('.q-side,.q-page').forEach(part => part.toggleAttribute('data-glass-skip', true)); };
 function stay() { kept = true; clearTimeout(due); turn.hidden = false; turn.textContent = t('Unlock'); }
 function unlock(open) {
  clearTimeout(due); kept = true; furnish();
  // One frame with the desktop drawn but not shown, so that it can come up from there.
  requestAnimationFrame(() => requestAnimationFrame(() => {
   host.classList.toggle('is-awake', open); stage.inert = open; desk.inert = !open || phone.matches;
   host.setAttribute('aria-label', open ? t('Desktop with the QuotaClock window and sample accounts. It works like the app.') : name);
   caption.textContent = open ? t('QuotaClock overview') : saver; turn.hidden = false; turn.textContent = t(open ? 'Back to the screen saver' : 'Unlock');
  }));
 }
 turn.addEventListener('click', () => unlock(!host.classList.contains('is-awake')));
 stage.addEventListener('focusin', event => { if (event.target.matches(':focus-visible')) stay(); });
 host.addEventListener('click', event => {
  if (!host.classList.contains('is-awake')) { if (!event.target.closest('button')) unlock(true); }
  // On a phone the desktop is a picture; the window it shows stands further down in a size to use.
  else if (phone.matches) openAccount('overview');
 });
 const wait = () => { clearTimeout(due); if (kept || !seen || document.hidden) return; (window.requestIdleCallback ?? setTimeout)(furnish); due = setTimeout(() => unlock(true), 3000); };
 new IntersectionObserver(([entry]) => { seen = entry.intersectionRatio >= .5; wait(); }, {threshold: .5}).observe(host);
 document.addEventListener('visibilitychange', wait);
 phone.addEventListener('change', () => { desk.inert = !host.classList.contains('is-awake') || phone.matches; });

 stage.style.width = `${width}px`; stage.style.height = `${height}px`;
 const apply = () => { stage.style.transform = `scale(${host.clientWidth / width})`; };
 new ResizeObserver(apply).observe(host);
 apply(); time(); world.on(change);
 setInterval(() => { if (document.hidden) return; time(); const minute = Math.floor(Date.now() / 6e4); if (stage.dataset.minute !== String(minute)) { stage.dataset.minute = minute; if (!list.contains(document.activeElement)) fill(world.state); } }, 1000);
 // It wanders a few points now and then, so that nothing burns in.
 let step = 0;
 setInterval(() => { step++; stage.style.setProperty('--drift', `${[0, 6, 3, -5][step % 4]}px ${[0, -4, 5, 3][step % 4]}px`); }, 240000);
}

for (const host of document.querySelectorAll('[data-widgets]')) {
 const pick = host.querySelector('[data-widget-picker]');
 let picked = 'alpha';
 const kinds = {overview: () => overviewWidget(world), large: () => widget(sourceOf(picked), 'large', world), medium: () => widget(sourceOf(picked), 'medium', world), small: () => widget(sourceOf(picked), 'small', world)};
 const sizes = {overview: [360, 360], large: [360, 360], medium: [360, 170], small: [170, 170]};
 const tiles = [...host.querySelectorAll('[data-widget]')].map(tile => {
  const inner = make('div'); tile.replaceChildren(inner);
  fit(tile, inner, () => sizes[tile.dataset.widget]);
  tile.addEventListener('click', () => openAccount(tile.dataset.widget === 'overview' ? 'overview' : picked));
  return [tile, inner];
 });
 function draw() {
  for (const [tile, inner] of tiles) { const kind = tile.dataset.widget; inner.innerHTML = kinds[kind](); tile.setAttribute('aria-label', `${kind === 'overview' ? t('Overview') : sourceOf(picked).full} · ${t('Open in the app')}`); }
  show(choices.find(button => button.dataset.account === picked));
 }
 // The marks are those of the tabs above the laptop.
 pick.innerHTML = services.map(service => `<button type="button" role="radio" data-account="${membersOf(service)[0].id}">${document.querySelector(`.tabs [data-service="${service}"] svg`).outerHTML}<span>${membersOf(service)[0].title}</span></button>`).join('');
 const choices = [...pick.children], show = radios(choices, button => { picked = button.dataset.account; draw(); });
 draw();
}

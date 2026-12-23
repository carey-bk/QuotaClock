'use strict';
// The time axis of the app's overview, redrawn for the browser with the same made-up figures as the pictures.
// It follows Sources/QuotaClockApp/CycleChart.swift: past cycles, what is left now, where the pace leads, and the cycles ahead.
// Scripts/build-site.py puts the figures (timeline.json) in front of this file. Hours count from now, so the dates are today's.
(() => {
 const host = document.querySelector('#timeline-chart'), data = window.QuotaClockTimeline;
 if (!host || !data) return;
 const t = window.QuotaClockText || (value => value);
 const root = document.documentElement.dataset.root || '';
 const now = Date.now(), reduced = matchMedia('(prefers-reduced-motion: reduce)');
 const looks = {
  'claude-code': ['#d97757', 'claude'], codex: ['#37a585', 'codex'], antigravity: ['#346faa', 'antigravity'], 'engine-cursor': ['#a284cf', 'grok-build']
 };
 const clamp = (value, low, high) => Math.min(high, Math.max(low, value));
 const two = value => String(value).padStart(2, '0');
 const at = hours => new Date(now + hours * 36e5);
 const day = date => `${two(date.getMonth() + 1)}/${two(date.getDate())}`;
 const clock = date => `${two(date.getHours())}:${two(date.getMinutes())}`;
 const stamp = hours => `${day(at(hours))} ${clock(at(hours))}`;
 const tokens = value => value >= 1e9 ? `${(value / 1e9).toFixed(2)}B` : `${(value / 1e6).toFixed(1)}M`;
 function countdown(hours) {
  const minutes = Math.ceil(hours * 60), whole = Math.floor(minutes / 60), rest = minutes % 60;
  if (whole >= 24) return whole % 24 ? `${Math.floor(whole / 24)}d ${whole % 24}h` : `${whole / 24}d`;
  return whole ? rest ? `${whole}h${rest}min` : `${whole}h` : `${rest}min`;
 }
 const make = (tag, className, text) => {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
 };

 // Rows: a heading for a service with several accounts, then each account.
 const services = [...new Set(data.sources.map(source => source.service))];
 const rows = services.flatMap((service, index) => {
  const members = data.sources.filter(source => source.service === service);
  const lanes = members.map((source, place) => ({source, grouped: members.length > 1, gap: index > 0 && place === 0 && members.length === 1, spot: source.empty !== undefined}));
  return members.length > 1 ? [{title: members[0].title, service, gap: index > 0}, ...lanes] : lanes;
 });
 const names = make('div', 'timeline-names'), plot = make('div', 'timeline-plot'), card = make('div', 'timeline-card'), aside = make('div', 'timeline-actions');
 const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
 svg.setAttribute('aria-hidden', 'true');
 plot.append(svg);
 plot.tabIndex = 0;
 plot.setAttribute('role', 'group');
 plot.setAttribute('aria-label', t('Quota timeline. Arrow keys move it, plus and minus zoom, Home restores the default.'));
 card.hidden = true;
 card.setAttribute('role', 'status');
 const heading = make('span', 'timeline-five', t('5H'));
 heading.setAttribute('aria-hidden', 'true');
 names.append(heading);
 for (const row of rows) {
  const node = make('div', row.source ? row.spot ? 'timeline-row is-spot' : 'timeline-row' : 'timeline-row is-heading');
  const [, icon] = looks[row.service || row.source.service];
  const mark = make('span', 'timeline-mark');
  if (row.grouped) mark.textContent = row.source.current ? '✓' : '';
  else { const image = make('img'); image.src = `${root}assets/${icon}.svg`; image.alt = ''; image.width = image.height = 18; mark.append(image); }
  node.append(mark);
  const label = make('span', 'timeline-name');
  if (row.grouped) label.append(make('em', '', row.source.name));
  else { label.append(row.title || row.source.title); if (row.source?.name) label.append(' ', make('em', '', row.source.name)); }
  if (row.source) label.append(make('small', '', row.source.label));
  node.append(label);
  if (row.source) {
   const {source} = row;
   if (source.cards?.length) {
    const ticket = make('span', 'timeline-ticket', String(source.cards.length));
    ticket.setAttribute('aria-label', `${t('Reset credits')}: ${source.cards.length}`);
    ticket.addEventListener('pointerenter', () => show(row, creditLines(source), ticket));
    ticket.addEventListener('pointerleave', hide);
    node.append(ticket);
   }
   if (source.five !== undefined) {
    const ring = make('span', 'timeline-ring', String(source.five));
    ring.style.setProperty('--left', source.five);
    ring.setAttribute('aria-label', `${t('5-hour quota')}: ${source.five}%`);
    ring.addEventListener('pointerenter', () => show(row, fiveLines(source), ring));
    ring.addEventListener('pointerleave', hide);
    node.append(ring);
   }
   node.append(make('span', 'sr-only', `${source.left}%, ${t('Until reset')} ${countdown(source.reset)}`));
   aside.append(make('span', '', source.current ? t('Current') : ''));
  }
  row.node = node;
  names.append(node);
 }
 // The words beside the source that runs out early. They stand in the page and move onto the chart.
 const note = document.querySelector('[data-timeline-note]');
 host.replaceChildren(names, plot, aside, card);
 if (note) host.append(note);

 // MARK: Geometry
 const state = {scale: 1, shift: 0};
 let size, hovered = null, spotlight = Boolean(note);
 const oldest = Math.min(...data.sources.flatMap(source => source.turns.map(turn => turn.start))) - 8;
 const farthest = Math.max(14 * 24, ...data.sources.flatMap(source => source.cards || []).map(hours => hours + 24));
 function measure() {
  const narrow = host.clientWidth < 640, row = narrow ? 50 : 58;
  size = {bar: narrow ? 30 : 38, axis: 30, width: plot.clientWidth, left: plot.offsetLeft, whole: host.clientWidth, note: note?.offsetWidth};
  let y = size.axis;
  rows.forEach((entry, index) => {
   if (entry.gap) y += 12;
   entry.y = y; entry.height = entry.source ? row : 32; y += entry.height;
   entry.node.style.cssText = `top:${entry.y}px;height:${entry.height}px`;
   if (entry.spot && note) { note.style.top = `${y + 10}px`; y += note.offsetHeight + 22; }
  });
  [...aside.children].forEach((node, index) => { const lane = rows.filter(entry => entry.source)[index]; node.style.cssText = `top:${lane.y}px;height:${lane.height}px`; });
  size.height = y + 4;
  host.style.height = `${size.height}px`;
  size.usual = clamp(size.width / (narrow ? 30 : 48), 7, 28) * 24;
 }
 function view(scale = state.scale) {
  const span = size.usual / scale, ahead = Math.min(14 * 24, span * .6), first = ahead - span;
  return {span, first, last: ahead, unit: size.width / span, least: ahead - Math.max(ahead, farthest), most: first - Math.min(first, oldest)};
 }
 const limited = scale => clamp(scale, size.usual / Math.max(size.usual, Math.min(60 * 24, farthest - oldest)), size.usual / 48);
 const place = (hours, v) => (hours - v.first + state.shift) * v.unit;
 const moment = (x, v) => x / v.unit + v.first - state.shift;
 function settle() { const v = view(); state.shift = clamp(state.shift, v.least, v.most); }

 // MARK: Drawing
 const frame = (left, top, width, height, extra) => `<rect x="${left.toFixed(1)}" y="${top}" width="${Math.max(2, width).toFixed(1)}" height="${height}" rx="6" ${extra}/>`;
 const line = (x1, y1, x2, y2, extra) => `<path d="M${x1.toFixed(1)} ${y1.toFixed(1)}L${x2.toFixed(1)} ${y2.toFixed(1)}" fill="none" ${extra}/>`;
 function ticks(v) {
  const perDay = v.unit * 24, every = [1, 2, 3, 7].find(count => perDay * count >= 46) || 14, step = perDay >= 380 ? 3 : perDay >= 190 ? 6 : perDay >= 110 ? 12 : 24;
  const midnight = new Date(now); midnight.setHours(0, 0, 0, 0);
  const found = [], from = Math.floor(moment(0, v) / 24) - 1, to = Math.ceil(moment(size.width, v) / 24) + 1;
  for (let offset = from; offset <= to; offset++) for (let hour = 0; hour < 24; hour += step) {
   const date = new Date(midnight); date.setDate(date.getDate() + offset); date.setHours(hour);
   found.push({hours: (date - now) / 36e5, text: hour ? clock(date) : day(date), isDay: !hour, named: hour > 0 || offset % every === 0});
  }
  return found;
 }
 function draw() {
  const v = view(), {width, height, axis, bar} = size, zero = place(0, v), parts = [], defs = [];
  const bottom = rows.at(-1).y + rows.at(-1).height;
  for (const tick of ticks(v)) {
   const x = place(tick.hours, v);
   if (x < -60 || x > width + 10) continue;
   if (tick.named || v.unit * 24 >= 9) parts.push(line(x, axis - 6, x, bottom, `stroke="#20211f" stroke-opacity="${tick.isDay ? .09 : .045}"`));
   if (tick.named && (x + 40 < zero - 24 || x > zero + 24)) parts.push(`<text x="${(x + 5).toFixed(1)}" y="13" class="${tick.isDay ? 'tick' : 'tick is-hour'}">${tick.text}</text>`);
  }
  rows.forEach((row, index) => {
   if (!row.source) return;
   if (spotlight && !row.spot) parts.push('<g opacity=".4">');
   const {source} = row, [color] = looks[source.service], top = row.y + (row.height - bar) / 2, level = left => top + bar * (1 - left / 100);
   source.turns.forEach((turn, number) => {
    const left = place(turn.start, v), right = place(turn.end, v) - 3;
    if (right < -10 || left > width + 10) return;
    const running = turn.end > 0, id = `turn-${index}-${number}`, until = Math.min(turn.end, 0);
    const points = turn.points.map((value, step) => `${place(Math.min(until, turn.start + step * turn.step), v).toFixed(1)} ${level(value).toFixed(1)}`);
    defs.push(`<clipPath id="${id}">${frame(left, top, right - left, bar, '')}</clipPath>`);
    parts.push(frame(left, top, right - left, bar, `fill="${color}" fill-opacity=".14" stroke="${color}" stroke-opacity=".3" stroke-width=".75"`));
    parts.push(`<path clip-path="url(#${id})" fill="${color}" fill-opacity="${running ? .88 : .5}" d="M${left.toFixed(1)} ${top + bar}L${points.join('L')}L${place(until, v).toFixed(1)} ${top + bar}Z"/>`);
   });
   const reset = place(source.reset, v), after = place(source.reset + source.days * 24, v) - 3, label = zero + 9, ends = label + 46;
   if (reset < width) parts.push(frame(reset, top, after - reset, bar, `fill="none" stroke="${color}" stroke-opacity=".6" stroke-dasharray="4 4"`));
   // The figure stands right at the line of now, so the pace begins behind it.
   const spent = source.days * 24 - source.reset, leads = source.empty === undefined ? source.left - (100 - source.left) / spent * source.reset : 0;
   const goal = source.empty ?? source.reset, slope = (leads - source.left) / goal, from = (ends - zero) / v.unit;
   if (goal > from) parts.push(line(ends, level(source.left + slope * from), place(goal, v), level(leads), `stroke="${color}" stroke-width="1.75" stroke-dasharray="4 4"`));
   if (source.empty !== undefined) {
    const x = place(goal, v), seen = x > 0 && x < width;
    if (note) {
     parts.push(line(x, top + bar, x, row.y + row.height + 12, `stroke="${color}" stroke-width="1.5"`));
     note.classList.toggle('is-away', !seen);
     if (seen) note.style.transform = `translateX(${clamp(size.left + x - 26, 0, size.whole - size.note).toFixed(1)}px)`;
    }
    parts.push(`<circle cx="${x.toFixed(1)}" cy="${top + bar}" r="4.5" fill="${color}"/>`);
   }
   for (const hours of source.cards || []) {
    const x = place(hours, v);
    if (x < -10 || x > width + 10) continue;
    parts.push(line(x, top + 7, x, top + bar, 'stroke="#20211f" stroke-opacity=".5" stroke-dasharray="2 2"'));
    parts.push(`<path fill="#20211f" fill-opacity=".74" d="M${(x - 10).toFixed(1)} ${top - 6}h20v4a2.2 2.2 0 0 0 0 4.4v4h-20v-4a2.2 2.2 0 0 0 0-4.4z"/>`);
   }
   parts.push(`<text x="${label.toFixed(1)}" y="${top + bar / 2 + 6.5}" class="figure">${source.left}%</text>`);
   if (spotlight && !row.spot) parts.push('</g>');
  });
  host.classList.toggle('is-spotlit', spotlight);
  parts.push(line(zero, axis - 8, zero, bottom, 'stroke="#20211f" stroke-width="1.5" stroke-opacity=".86"'), `<text x="${zero.toFixed(1)}" y="13" text-anchor="middle" class="now">${t('Now')}</text>`);
  if (hovered?.turn) {
   const {row, turn, hours} = hovered, [color] = looks[row.source.service], top = row.y + (row.height - bar) / 2, x = place(hours, v), left = place(turn.start, v);
   parts.push(frame(left, top, place(turn.end, v) - 3 - left, bar, `fill="none" stroke="${color}" stroke-width="2"`), line(x, top, x, top + bar, 'stroke="#20211f" stroke-opacity=".7"'));
   if (hours <= 0) parts.push(`<circle cx="${x.toFixed(1)}" cy="${(top + bar * (1 - remaining(turn, hours) / 100)).toFixed(1)}" r="3.5" fill="#20211f"/>`);
  }
  svg.setAttribute('viewBox', `0 0 ${width} ${height}`);
  svg.setAttribute('width', width); svg.setAttribute('height', height);
  svg.innerHTML = `<defs>${defs.join('')}</defs>${parts.join('')}`;
  host.closest('[data-timeline]')?.toggleAttribute('data-away', state.scale !== 1 || Math.abs(state.shift * v.unit) >= 1);
 }
 let waiting = false;
 function redraw() { if (waiting) return; waiting = true; requestAnimationFrame(() => { waiting = false; draw(); }); }

 // MARK: Moving
 let motion = 0, moving = false;
 function hold() { motion++; moving = false; spotlight = false; }
 function animate(duration, step) {
  hold();
  if (reduced.matches) { step(1); redraw(); return; }
  const run = motion, began = performance.now();
  moving = true;
  (function tick(time) {
   if (run !== motion) return;
   const progress = clamp((time - began) / duration, 0, 1);
   step(1 - (1 - progress) ** 3); redraw();
   if (progress < 1) requestAnimationFrame(tick); else moving = false;
  })(began);
 }
 function move(points) { state.shift += points / view().unit; settle(); redraw(); }
 // The moment under the fingers stays where it is.
 function zoom(factor, x = place(0, view())) {
  const next = limited(state.scale * factor);
  if (next === state.scale) return;
  const fixed = moment(x, view());
  state.scale = next;
  const v = view();
  state.shift = x / v.unit + v.first - fixed; settle(); redraw();
 }
 function glide(points) {
  points = clamp(points, -size.width * .8, size.width * .8);
  const from = state.shift, v = view(), to = clamp(from + points / v.unit, v.least, v.most);
  animate(450, progress => { state.shift = from + (to - from) * progress; });
 }
 function zoomSmoothly(factor) {
  hide();
  const from = Math.log(state.scale), to = Math.log(limited(state.scale * factor)), middle = place(0, view()), x = middle > 0 && middle < size.width ? middle : size.width / 2;
  animate(300, progress => zoom(Math.exp(from + (to - from) * progress) / state.scale, x));
 }
 function home() {
  hide();
  const scale = Math.log(state.scale), {shift} = state;
  animate(400, progress => { state.scale = progress < 1 ? Math.exp(scale * (1 - progress)) : 1; state.shift = shift * (1 - progress); settle(); });
  spotlight = Boolean(note);
 }

 // MARK: The floating card
 const remaining = (turn, hours) => { const index = (hours - turn.start) / turn.step, low = clamp(Math.floor(index), 0, turn.points.length - 1), high = Math.min(low + 1, turn.points.length - 1); return turn.points[low] + (turn.points[high] - turn.points[low]) * clamp(index - low, 0, 1); };
 const titled = source => [source.title, source.name || ''];
 const fiveLines = source => ({source, state: t('5-hour quota'), lines: [[t('Remaining'), `${source.five}%`], source.fiveReset === undefined ? [t('Not started')] : [t('Until reset'), `${countdown(source.fiveReset)} · ${clock(at(source.fiveReset))}`]]});
 const creditLines = source => ({source, state: t('Reset credits'), lines: source.cards.map((hours, index) => [`${index + 1} · ${countdown(hours)}`, stamp(hours)])});
 function turnLines(source, turn, hours) {
  const running = turn.end > 0, lines = [[t(running ? 'Remaining' : 'Left at the end'), `${Math.round(running ? source.left : turn.points.at(-1))}%`]];
  if (source.logs && turn.tokens) lines.push([t('API equivalent'), `≈ $${turn.usd.toFixed(2)}`], [t('Tokens on this Mac'), (turn.estimated ? '≈ ' : '') + tokens(turn.tokens)]);
  if (hours < -1) lines.push([t(`Left at ${stamp(hours)}`), `${Math.round(remaining(turn, hours))}%`]);
  if (running && source.empty !== undefined) lines.push([t(`At this pace, the limit runs out around ${stamp(source.empty)}.`)]);
  return {source, state: t(running ? 'This cycle' : 'Ended'), range: `${stamp(turn.start)} – ${stamp(turn.end)}`, lines};
 }
 function show(row, content, anchor) {
  const [title, name] = titled(content.source), head = make('p', 'timeline-card-title');
  head.append(make('b', '', title), ' ', make('em', '', name), make('span', '', [content.source.plan, content.state].filter(Boolean).join(' · ')));
  card.replaceChildren(head);
  if (content.range) card.append(make('p', 'timeline-card-range', content.range));
  for (const [label, value] of content.lines) { const line = make('p', value === undefined ? 'timeline-card-note' : ''); line.append(make('span', '', label)); if (value !== undefined) line.append(make('strong', '', value)); card.append(line); }
  card.hidden = false;
  if (spotlight) { spotlight = false; redraw(); }
  const box = host.getBoundingClientRect(), middle = typeof anchor === 'number' ? plot.offsetLeft + anchor : anchor.getBoundingClientRect().left - box.left + anchor.offsetWidth / 2;
  const below = row.y + row.height / 2 < size.height * .5;
  card.style.left = `${clamp(middle - card.offsetWidth / 2, 0, host.clientWidth - card.offsetWidth)}px`;
  card.style.top = `${below ? row.y + row.height + 2 : row.y - card.offsetHeight - 2}px`;
 }
 function hide() { card.hidden = true; if (hovered) { hovered = null; redraw(); } }
 function rest(x, y) {
  if (moving) return;
  const v = view(), hours = moment(x, v), row = rows.find(entry => entry.source && y >= entry.y && y < entry.y + entry.height);
  if (!row || x < 0 || x > size.width) return hide();
  const {source} = row;
  if ((source.cards || []).some(card => Math.abs(place(card, v) - x) <= 11)) { hovered = null; redraw(); return show(row, creditLines(source), x); }
  const turn = source.turns.findLast(entry => entry.start <= hours && entry.end >= hours);
  if (!turn) return hide();
  hovered = {row, turn, hours}; redraw(); show(row, turnLines(source, turn, hours), x);
 }

 // MARK: Mouse, fingers, trackpad and keys
 const pointers = new Map();
 let grabbed = null, pinched = 0;
 const local = event => { const box = plot.getBoundingClientRect(); return [event.clientX - box.left, event.clientY - box.top]; };
 const spread = () => { const [a, b] = [...pointers.values()]; return Math.max(20, Math.hypot(a[0] - b[0], a[1] - b[1])); };
 plot.addEventListener('pointerdown', event => {
  if (event.button) return;
  pointers.set(event.pointerId, local(event)); hold();
  if (pointers.size === 1) grabbed = {x: local(event)[0], begun: local(event)[0], time: event.timeStamp, speed: 0, moved: false};
  else if (pointers.size === 2) { pinched = spread(); grabbed = null; hide(); }
 });
 plot.addEventListener('pointermove', event => {
  const [x, y] = local(event);
  if (!pointers.has(event.pointerId)) { if (event.pointerType === 'mouse') rest(x, y); return; }
  pointers.set(event.pointerId, [x, y]);
  if (pointers.size === 2) { const next = spread(), [a, b] = [...pointers.values()]; zoom(next / pinched, (a[0] + b[0]) / 2); pinched = next; return; }
  if (!grabbed) return;
  if (!grabbed.moved && Math.abs(x - grabbed.begun) < 5) return;
  if (!grabbed.moved) { grabbed.moved = true; grabbed.x = x; plot.setPointerCapture(event.pointerId); host.classList.add('is-dragged'); hide(); }
  const passed = Math.max(1, event.timeStamp - grabbed.time);
  grabbed.speed = grabbed.speed * .6 + (x - grabbed.x) / passed * .4;
  move(x - grabbed.x); grabbed.x = x; grabbed.time = event.timeStamp;
 });
 function release(event) {
  if (!pointers.delete(event.pointerId)) return;
  const held = grabbed; grabbed = null; host.classList.remove('is-dragged');
  if (!held || event.type === 'pointercancel') return;
  if (!held.moved) { if (event.pointerType !== 'mouse') rest(...local(event)); return; }
  if (event.timeStamp - held.time < 80 && Math.abs(held.speed) > .15) glide(held.speed * 220);
 }
 for (const type of ['pointerup', 'pointercancel']) plot.addEventListener(type, release);
 plot.addEventListener('pointerleave', event => { if (event.pointerType === 'mouse' && !pointers.size) hide(); });
 document.addEventListener('pointerdown', event => { if (!plot.contains(event.target)) hide(); });
 // Left alone at its usual place, the chart points at the early end again.
 host.addEventListener('pointerleave', event => { if (event.pointerType === 'mouse' && !pointers.size && note && !host.closest('[data-away]')) { spotlight = true; redraw(); } });
 // Sideways scrolling moves the axis and pinching zooms it. Everything else scrolls the page.
 plot.addEventListener('wheel', event => {
  const [x] = local(event);
  if (event.ctrlKey) { event.preventDefault(); hide(); hold(); zoom(Math.exp(-event.deltaY * .01), x); return; }
  if (Math.abs(event.deltaX) <= Math.abs(event.deltaY)) return;
  event.preventDefault(); hide(); hold(); move(-event.deltaX * (event.deltaMode ? 16 : 1));
 }, {passive: false});
 // Safari tells pinches on a trackpad this way.
 let gesture = 1;
 plot.addEventListener('gesturestart', event => { event.preventDefault(); gesture = 1; hide(); hold(); });
 plot.addEventListener('gesturechange', event => { event.preventDefault(); if (pointers.size > 1) return; zoom(event.scale / gesture, local(event)[0]); gesture = event.scale; });
 plot.addEventListener('keydown', event => {
  const act = {ArrowLeft: () => glide(size.width / 5), ArrowRight: () => glide(-size.width / 5), '+': () => zoomSmoothly(1.5), '=': () => zoomSmoothly(1.5), '-': () => zoomSmoothly(1 / 1.5), Home: home, Escape: hide}[event.key];
  if (!act || event.metaKey || event.ctrlKey || event.altKey) return;
  if (event.key !== 'Escape') { event.preventDefault(); hide(); }
  act();
 });
 host.closest('[data-timeline]')?.addEventListener('click', event => {
  const action = event.target.closest('[data-timeline-action]')?.dataset.timelineAction;
  if (action === 'closer') zoomSmoothly(1.6); else if (action === 'farther') zoomSmoothly(1 / 1.6); else if (action === 'home') home();
 });
 new ResizeObserver(() => { if (host.clientWidth && plot.clientWidth !== size?.width) { measure(); state.scale = limited(state.scale); settle(); draw(); } }).observe(host);
 measure(); draw();
 // The words are higher or lower once their font is there.
 document.fonts?.ready.then(() => { measure(); draw(); });
})();

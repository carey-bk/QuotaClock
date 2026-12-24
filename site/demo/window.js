// The app's window on the laptop: overview and account pages. Cards follow Sources/QuotaClockApp (OverviewView, SourceDetailView).
const pages = [], showPage = page => pages.forEach(go => go(page));
/** Every replica opens accounts in this one window, wherever it stands on the page. */
function openAccount(page) {
 showPage(page);
 document.querySelector(phone.matches ? '[data-closeup]' : '[data-macbook]')?.scrollIntoView({behavior: reduced.matches ? 'auto' : 'smooth', block: 'center'});
}

/** A curve through all points that never swings past them. */
function smooth(points) {
 const slopes = points.slice(1).map((point, index) => (point[1] - points[index][1]) / (point[0] - points[index][0]));
 const tangents = points.map((_, index) => { const before = slopes[index - 1], after = slopes[index]; return before === undefined ? after : after === undefined ? before : before * after <= 0 ? 0 : 2 * before * after / (before + after); });
 return points.map(([x, y], index) => { if (!index) return `M${x.toFixed(1)} ${y.toFixed(1)}`; const [px, py] = points[index - 1], third = (x - px) / 3; return `C${(px + third).toFixed(1)} ${(py + tangents[index - 1] * third).toFixed(1)} ${(x - third).toFixed(1)} ${(y - tangents[index] * third).toFixed(1)} ${x.toFixed(1)} ${y.toFixed(1)}`; }).join('');
}

/** The window on the laptop's desktop. `near` is the window alone, laid out for the width of a phone, where the one on the laptop is a picture. `desk` is the large display of the opening. */
function mainWindow(host, near, desk) {
 const section = host.closest('section');
 const mac = make('div', 'q-mac'), top = menuBar(world, 'QuotaClock'), holder = make('div', 'q-holder is-closed'), frame = make('div', near ? 'q-window' : 'q-window has-side'), again = make('button', 'q-again'), notice = make('p', 'q-notice');
 const side = make('aside', 'q-side'), page = make('div', 'q-page'), head = make('header', 'q-head'), scroll = make('div', 'q-scroll'), sheet = make('div', 'q-sheet'), tip = make('div', 'q-tip');
 const state = {page: 'overview', unit: 'tokens', range: 1, days: 182, models: 30, own: 7, span: 'week', turn: 0, unfolded: false, info: null, busy: false};
 const panel = menuPanel(world, {open: target => { panelOpen(false); showPage(target); }, quit: () => { panelOpen(false); shut(true); }});
 again.type = 'button'; again.hidden = true;
 again.innerHTML = `<img src="${root}assets/app-icon.png" width="84" height="84" alt=""><span>${t('Open QuotaClock again')}</span>`;
 notice.setAttribute('role', 'status'); sheet.hidden = tip.hidden = true;
 scroll.tabIndex = 0; scroll.setAttribute('role', 'region');
 holder.append(panel.node); holder.inert = true;
 page.append(head, scroll); frame.append(side, page, sheet, notice); mac.append(make('i', 'q-notch'), top.node, frame, again, holder);
 host.replaceChildren(mac);

 // MARK: Moving about
 function go(target) {
  shut(false);
  if (target === 'settings') return tell();
  const moved = state.page !== target, beside = near && frame.classList.contains('has-side');
  if (beside) frame.classList.remove('has-side');
  if (moved) Object.assign(state, {page: target, turn: 0, unfolded: false, info: null, span: 'week'});
  if (moved || beside) draw();
  if (moved) scroll.scrollTop = 0;
 }
 pages.push(go);
 function shut(closed) { frame.classList.toggle('is-shut', closed); frame.inert = closed; again.hidden = !closed; if (closed) again.focus({preventScroll: true}); }
 again.addEventListener('click', () => { shut(false); scroll.focus({preventScroll: true}); });
 function panelOpen(open) { holder.classList.toggle('is-closed', !open); holder.inert = !open; top.button.setAttribute('aria-expanded', String(open)); }
 top.button.addEventListener('click', () => panelOpen(holder.classList.contains('is-closed')));
 mac.addEventListener('pointerdown', event => { if (!holder.contains(event.target) && !top.node.contains(event.target)) panelOpen(false); });
 let telling = 0;
 function tell(text = 'This part is only in the app itself. Download QuotaClock to use it.') { notice.textContent = t(text); notice.classList.add('is-shown'); clearTimeout(telling); telling = setTimeout(() => notice.classList.remove('is-shown'), 3200); }

 // MARK: Pieces
 const other = () => state.unit === 'usd' ? 'tokens' : 'usd';
 const pair = (entry, whole = 100) => `${show(entry, state.unit, whole)} · ${show(entry, other(), whole)}`;
 const second = entry => other() === 'usd' ? `≈ ${dollars(entry.usd)}` : tokens(entry.tokens);
 const pills = (name, values, now) => `<span class="q-pills" role="group">${values.map(([value, text]) => `<button type="button" data-do="set" data-name="${name}" data-value="${value}" data-key="${name}-${value}" aria-pressed="${value === now}">${text}</button>`).join('')}</span>`;
 const spans = () => [[1, t('Today')], [7, t('7 days')], [30, t('30 days')]];
 const about = (key, text) => `<span class="q-about"><button type="button" class="q-info" data-do="info" data-key="info-${key}" data-value="${key}" aria-expanded="${state.info === key}" aria-label="${t('About these figures')}">${icon('info')}</button>${state.info === key ? `<span class="q-pop">${t(text)}</span>` : ''}</span>`;
 const card = (kind, name, tools, body) => `<section class="q-card ${kind}" ${kind === 'q-axis' ? 'data-timeline' : ''}><p class="q-card-title">${name}${tools}</p>${body}</section>`;
 function compared(service, span) {
  const now = used(service, span - 1), before = used(service, span === 1 ? 7 : 2 * span - 1, span === 1 ? 1 : span), base = span === 1 ? before[state.unit] / 7 : before[state.unit], share = Math.round(now[state.unit] / base * 100);
  const earlier = span === 1 ? t('Yesterday %@', pair(used(service, 1, 1))) : t('Previous %1$d days %2$@', span, pair(before));
  return `<div class="q-compared"><p>${earlier}</p>${bar(share)}<p>${span === 1 ? t('%d%% of the 7-day average', share) : t('%1$d%% of the previous %2$d days', share, span)}</p></div>`;
 }
 const big = entry => `<p class="q-big"><b>${show(entry, state.unit)}</b><span>${second(entry)}</span></p>`;
 const makers = {'claude-code': 'claude', codex: 'codex', antigravity: 'gemini'};
 function modelRows(service, span, count, mixed) {
  const found = ranked(service, span - 1, state.unit).slice(0, count), most = found[0]?.[state.unit] || 1;
  return found.map(model => `<div class="q-model-row"><p>${mark(makers[model.service])}<span>${model.name}</span><b>${show(model, state.unit, 100)}</b><small>${show(model, other(), 100)}</small></p>${bar(model[state.unit] / most * 100, `style="--tint:${mixed ? membersOf(model.service)[0].ink : 'color-mix(in srgb,currentColor 50%,transparent)'}"`)}</div>`).join('') || `<p class="q-none">${t('No records')}</p>`;
 }

 // MARK: Overview
 const active = services.filter(service => used(service, 0, 0).tokens || used(service, 29).tokens);
 function usageCard() {
  const span = state.range, now = used(null, span - 1), rows = active.map(service => ({service, ...used(service, span - 1)})).sort((a, b) => b[state.unit] - a[state.unit]), most = rows[0][state.unit];
  let middle, facts;
  const best = ranked(null, 0, state.unit)[0], fact = (name, value) => `<span>${name} <b>${value}</b></span>`;
  if (span === 1) {
   const days = daily(null, 14), high = Math.max(...days.map(entry => entry[state.unit])), points = days.map((entry, index) => [4 + index * 146 / 13, 80 - entry[state.unit] / high * 74]);
   middle = `<div class="q-services">${rows.map(row => `<div><p><span>${membersOf(row.service)[0].title}</span><b>${show(row, state.unit, 100)}</b><small>${show(row, other(), 100)}</small></p>${bar(row[state.unit] / most * 100, `style="--tint:${membersOf(row.service)[0].ink}"`)}</div>`).join('')}</div>
   <div class="q-curve" data-curve='${JSON.stringify(points.map(point => point.map(Math.round)))}'><svg viewBox="0 0 154 84" aria-hidden="true"><path class="area" d="${smooth(points)}L150 82L4 82Z"/><path d="${smooth(points)}"/><circle r="3" cx="${points[13][0]}" cy="${points[13][1]}"/></svg><p>${t('Last %d days', 14)}</p></div>`;
   const today = new Date(opened).getDate();
   facts = fact(t('This month'), pair(used(null, today - 1))) + fact(t('Most used today'), `${best.name} ${show(best, state.unit)}`) + fact(t('Read from cache'), '91%');
  } else {
   const days = daily(null, span), top = days.reduce((a, b) => b[state.unit] > a[state.unit] ? b : a);
   middle = `<div class="q-stacked"><div data-stack>${days.map(entry => `<i data-ago="${entry.ago}">${rows.map(row => `<b style="height:${used(row.service, entry.ago, entry.ago)[state.unit] / top[state.unit] * 100}%;--tint:${membersOf(row.service)[0].ink}"></b>`).join('')}</i>`).join('')}</div><p class="q-ends"><span>${day(ago(span - 1))}</span><span>${t('Today')}</span></p><p class="q-legend">${rows.map(row => `<span><i style="background:${membersOf(row.service)[0].ink}"></i>${membersOf(row.service)[0].title} <b>${show(row, state.unit, 100)}</b></span>`).join('')}</p></div>`;
   facts = fact(t('Daily average'), pair({tokens: now.tokens / span, usd: now.usd / span})) + fact(t('Busiest day'), `${day(ago(top.ago))} · ${show(top, state.unit, 100)}`) + fact(t('Read from cache'), '91%');
  }
  return card('q-usage', t('Usage'), about('usage', 'Counted from the logs on this Mac: input, output and cache. Ordinary desktop chats are not included.') + pills('range', spans(), span), `<div class="q-usage-body"><div>${big(now)}${compared(null, span)}</div>${middle}</div><p class="q-facts-line">${facts}</p>`);
 }
 function squares(wide) {
  const count = state.days, height = 114, gap = .16;
  const plan = range(12).map(index => { const rows = index + 3, columns = Math.ceil(count / rows), x = wide / (columns - gap), y = height / (rows - gap); return {rows, columns, x, y, skew: Math.abs(Math.log(x / y))}; }).reduce((a, b) => b.skew < a.skew ? b : a);
  const days = daily(null, count), known = days.map(entry => entry[state.unit]).filter(Boolean).sort((a, b) => a - b), peak = known[Math.floor(known.length * .95)] || 1, empty = plan.rows * plan.columns - count;
  let month = null, last = -99; const names = [], cells = days.map((entry, index) => {
   const place = index + empty, x = Math.floor(place / plan.rows) * plan.x, y = place % plan.rows * plan.y, share = entry[state.unit] / peak, date = ago(entry.ago);
   if (date.getMonth() !== month) { if (month !== null && x - last > 30 && x < wide - 24) { names.push(`<text x="${x.toFixed(1)}" y="${height + 14}">${language === 'en' ? date.toLocaleDateString('en-US', {month: 'short'}) : `${date.getMonth() + 1}月`}</text>`); last = x; } month = date.getMonth(); }
   const box = `data-ago="${entry.ago}" x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${(plan.x * (1 - gap)).toFixed(1)}" height="${(plan.y * (1 - gap)).toFixed(1)}" rx="${Math.min(3, plan.x * .2).toFixed(1)}"`;
   return entry.ago >= recorded ? `<rect ${box} class="is-before"/>` : `<rect ${box} opacity="${!entry[state.unit] ? .06 : share < .12 ? .22 : share < .35 ? .42 : share < .68 ? .64 : .9}"/>`;
  });
  return `<svg class="q-squares" data-squares viewBox="0 0 ${wide} ${height + 18}" width="${wide}" height="${height + 18}" aria-hidden="true">${cells.join('')}${names.join('')}</svg>`;
 }
 function activityCard(wide) {
  const days = daily(null, state.days).filter(entry => entry.ago < recorded), busy = days.filter(entry => entry.tokens).length, best = days.reduce((a, b) => b[state.unit] > a[state.unit] ? b : a);
  let streak = 0, longest = 0; for (const entry of days) { streak = entry.tokens ? streak + 1 : 0; longest = Math.max(longest, streak); }
  const fact = (name, value) => `<span>${name} <b>${value}</b></span>`;
  return card('q-activity', t('Daily activity'), pills('days', [[60, t('%d days', 60)], [182, t('Half a year')], [365, t('1 year')]], state.days), `${squares(wide)}<p class="q-habits">${fact(t('Days used'), t('%d of %d', busy, days.length))}${fact(t('Longest streak'), t('%d days', longest))}${fact(t('Total'), pair(used(null, state.days - 1)))}${fact(t('Busiest day'), `${day(ago(best.ago))} · ${show(best, state.unit, 100)}`)}</p>`);
 }
 const modelInfo = 'Counted from the logs on this Mac. Use on other devices does not name its models.';
 function overview(wide) {
  const half = near ? wide - 28 : (wide - 12) / 2 - 28;
  return `${usageCard()}${card('q-axis', t('Quotas and cycles'), about('axis', 'Swipe sideways or drag the bars to see earlier weeks. Pinch with two fingers to see more or fewer days.') + `<button type="button" class="q-home" data-do="home">${t('Restore default')}</button>`, '<div data-axis></div>')}
  <div class="q-halves">${activityCard(Math.floor(half))}${card('q-models', t('Top models'), about('models', modelInfo) + pills('models', spans(), state.models), modelRows(null, state.models, 5, true))}</div>`;
 }

 // MARK: An account
 function turnsOf(source) {
  const short = state.span === 'five' && source.fiveTurns.length, list = short ? source.fiveTurns : source.turns, week = source.turns.at(-1);
  return {short, list: list.map(turn => {
   const left = turn.points.at(-1), took = Math.round(100 - left);
   return short && source.logs ? {...turn, took, tokens: week.tokens / (100 - source.left) * took * .16, usd: week.usd / (100 - source.left) * took * .16, estimated: turn.end < 0} : {...turn, took};
  }).reverse()};
 }
 function turnChart(source, turn, short, wide) {
  const height = 138, left = 35, base = 116, right = wide - 4, over = 8, x = hours => left + (hours - turn.start) / (turn.end - turn.start) * (right - left), y = value => over + (1 - value / 100) * (base - over);
  const until = Math.min(turn.end, 0), points = turn.points.map((value, index) => [x(Math.min(until, turn.start + index * turn.step)), y(value)]), path = points.map(point => point.map(value => value.toFixed(1)).join(' ')).join('L'), running = turn.end > 0, [ex, ey] = points.at(-1);
  const ticks = [], date = at(turn.start); date.setMinutes(0, 0, 0); if (!short) date.setHours(0);
  for (let index = 0; index < 60; index++) { if (short) date.setHours(date.getHours() + 1); else date.setDate(date.getDate() + 1); const hours = (date - opened) / 36e5; if (hours > turn.end) break; const place = x(hours); if (place > left + 8 && place < right - 10) ticks.push(`<text x="${place.toFixed(1)}" y="${height - 6}" text-anchor="middle">${short ? clock(date) : day(date)}</text>`); }
  let ahead = '', words = `${t('Left at the end')} ${Math.round(100 - turn.took)}%`;
  if (running) {
   const now = 100 - turn.took, leads = source.empty !== undefined && !short ? {hours: source.empty, left: 0, empty: true} : pace(now, -turn.start, turn.end);
   ahead = `<path class="ahead" d="M${ex.toFixed(1)} ${ey.toFixed(1)}L${x(leads.hours).toFixed(1)} ${y(leads.left).toFixed(1)}"/><circle class="goal" r="2.5" cx="${x(leads.hours).toFixed(1)}" cy="${y(leads.left).toFixed(1)}"/><circle r="4" cx="${ex.toFixed(1)}" cy="${ey.toFixed(1)}"/><text class="figure" x="${(ex + (ex > right - 60 ? -8 : 8)).toFixed(1)}" y="${(ey - (ex > right - 60 ? 16 : 6)).toFixed(1)}" ${ex > right - 60 ? 'text-anchor="end"' : ''}>${Math.round(now)}%</text>`;
   words = `${t('At the current pace')} · ${leads.empty ? t('Runs out around %@', stamp(leads.hours)) : t('About %@ left at reset', `${Math.round(leads.left)}%`)}`;
  }
  return `<div class="q-turn" data-turn><svg viewBox="0 0 ${wide} ${height}" width="${wide}" height="${height}" aria-hidden="true">${[100, 50, 0].map(value => `<path class="rule" d="M${left} ${y(value)}H${right}"/><text x="${left - 8}" y="${y(value) + 3.5}" text-anchor="end">${value}%</text>`).join('')}<path class="area" d="M${path}L${ex.toFixed(1)} ${base}L${left} ${base}Z"/><path class="line" d="M${path}"/>${ahead}${ticks.join('')}<g class="hand"></g></svg></div><p class="q-pace ${running ? '' : 'is-past'}">${words}</p>`;
 }
 function cyclesCard(source, wide) {
  const {short, list} = turnsOf(source), index = Math.min(state.turn, list.length - 1), shown = state.unfolded ? list : list.slice(0, 4), unit = state.unit === 'usd' ? ['usd', 'tokens'] : ['tokens', 'usd'];
  const names = {tokens: t('Tokens on this Mac'), usd: t('API equivalent')}, dates = turn => short ? `${stamp(turn.start)} – ${clock(at(turn.end))}` : `${day(at(turn.start))} – ${day(at(turn.end))}`;
  const figure = (turn, kind) => !turn.tokens ? '—' : kind === 'usd' ? dollars(turn.usd) : (turn.estimated ? '≈ ' : '') + tokens(turn.tokens);
  return card('q-cycles', t('Cycles'), about('cycles', 'What was left of the quota during a cycle. Dotted stretches have no records. Costs are estimated from the logs on this Mac with public API rates.') + (source.alone ? '' : pills('span', [['five', t('5H')], ['week', t('Weekly')]], state.span)),
   `${turnChart(source, list[index], short, wide)}<div class="q-turns ${source.logs ? '' : 'is-plain'}"><p class="q-turn-heads"><span></span><i></i><span>${t('Used')}</span>${source.logs ? unit.map(kind => `<span>${names[kind]}</span>`).join('') : ''}</p>${shown.map((turn, place) => `<button type="button" data-do="turn" data-value="${place}" data-key="turn-${place}" aria-pressed="${place === index}"><span>${dates(turn)}${turn.end > 0 ? ` <small>${t('This cycle')}</small>` : ''}</span>${bar(turn.took)}<b>${turn.took}%</b>${source.logs ? unit.map(kind => `<b>${figure(turn, kind)}</b>`).join('') : ''}</button>`).join('')}${list.length > 4 ? `<button type="button" class="q-unfold ${state.unfolded ? 'is-open' : ''}" data-do="unfold" data-key="unfold">${state.unfolded ? t('Show fewer') : t('%d earlier cycles', list.length - 4)}${icon('chevron')}</button>` : ''}</div>`);
 }
 function account(source, wide) {
  const five = source.five, featured = world.state.hero === source.id, codex = source.service === 'codex', current = world.state.current === source.id;
  const quota = (value, name, hours) => `<div><p class="q-quota-name">${name}</p><p class="q-quota"><b class="${tone(value)}">${value}%</b>${hours ? `<span>${t('Resets in %@', countdown(hours))}<small>${at(hours).getDate() === new Date().getDate() ? clock(at(hours)) : stamp(hours)}</small></span>` : ''}</p>${bar(value)}</div>`;
  const header = `<section class="q-card q-account"><div class="q-account-head">${mark(source.file)}<div><p class="q-account-name">${named(source)}</p><p>${[source.label, source.plan].filter(Boolean).join(' · ')}</p></div>${source.cards ? `<span class="q-ticket-hold"><button type="button" class="q-ticket" data-do="info" data-value="credits" data-key="info-credits" aria-expanded="${state.info === 'credits'}" aria-label="${t('Reset credits')}: ${source.cards.length}">${source.cards.length}</button><span class="q-pop is-credits" ${state.info === 'credits' ? '' : 'data-hover'}><b>${t('Reset credits')}</b>${source.cards.map((hours, index) => `<span><i>${index + 1} · ${countdown(hours)}</i>${stamp(hours)}</span>`).join('')}</span></span>` : ''}${codex && current ? `<span class="q-signed">${icon('check')}${t('Signed in')}</span>` : ''}<span class="q-room"></span>${featured ? `<span class="q-featured">${icon('star', 'is-full')}${t('Featured')}</span>` : `<button type="button" class="q-button" data-do="feature" data-key="feature">${icon('star')}${t('Feature')}</button>`}${codex && !current ? `<button type="button" class="q-button" data-do="switch" data-key="switch">${icon('swap')}${t('Switch to This Account')}</button>` : ''}</div>
   <div class="q-quotas">${source.alone ? quota(source.left, t('Weekly quota'), source.reset) : quota(five, t('5-hour quota'), five < 100 && source.fiveReset) + quota(source.left, t('Weekly quota'), source.reset)}</div></section>`;
  let rest = '';
  if (source.usage && codex) rest = card('q-sums', t('Usage'), '', `<p class="q-facts-line">${`<span>${t('All time')} <b>${tokens(source.usage.total)}</b></span><span>${t('Peak day')} <b>${tokens(source.usage.peak)}</b></span>`}</p>`);
  else if (source.logs) {
   const days = daily(source.service, 30), high = Math.max(...days.map(entry => entry[state.unit]));
   rest = `<div class="q-halves">${card('q-own', t('Usage'), about('own', 'Counted from the logs on this Mac: input, output and cache. Ordinary desktop chats are not included.') + pills('own', spans(), state.own), `${big(used(source.service, state.own - 1))}${compared(source.service, state.own)}<div class="q-days" data-stack>${days.map(entry => `<i data-ago="${entry.ago}" class="${entry.ago < state.own ? 'is-in' : ''}"><b style="height:${Math.max(2, entry[state.unit] / high * 100)}%"></b></i>`).join('')}</div><p class="q-ends"><span>${day(ago(29))}</span><span>${t('Today')}</span></p>`)}${card('q-models', `${t('Top models')} <small>${t(state.own === 1 ? 'Today' : `${state.own} days`)}</small>`, about('models', modelInfo), modelRows(source.service, state.own, 5, false))}</div>`;
  }
  return `${header}${cyclesCard(source, wide - 28)}${rest}<footer class="q-end"><span>${t('Updated just now')}</span><button type="button" class="q-button" data-do="only" data-key="own-settings">${icon('sliders')}${t('Source Settings')}</button></footer>`;
 }

 // MARK: Drawing
 let axis = null, signedIn = null;
 function axisCard() {
  const place = scroll.querySelector('[data-axis]'); if (!place) return;
  if (!axis || signedIn !== world.state.current) {
   signedIn = world.state.current; axis = make('div', 'timeline-chart is-compact');
   place.replaceWith(axis); axis.chart = timeline(axis, {compact: !near, open: showPage});
  } else { place.replaceWith(axis); axis.closest('.q-axis').toggleAttribute('data-away', axis.wasAway); }
 }
 const sideCell = value => `<span class="q-cell"><b class="${tone(value)}">${value}%</b>${bar(value)}</span>`;
 const sideButton = `<button type="button" class="q-round" data-do="side" data-key="side" aria-label="${t('Sidebar')}">${icon('sidebar')}</button>`;
 function sidebar() {
  side.inert = !frame.classList.contains('has-side');
  const row = (source, grouped) => `<button type="button" class="q-side-row" data-do="go" data-value="${source.id}" data-key="side-${source.id}" ${state.page === source.id ? 'aria-current="page"' : ''}><span class="q-badge">${grouped ? world.state.current === source.id ? icon('check') : '' : mark(source.file)}</span><span class="q-who"><b>${grouped ? `<em>${source.name}</em>` : named(source)}</b><small>${source.label}</small></span>${source.alone ? '<span class="q-cell"></span>' : sideCell(world.five(source))}${sideCell(source.left)}</button>`;
  rewrite(side, `<div class="q-lights"><button type="button" data-do="shut" data-key="shut" aria-label="${t('Close window')}"></button><button type="button" data-do="shut" data-key="hide" aria-label="${t('Minimize window')}"></button><button type="button" data-do="full" data-key="full" aria-label="${t('Zoom window')}"></button>${sideButton}</div>
  <nav><button type="button" class="q-side-row is-first" data-do="go" data-value="overview" data-key="side-overview" ${state.page === 'overview' ? 'aria-current="page"' : ''}>${icon('grid')}<span class="q-who"><b>${t('Overview')}</b></span></button>
  <p class="q-side-heads"><span>${t('Sources')}</span><span>${t('5H')}</span><span>${t('WEEKLY')}</span></p>${services.map(service => { const members = membersOf(service); return `<div>${members.length > 1 ? `<p class="q-side-group">${mark(members[0].file)}<b>${members[0].title}</b></p>${members.map(source => row(source, true)).join('')}` : row(members[0], false)}</div>`; }).join('')}</nav>
  <footer><button type="button" data-do="only" data-key="add">${icon('plus')}${t('Add Service')}</button><button type="button" data-do="only" data-key="settings">${icon('gear')}${t('Settings')}</button></footer>`);
 }
 function draw() {
  tip.hidden = true;
  const source = state.page === 'overview' ? null : sourceOf(state.page), wide = Math.max(220, frame.clientWidth - (near ? 24 : frame.classList.contains('has-side') ? 263 + 44 : 44)), kept = scroll.scrollTop, name = source ? source.full : t('Overview');
  sidebar();
  rewrite(head, `${frame.classList.contains('has-side') ? '' : sideButton}<b class="q-head-name">${name}</b><span class="q-switcher" role="group" aria-label="${t('Unit')}"><button type="button" data-do="set" data-name="unit" data-value="tokens" data-key="unit-tokens" aria-pressed="${state.unit === 'tokens'}">${t('Tokens')}</button><button type="button" data-do="set" data-name="unit" data-value="usd" data-key="unit-usd" aria-pressed="${state.unit === 'usd'}">${t('Cost')}</button></span><button type="button" class="q-round" data-do="refresh" data-key="refresh" aria-label="${t('Refresh')}">${state.busy ? spinner : icon('refresh')}</button>`);
  if (axis?.isConnected) { axis.wasAway = axis.closest('.q-axis').hasAttribute('data-away'); axis.remove(); }
  rewrite(scroll, `<div class="q-content">${source ? account(source, wide) : overview(wide)}</div>`);
  scroll.firstChild.append(tip); scroll.setAttribute('aria-label', name); scroll.scrollTop = kept;
  if (!source) axisCard();
  tabs(source);
 }

 // MARK: Acting
 const numbers = {range: Number, days: Number, models: Number, own: Number};
 const acts = {
  go: value => showPage(value), shut: () => shut(true), only: () => tell(),
  full: () => { frame.classList.toggle('is-full'); draw(); },
  side: () => { frame.classList.toggle('has-side'); draw(); mac.querySelector(frame.classList.contains('has-side') ? '.q-side [data-key=side]' : '.q-head [data-key=side]').focus({preventScroll: true}); },
  set: (value, node) => { const {name} = node.dataset; state[name] = numbers[name]?.(value) ?? value; if (name === 'span') state.turn = 0; draw(); },
  info: value => { state.info = state.info === value ? null : value; draw(); },
  turn: value => { state.turn = Number(value); draw(); },
  unfold: () => { state.unfolded = !state.unfolded; if (!state.unfolded) state.turn = Math.min(state.turn, 3); draw(); },
  feature: () => world.set({hero: state.page}), home: () => axis.chart.home(),
  refresh: async () => { if (state.busy) return; state.busy = true; draw(); await pause(1100); state.busy = false; draw(); },
  switch: () => ask(state.page)
 };
 frame.addEventListener('click', event => {
  const node = event.target.closest('[data-do]');
  if (node && !sheet.contains(node)) return acts[node.dataset.do]?.(node.dataset.value, node);
  if (state.info && !event.target.closest('.q-pop')) { state.info = null; draw(); }
 });
 frame.addEventListener('keydown', event => { if (event.key === 'Escape') { if (!sheet.hidden && !state.switching) close(); else if (state.info) { state.info = null; draw(); } } });
 let back = null;
 function close() { sheet.hidden = true; page.inert = side.inert = false; scroll.querySelector(`[data-key="${back}"]`)?.focus({preventScroll: true}); }
 function ask(id) {
  const {name} = sourceOf(id); back = 'switch';
  sheet.innerHTML = `<div role="alertdialog" aria-modal="true" aria-label="${t('Switch to %@?', name)}"><img src="${root}assets/app-icon.png" width="52" height="52" alt=""><b>${t('Switch to %@?', name)}</b><p>${t('This restarts Codex and interrupts running tasks.')}</p><span><button type="button" class="q-button" data-no>${t('Cancel')}</button><button type="button" class="q-button is-main" data-yes>${t('Switch')}</button></span></div>`;
  sheet.hidden = false; page.inert = side.inert = true;
  sheet.querySelector('[data-no]').addEventListener('click', close);
  sheet.querySelector('[data-yes]').addEventListener('click', async () => {
   state.switching = true;
   const words = sheet.querySelector('p'), buttons = sheet.querySelector('span');
   buttons.innerHTML = spinner; words.textContent = t('Closing Codex…'); await pause(1000); words.textContent = t('Opening Codex…'); await pause(1200);
   state.switching = false; world.signIn(id); close(); tell('Codex login saved and app reopened. Verify the signed-in account in Codex.');
  });
  sheet.querySelector('[data-no]').focus({preventScroll: true});
 }

 // MARK: Pointing at figures
 function label(x, y, html) { tip.innerHTML = html; tip.hidden = false; const width = scroll.firstChild.offsetWidth; tip.style.left = `${clamp(x - tip.offsetWidth / 2, 8, width - tip.offsetWidth - 8)}px`; tip.style.top = `${Math.max(2, y - tip.offsetHeight - 8)}px`; }
 function point(event) {
  const content = scroll.firstChild, [x, y] = pointIn(content, event), stack = event.target.closest('[data-stack] i'), square = event.target.closest('[data-squares] rect'), curve = event.target.closest('[data-curve]'), turn = event.target.closest('[data-turn]');
  scroll.querySelectorAll('.is-under').forEach(node => node.classList.remove('is-under'));
  if (!turn) scroll.querySelector('[data-turn] .hand')?.replaceChildren();
  const service = state.page === 'overview' ? null : sourceOf(state.page).service;
  const told = days => { const entry = used(service, days, days); return `<b>${day(ago(days))}</b> ${entry.tokens ? pair(entry) : t('No records')}`; };
  if (stack || square) {
   const node = stack || square, box = node.getBoundingClientRect(), outer = content.getBoundingClientRect(), scale = outer.width / content.offsetWidth; node.classList.add('is-under');
   if (Number(node.dataset.ago) >= recorded) { tip.hidden = true; return; }
   return label((box.left + box.width / 2 - outer.left) / scale, (box.top - outer.top) / scale, told(Number(node.dataset.ago)));
  }
  if (curve) {
   const points = JSON.parse(curve.dataset.curve), [cx] = pointIn(curve, event), index = clamp(Math.round((cx - 4) / 146 * 13), 0, 13), dot = curve.querySelector('circle');
   dot.setAttribute('cx', points[index][0]); dot.setAttribute('cy', points[index][1]); return label(x, y, told(13 - index));
  }
  if (turn) {
   const source = sourceOf(state.page), {short, list} = turnsOf(source), entry = list[Math.min(state.turn, list.length - 1)], svg = turn.firstChild, wide = Number(svg.getAttribute('width')), [tx] = pointIn(turn, event), share = (tx - 35) / (wide - 39);
   if (share < 0 || share > 1) { tip.hidden = true; svg.querySelector('.hand').replaceChildren(); return; }
   const hours = entry.start + share * (entry.end - entry.start), place = (hours - entry.start) / entry.step, low = Math.floor(place), leads = source.empty !== undefined && !short ? {hours: source.empty, left: 0} : pace(100 - entry.took, -entry.start, entry.end);
   const value = hours <= Math.min(0, entry.end) ? (entry.points[low] ?? entry.points.at(-1)) + ((entry.points[low + 1] ?? entry.points.at(-1)) - (entry.points[low] ?? entry.points.at(-1))) * (place - low) : Math.max(0, 100 - entry.took + (leads.left - 100 + entry.took) * Math.min(1, hours / leads.hours));
   const py = 8 + (1 - value / 100) * 108;
   svg.querySelector('.hand').innerHTML = `<path d="M${tx} 8V116"/><circle r="3.5" cx="${tx}" cy="${py}"/>`;
   const [ox, oy] = [turn.offsetLeft, turn.offsetTop], box = turn.closest('.q-card');
   return label(tx + ox + box.offsetLeft, py + oy + box.offsetTop - 2, `<b>${hours > 0 ? '≈ ' : ''}${Math.round(value)}%</b> ${stamp(hours)}`);
  }
  const first = scroll.querySelector('[data-curve]'); if (first) { const points = JSON.parse(first.dataset.curve), dot = first.querySelector('circle'); dot.setAttribute('cx', points[13][0]); dot.setAttribute('cy', points[13][1]); }
  tip.hidden = true;
 }
 scroll.addEventListener('pointermove', point); scroll.addEventListener('pointerdown', point);
 scroll.addEventListener('pointerleave', event => { if (event.pointerType === 'mouse') { tip.hidden = true; scroll.querySelector('[data-turn] .hand')?.replaceChildren(); scroll.querySelectorAll('.is-under').forEach(node => node.classList.remove('is-under')); } });
 // The page of the browser scrolls on when the window merely passes under a resting pointer. Moving the pointer in the window hands scrolling to it.
 let rested = null, wheeled = 0;
 frame.addEventListener('wheel', () => { wheeled = Date.now(); }, {passive: true});
 addEventListener('scroll', () => { wheeled = Date.now(); }, {passive: true});
 frame.addEventListener('pointermove', event => { const place = `${event.screenX},${event.screenY}`; if (rested && rested !== place && Date.now() - wheeled > 250) scroll.classList.add('is-armed'); rested = place; });
 frame.addEventListener('pointerdown', () => scroll.classList.add('is-armed'));
 frame.addEventListener('pointerleave', () => { rested = null; scroll.classList.remove('is-armed'); });
 scroll.addEventListener('focusin', () => { if (scroll.matches(':focus-visible, :has(:focus-visible)')) scroll.classList.add('is-armed'); });

 // MARK: The tabs above the laptop
 const buttons = [...section.querySelectorAll('[role=tab]')];
 function tabs(source) {
  const now = source ? source.service : 'overview';
  for (const tab of buttons) { const chosen = tab.dataset.service === now; tab.setAttribute('aria-selected', String(chosen)); tab.tabIndex = chosen ? 0 : -1; document.getElementById(tab.getAttribute('aria-controls')).hidden = !chosen; }
 }
 buttons.forEach((tab, index) => {
  const choose = tab => showPage(tab.dataset.page);
  tab.addEventListener('click', () => choose(tab));
  tab.addEventListener('keydown', event => { const next = {ArrowRight: buttons[(index + 1) % buttons.length], ArrowLeft: buttons.at(index - 1), Home: buttons[0], End: buttons.at(-1)}[event.key]; if (next) { event.preventDefault(); choose(next); next.focus(); } });
 });
 const appearance = [...section.querySelectorAll('[data-set-appearance]')];
 const lit = radios(appearance, button => { mac.dataset.look = section.dataset.appearance = button.dataset.setAppearance; lit(button); });
 mac.dataset.look = 'light';

 // MARK: Size
 function size() {
  // The three desktop sizes macOS offers on this screen: the default one, and the two with larger text for smaller pictures. On a phone it is a picture only, of the default one.
  // The large display shows more, as macOS offers it one step above the default size: 2048 points across.
  const wide = host.clientWidth, width = desk ? 2048 : near ? wide : wide >= 1000 || phone.matches ? 1512 : wide >= 760 ? 1352 : 1147, scale = wide / width || 1;
  mac.style.setProperty('--glass', width / 1512); mac.style.setProperty('--bar', near ? '0px' : desk ? '30px' : `${37 * width / 1512}px`);
  mac.style.width = `${width}px`; mac.style.height = `${host.clientHeight / scale}px`; mac.style.transform = near ? 'none' : `scale(${scale})`;
 }
 mac.classList.toggle('is-near', !!near); mac.classList.toggle('is-desk', !!desk);
 new ResizeObserver(size).observe(host); size(); draw();
 // The window glides to its full size and back. Its curves are drawn for the width it ends with.
 let settled = 0, width = frame.clientWidth;
 new ResizeObserver(() => { clearTimeout(settled); settled = setTimeout(() => { if (width !== frame.clientWidth) { width = frame.clientWidth; draw(); } }, 80); }).observe(frame);
 let first = true; world.on(() => { if (first) first = false; else draw(); });
}

for (const host of document.querySelectorAll('[data-macbook]')) {
 mainWindow(host, false);
 // On a phone the laptop is too small to read or to touch. It stays whole, and its window stands below it, in the size of the phone.
 const near = host.closest('section').querySelector('[data-closeup]');
 // The header's glass need not draw what is this small: behind the frost nobody sees it (data-glass-skip).
 const bring = () => { host.inert = phone.matches; host.querySelectorAll('.q-side,.q-page').forEach(part => part.toggleAttribute('data-glass-skip', phone.matches)); if (phone.matches && !near.firstChild) mainWindow(near, true); };
 phone.addEventListener('change', bring); bring();
}

// The cards of the menu bar panel, the screen saver and the widgets. Measures follow Sources/Shared and the pictures the app draws of itself.
const usageOf = source => source.usage && {all: source.usage.total, peak: source.usage.peak, week: source.usage.week, last: source.usage.week.at(-1), seven: sum(source.usage.week)};
const reset = (source, world) => world.main(source) === 100 && !source.fiveReset && !source.monthly ? null : source.monthly ? ['RESET', source.reset] : source.fiveReset ? ['5H RESET', source.fiveReset] : null;
const title = source => `<span class="q-title">${mark(source.file)}<b>${named(source)}</b></span>`;
const when = (source, world) => { const found = reset(source, world); return found ? `<span class="q-when"><small>${t(found[0])}</small>${stamp(found[1])}</span>` : ''; };
const columns = (values, extra = '') => { const most = Math.max(...values, 1); return `<span class="q-columns ${extra}">${values.map(value => `<i style="height:${Math.max(2, value / most * 100)}%"></i>`).join('')}</span>`; };

/** The wide card on top of the panel, also inside an opened row. */
function mediumCard(source, world) {
 const main = world.main(source), usage = usageOf(source);
 if (source.id === 'antigravity') return `<div class="q-medium is-model">${title(source)}${when(source, world)}<b class="q-metric ${tone(main)}">${main}%</b><span class="q-label">${t('Remaining')}</span><i class="q-rule"></i><div class="q-model"><span>${t('Weekly')}</span><span>${source.left}%</span>${bar(source.left)}</div><span class="q-note">${t('Weekly')} · ${t('RESET')} ${stamp(source.reset)}</span></div>`;
 const facts = [['PLAN', source.plan]];
 if (source.id === 'claude') facts.push(['WEEK RESET', stamp(source.reset)], ['PACE', t('Lasts to reset')]);
 else if (source.cards) facts.push(['BANK RESET', source.cards.length], ['NEXT EXPIRY', stamp(source.cards[0])], ['LAST DAY', tokens(usage.last)]);
 else if (usage) facts.push(['7D TOTAL', tokens(usage.seven)], ['LAST DAY', tokens(usage.last)]);
 else facts.push(['Products', source.title]);
 const [name, value] = source.id === 'claude' ? [`${t('WEEKLY ALL')} · ${t('RESET')} ${stamp(source.reset)}`, `${source.left}%`] : [t(source.monthly ? 'TOTAL LIMIT' : 'WEEKLY LIMIT'), `${source.left}% ${t('Remaining')}`];
 return `<div class="q-medium">${title(source)}${when(source, world)}<b class="q-metric ${tone(main)}">${main}%</b><span class="q-label">${t(source.id === 'claude' ? '5-Hour Remaining' : 'Remaining')}</span><i class="q-rule"></i><dl class="${facts.length > 3 ? 'is-close' : ''}">${facts.map(([key, value]) => `<div><dt>${t(key)}</dt><dd>${value}</dd></div>`).join('')}</dl><div class="q-week"><span>${name}</span><span>${value}</span>${bar(source.left)}</div></div>`;
}

/** The large square card of the screen saver. */
function fullCard(source, world) {
 const main = world.main(source), usage = usageOf(source), head = `${title(source)}${when(source, world)}<b class="q-metric ${tone(main)}">${main}%</b>`;
 if (source.id === 'antigravity') return `<div class="q-full is-model">${head}<span class="q-label">${t('Remaining')}<small>${t('5-hour')}</small></span><div class="q-model"><small>${t('Remaining')}</small><span>${t('Weekly')}</span><span>${source.left}%</span>${bar(source.left)}<small>${t('RESET')} ${stamp(source.reset)}</small></div></div>`;
 const plan = `<i class="q-rule"></i><div class="q-plan"><small>${t('PLAN')}</small><b>${source.plan}</b><p>${t('Plenty of limit remains.')}</p></div>`;
 if (!usage) return `<div class="q-full is-alone">${head}<span class="q-label">${t('Remaining')}</span>${plan}</div>`;
 const claude = source.id === 'claude', cell = (key, value, more = '') => `<div><small>${t(key)}</small><b>${value}</b>${more}</div>`;
 const first = claude ? cell('7D TOTAL', tokens(usage.seven)) : source.cards ? cell('BANK RESET', source.cards.length, `<span>${t('NEXT EXPIRY')} ${stamp(source.cards[0])}</span>`) + cell('PEAK DAY', tokens(usage.peak)) : cell('7D TOTAL', tokens(usage.seven)) + cell('PEAK DAY', tokens(usage.peak));
 return `<div class="q-full ${claude ? 'is-claude' : ''}">${head}<span class="q-label">${t(claude ? '5-Hour Remaining' : 'Remaining')}</span>${plan}
  <div class="q-week"><span>${claude ? `${t('WEEKLY ALL')} · ${t('RESET')} ${stamp(source.reset)}` : t('WEEKLY LIMIT')}</span><span>${source.left}%${claude ? '' : ' ' + t('Remaining')}</span>${bar(source.left)}</div>
  <div class="q-stats"><div>${first}</div><i></i><div>${cell(claude ? 'LOCAL TOKENS' : 'TOTAL TOKENS', tokens(usage.all))}${cell('LAST DAY', tokens(usage.last))}</div><div class="q-chart"><small>${t(claude ? '7D DESKTOP CODE' : '7D TOKENS')}</small><em>MAX ${tokens(Math.max(...usage.week))}</em>${columns(usage.week)}<span><i>${day(ago(6))}</i><i>${day(ago(0))}</i></span></div></div></div>`;
}

/** Two figures of an account with their bars, as the lists of the saver and of the overview widget show them. */
function listRow(source, world) {
 const cell = (value, note) => `<span class="q-cell"><b class="${tone(value)}">${value}%</b><small>${note}</small>${bar(value)}</span>`;
 const five = world.five(source);
 return `<span class="q-name">${title(source)}</span>${source.monthly ? cell(source.left, t('Total')) : cell(five, source.fiveReset && five < 100 ? countdown(source.fiveReset) : '') + cell(source.left, countdown(source.reset))}`;
}

function widget(source, size, world) {
 const main = world.main(source), five = !source.monthly, note = five ? source.fiveReset && main < 100 ? countdown(source.fiveReset) : '' : countdown(source.reset);
 const figure = (value, name, rest, small) => `<div class="q-figure ${small ? 'is-small' : ''}"><b class="${tone(value)}">${value}%</b><p><span>${name}</span><span>${rest}</span></p>${bar(value)}</div>`;
 const first = figure(main, t(five ? '5-hour' : 'Total'), note), second = five ? figure(source.left, t('Weekly'), countdown(source.reset), true) : '';
 if (size === 'small') return `<div class="q-widget is-small">${title(source)}${first}${five ? `<div class="q-second"><p><span>${t('Weekly')} <b>${source.left}%</b></span><span>${countdown(source.reset)}</span></p>${bar(source.left)}</div>` : ''}</div>`;
 const usage = usageOf(source), large = size === 'large', facts = [];
 let bars = '';
 if (source.id === 'claude' || source.id === 'antigravity') {
  const days = daily(source.service, large ? 14 : 7);
  facts.push([t('Today'), tokens(used(source.service, 0).tokens)], [t('Last %d days', 7), tokens(used(source.service, 6).tokens)]);
  if (usage) facts.push([t('All time'), tokens(usage.all)]);
  bars = `${columns(days.map(entry => entry.tokens))}${large ? `<p class="q-dates"><span>${day(ago(13))}</span><span>${t('Today')}</span></p>` : ''}`;
 } else if (usage) {
  if (source.cards) facts.push([t('Reset credits'), source.cards.length, t('Until %@', large ? stamp(source.cards[0]) : day(at(source.cards[0])))]);
  facts.push([t('All time'), tokens(usage.all)]);
 }
 const foot = facts.length ? `<div class="q-foot"><div class="q-facts">${facts.map(([name, value, more]) => `<div><small>${name}</small><b>${value}</b>${more ? `<small class="q-more">${more}</small>` : ''}</div>`).join('')}</div>${bars}</div>` : '';
 return `<div class="q-widget is-${size} ${five ? '' : 'is-single'} ${bars ? 'has-bars' : ''}"><header>${title(source)}<small>${source.plan || ''}</small></header><div class="q-pair">${first}${second && '<i class="q-rule"></i>'}${second}</div>${foot}</div>`;
}

function overviewWidget(world) {
 const shown = ['codex', 'claude-code', 'antigravity'], days = range(7).map(index => shown.map(service => used(service, 6 - index, 6 - index).tokens)), most = Math.max(...days.map(sum));
 return `<div class="q-widget is-overview"><p class="q-heads"><span>${t('Quota')}</span><span>${t('5-hour')}</span><span>${t('Weekly')}</span></p>${sources.map(source => `<div class="q-line">${listRow(source, world)}</div>`).join('')}
  <div class="q-foot"><div><div class="q-facts"><div><small>${t("Today's tokens")}</small><b>${tokens(used(null, 0).tokens)}</b></div><div><small>${t('Last %d days', 7)}</small><b>${tokens(used(null, 6).tokens)}</b></div></div><p class="q-legend">${shown.map(service => `<span><i style="background:${membersOf(service)[0].ink}"></i>${membersOf(service)[0].title}</span>`).join('')}</p></div>
  <span class="q-stack">${days.map(values => `<i>${values.map((value, index) => `<b style="height:${value / most * 100}%;background:${membersOf(shown[index])[0].ink}"></b>`).join('')}</i>`).join('')}</span></div></div>`;
}

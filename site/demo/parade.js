// The services on panes of glass: they go by from left to right, one after the other, over a dial that keeps turning.
// styles.css shows the first few at rest over a picture of the dial (assets/dial.svg). That is what stays with reduced motion.
for (const host of document.querySelectorAll('[data-parade]')) {
 const row = host.firstElementChild, cards = [...row.children], dial = make('canvas', 'service-dial'), halt = make('button', 'service-halt'), pen = dial.getContext('2d');
 const SPEED = 38, TURN = 360, rad = degrees => degrees * Math.PI / 180;
 let width = 0, height = 0, ratio = 1, card = 0, step = 0, way = null, turned = 0, pace = 1, last = 0, frame = 0, seen = false, halted = false, resting = false, late = 0, frames = 0;

 // MARK: The dial, in the measures of assets/dial.svg: 1600 × 560 with the hub at 800, 820. Clockwise, like the cards above the hub.
 const line = (every, from, skip) => { const path = new Path2D(); for (let at = 0; at < TURN; at += every) { if (skip && at % skip === 0) continue; const x = Math.cos(rad(at)), y = Math.sin(rad(at)); path.moveTo(x * from, y * from); path.lineTo(x * 674, y * 674); } return path; };
 const minutes = line(1.5, 652, 7.5), hours = line(7.5, 640);
 function ring(radius, thick, colour, alpha, from = 0, sweep = TURN) { pen.beginPath(); pen.arc(0, 0, radius, rad(from), rad(from + sweep)); pen.lineWidth = thick; pen.strokeStyle = colour; pen.globalAlpha = alpha; pen.stroke(); }
 function draw() {
  const scale = Math.max(width / 1600, height / 560) * ratio, w = dial.width, h = dial.height;
  pen.setTransform(1, 0, 0, 1, 0, 0); pen.globalAlpha = 1;
  const paper = pen.createLinearGradient(0, 0, w, h); paper.addColorStop(0, '#f3ecdc'); paper.addColorStop(.45, '#e6d6b4'); paper.addColorStop(1, '#f0e7d4');
  pen.fillStyle = paper; pen.fillRect(0, 0, w, h);
  pen.setTransform(w * .75, 0, 0, h * .75, w / 2, h);
  const light = pen.createRadialGradient(0, 0, 0, 0, 0, 1); light.addColorStop(0, '#fffaf0e6'); light.addColorStop(1, '#fffaf000');
  pen.fillStyle = light; pen.fillRect(-1, -2, 2, 2);
  pen.setTransform(scale, 0, 0, scale, w / 2, (h - 560 * scale) / 2 + 820 * scale); pen.lineCap = 'round';
  for (const [radius, alpha] of [[400, .35], [520, .28], [690, .35], [880, .22]]) ring(radius, 1.5, '#8d6d34', alpha);
  ring(585, 26, '#8d6d34', .16); ring(585, 26, '#a8843f', .8, 68 + turned * 2.4, 230);
  ring(460, 16, '#8d6d34', .14); ring(460, 16, '#6f7f6a', .6, 86 + turned * 1.6, 170);
  pen.lineCap = 'butt'; pen.strokeStyle = '#8d6d34'; pen.rotate(rad(turned * 3));
  pen.globalAlpha = .42; pen.lineWidth = 2; pen.stroke(minutes); pen.globalAlpha = .75; pen.lineWidth = 3; pen.stroke(hours);
 }

 // MARK: The cards. Whoever has left on the right waits on the left for its turn; all eight are wider than the stage.
 function place() { const round = Math.max(step * cards.length, width + step); cards.forEach((node, index) => { node.style.transform = `translate3d(${((((way - index * step) % round) + round) % round - step).toFixed(2)}px,0,0)`; }); }
 function size() {
  if (!host.classList.contains('is-moving')) return;
  width = host.clientWidth; height = host.clientHeight; ratio = Math.min(2, devicePixelRatio || 1); card = cards[0].offsetWidth; step = card + (phone.matches ? 16 : 28);
  dial.width = Math.round(width * ratio); dial.height = Math.round(height * ratio);
  way ??= (width - card) / 2 + step;   // The first one begins in the middle.
  draw(); place();
 }
 function tick(now) {
  frame = 0; if (!seen || halted || document.hidden) return;
  const gone = last ? Math.min(60, now - last) / 1000 : 0; last = now;
  // Under a resting pointer the cards slow down and stop, to be read. The dial goes on.
  pace += ((resting ? 0 : 1) - pace) * (1 - Math.exp(-gone * 6));
  way += SPEED * gone * pace; turned += gone;
  draw(); place();
  // Too much for this device: app.js takes the glass away and leaves the frost.
  frames++; if (gone > .034) late++; if (frames === 60) { if (late > 23) dispatchEvent(new Event('quotaclock-slow')); frames = late = 0; }
  frame = requestAnimationFrame(tick);
 }
 const go = () => { last = 0; if (!frame) frame = requestAnimationFrame(tick); };
 row.addEventListener('pointerover', event => { if (event.pointerType === 'mouse') resting = !!event.target.closest('.service-card'); });
 row.addEventListener('pointerleave', () => { resting = false; });
 function label() { halt.innerHTML = halted ? '<svg viewBox="0 0 16 16" aria-hidden="true"><path d="M5 3.2v9.6l7.6-4.8z"/></svg>' : '<svg viewBox="0 0 16 16" aria-hidden="true"><path d="M4.4 3.2h2.4v9.6H4.4zM9.2 3.2h2.4v9.6H9.2z"/></svg>'; halt.setAttribute('aria-label', t(halted ? 'Continue the motion' : 'Pause the motion')); }
 halt.type = 'button'; halt.addEventListener('click', () => { halted = !halted; label(); go(); }); label();
 new IntersectionObserver(([entry]) => { seen = entry.isIntersecting; go(); }, {rootMargin: '80px'}).observe(host);
 document.addEventListener('visibilitychange', go);
 new ResizeObserver(size).observe(host);
 function mode() {
  const still = reduced.matches; host.classList.toggle('is-moving', !still);
  if (still) { dial.remove(); halt.remove(); cards.forEach(node => { node.style.transform = ''; }); halted = true; }
  else { host.prepend(dial); host.append(halt); halted = false; label(); size(); go(); }
 }
 reduced.addEventListener('change', mode); mode();
}

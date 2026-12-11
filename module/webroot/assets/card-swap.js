/* ══ Card swap · Castle Oblivion adaptation ═══════════════════
   A compact memory-card stack for the existing vanilla WebUI.
   The order is the only visual state: each card occupies a fixed
   slot in the stack, and a completed swipe advances the next card.
   The selected mode remains owned by the existing config writer. */
const MODES = ['auto', 'performance', 'powersave'];
const MODE_LABELS = { auto: 'AUTO', performance: 'PERFORMANCE', powersave: 'POWERSAVE' };

export function CardSwap(root = document.getElementById('mode-card-swap')) {
  let selected = 'auto';
  let onSelect = () => {};
  let gesture = null;
  let suppressClick = false;
  const cards = root ? [...root.querySelectorAll('[data-mode]')] : [];
  const position = document.getElementById('mode-card-position');
  if (!root || !cards.length) return { init() {}, setMode() {} };

  const render = () => {
    const activeIndex = MODES.indexOf(selected);
    cards.forEach((card) => {
      const index = MODES.indexOf(card.dataset.mode);
      const offset = (index - activeIndex + MODES.length) % MODES.length;
      card.classList.toggle('is-front', offset === 0);
      card.classList.toggle('is-back-one', offset === 1);
      card.classList.toggle('is-back-two', offset === 2);
      card.setAttribute('aria-pressed', String(offset === 0));
      card.tabIndex = offset === 0 ? 0 : -1;
    });
    if (position) position.textContent = `${String(activeIndex + 1).padStart(2, '0')} / 03 · ${MODE_LABELS[selected]}`;
  };
  const choose = (mode, notify = true) => {
    if (!MODES.includes(mode)) return;
    selected = mode;
    render();
    if (notify) onSelect(mode);
  };
  const step = (direction) => {
    const index = MODES.indexOf(selected);
    choose(MODES[(index + direction + MODES.length) % MODES.length]);
  };

  cards.forEach(card => card.addEventListener('click', () => {
    if (suppressClick) { suppressClick = false; return; }
    choose(card.dataset.mode);
  }));
  document.getElementById('mode-card-prev')?.addEventListener('click', () => step(-1));
  document.getElementById('mode-card-next')?.addEventListener('click', () => step(1));

  root.addEventListener('pointerdown', (event) => {
    if (event.button !== 0 && event.pointerType === 'mouse') return;
    const card = event.target.closest('[data-mode]');
    gesture = { id: event.pointerId, x: event.clientX, y: event.clientY, card };
    if (card?.classList.contains('is-front')) card.style.transition = 'none';
  });
  root.addEventListener('pointermove', (event) => {
    if (!gesture || gesture.id !== event.pointerId || !gesture.card?.classList.contains('is-front')) return;
    const dx = event.clientX - gesture.x;
    const dy = event.clientY - gesture.y;
    const x = 150 * Math.tanh(dx / 150);
    const y = 110 * Math.tanh(dy / 110);
    gesture.card.style.transform = `translate3d(calc(-50% + ${x.toFixed(1)}px),${y.toFixed(1)}px,0) rotate(${(x * .045).toFixed(2)}deg)`;
  });
  root.addEventListener('pointerup', (event) => {
    if (!gesture || gesture.id !== event.pointerId) return;
    const dx = event.clientX - gesture.x;
    const dy = event.clientY - gesture.y;
    const dragged = Math.abs(dx) > 34 && Math.abs(dx) > Math.abs(dy) * 1.15;
    const card = gesture.card;
    gesture = null;
    if (card) { card.style.transition = ''; card.style.transform = ''; }
    if (dragged) {
      suppressClick = true;
      step(dx < 0 ? 1 : -1);
      window.setTimeout(() => { suppressClick = false; }, 100);
    }
  });
  root.addEventListener('pointercancel', () => {
    if (gesture?.card) { gesture.card.style.transition = ''; gesture.card.style.transform = ''; }
    gesture = null;
  });
  root.addEventListener('keydown', (event) => {
    if (event.key === 'ArrowLeft') { event.preventDefault(); step(-1); }
    if (event.key === 'ArrowRight') { event.preventDefault(); step(1); }
  });

  render();
  return {
    init(options = {}) { onSelect = options.onSelect || onSelect; },
    setMode(mode, notify = false) { choose(mode, notify); }
  };
}


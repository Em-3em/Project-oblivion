/* ══ LiquidToggle · native WebUI control ═══════════════════════
   Keeps the native checkbox as the single source of truth. This
   avoids a framework/runtime dependency in the offline Magisk UI;
   CSS supplies the elastic droplet response while native input
   semantics preserve keyboard, focus and screen-reader behaviour. */
export const LiquidToggle = {
  mount(scope = document) {
    scope.querySelectorAll('.m-switch').forEach((switchRoot) => {
      switchRoot.classList.add('liq-enhanced');
      const input = switchRoot.querySelector('input[type="checkbox"]');
      if (!input) return;
      if (!input.getAttribute('aria-label')) {
        const title = switchRoot.closest('.m-pref')?.querySelector('.m-pref-title');
        if (title) input.setAttribute('aria-label', title.textContent.trim());
      }
      input.setAttribute('role', 'switch');
    });
  }
};

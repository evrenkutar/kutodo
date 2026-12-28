// Only bridge taps made before Hologram binds the task buttons.
window.KuTaskCard = (() => {
  let pending;

  function preview(event) {
    const button = event.target.closest('.task-title');
    if (!button || event.defaultPrevented) return;
    const dialog = document.querySelector('.task-card');
    if (!dialog || dialog.open) return;

    pending = button;
    dialog.querySelector('#task-heading').textContent = button.firstElementChild.textContent;
    dialog.showModal();
    dialog.addEventListener('close', () => {
      if (pending === button) pending = null;
    }, {once: true});
  }

  document.addEventListener('click', preview);
  return {
    mount() {
      document.removeEventListener('click', preview);
      pending?.click();
      pending = null;
    }
  };
})();

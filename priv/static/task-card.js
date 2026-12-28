// A task can be tapped before Hologram mounts. Its initial DOM patch removes
// the native dialog's open attribute, so resume an undismissed tap after mount.
window.KuTaskCard = (() => {
  let mounted = false, resume;

  document.addEventListener('click', event => {
    const button = event.target.closest('.task-title[data-task-id]');
    if (!button || event.defaultPrevented) return;

    const dialog = document.querySelector('.task-card');
    if (!dialog || dialog.open) return;
    const id = button.dataset.taskId;
    const title = button.firstElementChild.textContent;

    function show() {
      dialog.dataset.opening = id;
      dialog.querySelector('#task-heading').textContent = title;
      if (!dialog.open) dialog.showModal();
      dialog.scrollTop = 0;

      if (mounted) {
        // Paint the title before Hologram renders a potentially large board.
        requestAnimationFrame(() => setTimeout(() => {
          if (!dialog.open || dialog.dataset.opening !== id) return;
          // Imported IDs are integers, locally created keys are 36 hex digits.
          const card_id = id.length === 36 ? id : Number(id);
          Hologram.dispatchAction('open_task', 'page', {card_id});
        }, 0));
      }
    }

    show();
    if (!mounted) {
      resume = show;
      dialog.addEventListener('close', () => {
        if (resume === show) resume = null;
      }, {once: true});
    }
  });

  return {
    mount() {
      mounted = true;
      resume?.();
      resume = null;
    }
  };
})();

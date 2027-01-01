// Apply the device preference before the first paint, including offline launches.
window.KuTheme = (() => {
  const key = 'kutodo-night-mode';
  const device = matchMedia('(prefers-color-scheme: dark)');
  let mode = 'Auto';
  try {
    const saved = localStorage.getItem(key);
    if (saved === 'On' || saved === 'Off') mode = saved;
  } catch { /* Storage is optional. */ }

  function apply() {
    const dark = mode === 'On' || (mode === 'Auto' && device.matches);
    document.documentElement.toggleAttribute('data-night', dark);
    document.querySelector('meta[name="theme-color"]').content = dark ? '#1b2618' : '#f5f5d5';
  }

  device.addEventListener('change', apply);
  apply();
  return {
    get: () => mode,
    set(value) {
      mode = value;
      apply();
      try { localStorage.setItem(key, mode); } catch { /* Use the current tab only. */ }
    }
  };
})();

// Browser boundary for Hologram: synchronous durable writes, reconnect and delivery.
// Keep confirmed snapshots separate from the outbox. A lost HTTP response must never
// lose an edit, and a second tab must never overwrite another tab's pending writes.
window.KuStore = (() => {
  const prefix = 'kutodo:1:';
  const identity = prefix + 'active';
  const shell = !!document.querySelector('meta[name=kutodo-offline]');
  const dispatch = (name, params) => Hologram.dispatchAction(name, 'page', params);
  let username = '', expires = 0, selected, generation = 0;
  let running = false, failed = false, limited = false, timer, lastStatus;
  const key = () => Array.from(crypto.getRandomValues(new Uint8Array(18)),
    n => n.toString(16).padStart(2, '0')).join('');
  const scope = () => prefix + username + ':';
  const boardKey = id => scope() + 'board:' + id;
  const opKey = op => scope() + 'edit:' + op.key;
  // Keep online delivery working in this tab if persistent storage is blocked.
  const temporary = new Map();
  const read = name => {
    if (temporary.has(name)) return temporary.get(name);
    try { return JSON.parse(localStorage.getItem(name)); } catch { return null; }
  };
  const write = (name, data) => {
    try {
      localStorage.setItem(name, JSON.stringify(data));
      temporary.delete(name);
      return true;
    } catch {
      limited = true;
      return false;
    }
  };
  const remember = (name, data) => {
    if (!write(name, data)) temporary.set(name, data);
  };
  const remove = name => {
    temporary.delete(name);
    try { localStorage.removeItem(name); } catch { limited = true; }
  };
  function keys(start) {
    const names = new Set(temporary.keys());
    try { for (const k of Object.keys(localStorage)) names.add(k); } catch { limited = true; }
    return [...names].filter(k => k.startsWith(start));
  }
  const edits = () => keys(scope() + 'edit:').map(read).filter(Boolean).sort((a,b) => a.order - b.order);
  const issues = () => keys(scope() + 'issue:').map(read).filter(Boolean);
  const valid = () => username && read(identity)?.username === username && Date.now() < expires * 1000;

  function status() {
    const offline = failed || !navigator.onLine || shell;
    const pending = edits().length;
    let text = offline ? 'Offline' : '';
    if (pending) text = offline ? `Offline · ${pending} waiting to sync` : 'Syncing…';
    if (limited) text += (text ? ' · ' : '') + 'Device storage limited. Keep this tab open until synced.';
    const now = new Date();
    const today = [now.getFullYear(), now.getMonth() + 1, now.getDate()]
      .map(n => String(n).padStart(2, '0')).join('-') + 'T' + now.toTimeString().slice(0, 5);
    const params = {offline, status: text, issues: issues(), today};
    const next = JSON.stringify(params);
    if (lastStatus !== next) dispatch('sync_status', params);
    lastStatus = next;
  }

  function cache(board) {
    const allowed = new Set(board.lists.map(l => boardKey(l.id)));
    for (const k of keys(scope() + 'board:')) if (!allowed.has(k)) remove(k);
    if (temporary.has(identity)) return;
    const {lists, ...snapshot} = board;
    if (!write(scope() + 'lists', lists)) remove(scope() + 'lists');
    if (board.active && !write(boardKey(board.active.id), snapshot)) remove(boardKey(board.active.id));
  }

  function cached(id) {
    const lists = read(scope() + 'lists');
    const active = lists?.find(list => list.id === id);
    const board = read(boardKey(id));
    if (active && board?.active?.id === id) return {...board, lists, active};
  }

  function clearBoards(name) {
    for (const k of keys(prefix + name + ':board:')) remove(k);
    remove(prefix + name + ':lists');
    remove(identity);
  }

  function show(board, notice = null) {
    const pending = edits().filter(op => op.kind === 'list_order' || op.list === board.active?.id);
    dispatch('sync_board', {username, expires, board, pending, notice});
  }

  function start(name, until, board) {
    generation++;
    lastStatus = null;
    failed = false;
    const saved = read(identity);
    if (shell) {
      if (saved && saved.expires * 1000 > Date.now()) {
        username = saved.username;
        expires = saved.expires;
        select(saved.selected);
      }
      status();
      if (navigator.onLine) refresh();
      return;
    }
    if (!name) {
      // An expired session can be renewed. Never discard a pending write.
      if (username) keys(scope() + 'issue:').forEach(remove);
      if (saved) clearBoards(saved.username);
      username = '';
      status();
      return;
    }
    username = name;
    expires = until;
    selected = board.active?.id;
    limited = false;
    remember(identity, {username, expires, selected});
    cache(board);
    if (edits().length) {
      show(board);
      refresh();
    }
    status();
  }

  function select(id) {
    const board = cached(id);
    if (!valid() || !board) return false;
    selected = id;
    remember(identity, {username, expires, selected});
    show(board);
    return true;
  }

  function enqueue(name, op) {
    if (!valid() || name !== username || op.list !== selected) return false;
    if (['add', 'step', 'done'].includes(op.kind)) op.occurred_at = Math.floor(Date.now() / 1000);
    op.order = Math.max(Date.now(), (edits().at(-1)?.order || 0) + 1);
    if (!write(opKey(op), op)) {
      if (!navigator.onLine || failed || shell) { status(); return false; }
      temporary.set(opKey(op), op);
    }
    refresh();
    return true;
  }

  async function deliver(list, operations, stamp) {
    const response = await fetch('/sync', {
      method: 'POST', headers: {'Content-Type': 'application/json', 'X-Kutodo-Sync': '1'},
      body: JSON.stringify({username, list, operations}), signal: AbortSignal.timeout(15000)
    });
    if (stamp !== generation || !valid()) return;
    if (response.status === 401) {
      clearBoards(username);
      location.reload();
      return;
    }
    if (!response.ok) throw Error('Sync unavailable');
    const {board, errors} = await response.json();
    if (stamp !== generation || !valid()) return;
    for (const {key, message} of errors) {
      const op = operations.find(item => item.key === key);
      const text = typeof op.value === 'string' ? op.value : '';
      remember(scope() + 'issue:' + key, {message, text});
    }
    cache(board);
    for (const op of operations) remove(opKey(op));
    const transfers = operations.filter(op => (op.kind === 'move' || op.kind === 'clone') &&
      !errors.some(error => error.key === op.key));
    if (list === selected) {
      selected = board.active?.id;
      remember(identity, {username, expires, selected});
      const last = transfers.at(-1);
      const target = last && board.lists.find(item => item.id === last.value);
      show(board, target ? `${last.kind === 'move' ? 'Moved' : 'Cloned'} to ${target.name}.` : null);
    }
    // The response only contains the source. Refresh previously opened destinations for offline use.
    for (const target of new Set(transfers.map(op => op.value))) {
      if (stamp !== generation || !valid()) return;
      if (target !== selected && cached(target)) await deliver(target, [], stamp);
    }
  }

  async function refresh() {
    clearTimeout(timer);
    if (!navigator.onLine || running || (!valid() && !shell)) {
      status();
      return;
    }
    const stamp = generation;
    running = true;
    status();
    try {
      let list;
      while (valid() && stamp === generation) {
        const pending = edits();
        if (!pending.length) break;
        list = pending[0].list;
        // Sidebar moves span lists. Batch only consecutive edits to preserve their order.
        let end = 1;
        while (end < 50 && pending[end]?.list === list) end++;
        await deliver(list, pending.slice(0, end), stamp);
      }
      if (stamp === generation && valid() && selected && list !== selected) await deliver(selected, [], stamp);
      if (stamp === generation) {
        failed = false;
        if (shell && !edits().length) {
          // Probe the origin without the navigation fallback before leaving the shell.
          const probe = await fetch('/', {method: 'HEAD', cache: 'no-store', signal: AbortSignal.timeout(10000)});
          if (!probe.ok) throw Error('Server unavailable');
          if (stamp === generation && !edits().length) location.reload();
        }
      }
    } catch {
      if (stamp === generation) failed = true;
    } finally {
      running = false;
      status();
      if (failed || edits().length) timer = setTimeout(refresh, failed ? 5000 : 0);
    }
  }

  addEventListener('online', refresh);
  addEventListener('offline', status);
  addEventListener('storage', event => {
    if (!username) return;
    if (event.key === identity && !valid()) location.reload();
    if (event.key === boardKey(selected) && valid()) {
      const board = cached(selected);
      if (board) show(board);
      else if (navigator.onLine) refresh();
    }
    if (event.key?.startsWith(scope() + 'edit:') || event.key?.startsWith(scope() + 'issue:')) status();
  });
  document.addEventListener('visibilitychange', () => {
    if (username && !document.hidden) status();
  });
  function minuteTick() {
    if (username && !document.hidden) status();
    setTimeout(minuteTick, 60000 - Date.now() % 60000);
  }
  minuteTick();
  setInterval(() => {
    if (username && expires * 1000 <= Date.now()) location.reload();
    else if (username && !document.hidden && navigator.onLine) refresh();
    else if (username && !document.hidden) status();
  }, 60000);
  addEventListener('beforeunload', event => {
    if (edits().some(op => temporary.has(opKey(op)))) event.preventDefault();
  });
  if ('serviceWorker' in navigator && !shell) addEventListener('load', () => {
    const page = document.querySelector('script[src^="/hologram/page-"]');
    const build = encodeURIComponent(page?.getAttribute('src') || 'dev');
    navigator.serviceWorker.register('/worker.js?build=' + build).catch(() => {});
  });
  // Keep pointer capture and hit testing in the browser. Queue one edit on drop.
  const taskId = row => Number(row.dataset.task) || row.dataset.task;
  function destination(source, row) {
    if (!row || row === source || row.parentElement !== source.parentElement ||
        row.dataset.group !== source.dataset.group) return null;
    return source.compareDocumentPosition(row) & Node.DOCUMENT_POSITION_FOLLOWING ? 'after' : 'before';
  }

  function reorder(source, row) {
    const side = destination(source, row);
    if (side && source.isConnected) {
      dispatch('queue', {kind: 'task_order', id: taskId(source), value: [taskId(row), side]});
    }
  }

  document.addEventListener('keydown', event => {
    if (!event.target.matches('.task-grip') || !['ArrowUp', 'ArrowDown'].includes(event.key)) return;
    event.preventDefault();
    const source = event.target.closest('[data-task]');
    reorder(source, event.key === 'ArrowUp' ? source.previousElementSibling : source.nextElementSibling);
  });

  document.addEventListener('pointerdown', event => {
    const handle = event.target.closest('.task-grip');
    if (!handle || !event.isPrimary || event.button !== 0) return;
    const source = handle.closest('[data-task]');
    const controller = new AbortController();
    const options = {signal: controller.signal};
    let marked;
    function clear() {
      if (marked) delete marked.dataset.insert;
      marked = null;
    }
    function hit(e) {
      return document.elementFromPoint(e.clientX, e.clientY)?.closest('[data-task]');
    }
    handle.setPointerCapture(event.pointerId);
    handle.addEventListener('pointermove', e => {
      if (e.pointerId !== event.pointerId) return;
      clear();
      const row = hit(e);
      const side = destination(source, row);
      if (side) {
        marked = row;
        row.dataset.insert = side;
      }
    }, options);
    handle.addEventListener('pointerup', e => {
      if (e.pointerId === event.pointerId) reorder(source, hit(e));
    }, options);
    handle.addEventListener('lostpointercapture', () => {
      clear();
      controller.abort();
    }, options);
  });
  return {start, key, enqueue, select, refresh,
    canSignOut: () => edits().length === 0 && (!issues().length || confirm('Discard unsynced copies and sign out?')),
    dismiss: () => keys(scope() + 'issue:').forEach(remove)};
})();

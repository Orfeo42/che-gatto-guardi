// Rules of the push notifications, kept apart from the browser globals so that
// they can be tested. The service worker loads this file as a classic script.
(() => {
  const requestTimeoutMs = 15000;
  const icon = 'icons/Icon-192.png';
  const kinds = ['appointment_overdue', 'appointment_reminder'];
  const actions = {
    done: { path: 'done', message: 'done_message' },
    'no-show': { path: 'no-show', message: 'no_show_message' },
  };

  // The text of a refused change, by the code of the API.
  const refusals = {
    appointment_not_scheduled: 'changed_message',
    appointment_not_started: 'not_started_message',
  };

  function buttonsOf(message) {
    if (!kinds.includes(message.kind) || !message.appointment_id) {
      return [];
    }
    return [
      { action: 'done', title: message.done_label },
      { action: 'no-show', title: message.no_show_label },
    ];
  }

  function settingsFrom(workerUrl) {
    const parameters = new URL(workerUrl).searchParams;
    return {
      api: parameters.get('api'),
      agenda: parameters.get('agenda'),
      saving: parameters.get('saving'),
    };
  }

  function createPushWorker({ settings, fetch, clients, registration }) {
    // The appointments with a button at work.
    const running = new Set();

    function show(message, body, { buttons = [], silent = false } = {}) {
      return registration.showNotification(message.title, {
        body,
        icon,
        tag: message.appointment_id,
        // Browsers refuse it without a tag.
        renotify: !silent && Boolean(message.appointment_id),
        silent,
        data: message,
        actions: buttons,
      });
    }

    async function pages() {
      const windows = await clients.matchAll({
        type: 'window',
        includeUncontrolled: true,
      });
      return windows.filter((page) => page.url.startsWith(registration.scope));
    }

    async function change(action, message) {
      const id = encodeURIComponent(message.appointment_id);
      try {
        const response = await fetch(
          `${settings.api}/appointments/${id}/${action.path}`,
          { method: 'POST', signal: AbortSignal.timeout(requestTimeoutMs) },
        );
        if (response.ok) {
          return message[action.message];
        }
        const { code } = await response.json();
        const refusal = Object.hasOwn(refusals, code) ? refusals[code] : null;
        return message[refusal ?? 'failed_message'];
      } catch {
        return message.failed_message;
      }
    }

    async function runAction(action, message) {
      // A browser can still run the worker from an address without this text.
      const saving = settings.saving ?? message.failed_message;
      await show(message, saving, { silent: true });
      await show(message, await change(action, message));
      for (const page of await pages()) {
        page.postMessage({
          type: 'appointment_changed',
          appointment_id: message.appointment_id,
        });
      }
    }

    async function runOnce(action, message) {
      const id = message.appointment_id;
      if (running.has(id)) {
        return;
      }
      running.add(id);
      try {
        await runAction(action, message);
      } finally {
        running.delete(id);
      }
    }

    async function open(message) {
      const id = message.appointment_id;
      const [page] = await pages();
      if (!page) {
        await clients.openWindow(
          id ? `${settings.agenda}/${encodeURIComponent(id)}` : settings.agenda,
        );
        return;
      }
      if (id) {
        page.postMessage({
          type: 'appointment_opened',
          appointment_id: id,
        });
      }
      await page.focus();
    }

    async function handlePush(payload) {
      const message = payload?.data;
      // Every push must show something, also of a kind added later.
      if (message?.title) {
        await show(message, message.body, { buttons: buttonsOf(message) });
      }
    }

    async function handleClick(actionId, notification) {
      const message = notification.data;
      const action = Object.hasOwn(actions, actionId) ? actions[actionId] : null;
      if (action) {
        // The notification stays until the result replaces it.
        await runOnce(action, message);
        return;
      }
      notification.close();
      await open(message);
    }

    return { handlePush, handleClick };
  }

  globalThis.pushWorker = { createPushWorker, settingsFrom };
})();

// Rules of the push notifications, kept apart from the browser globals so that
// they can be tested. The service worker loads this file as a classic script.
(() => {
  const requestTimeoutMs = 15000;
  const conflictStatus = 409;
  const icon = 'icons/Icon-192.png';
  const kinds = ['appointment_overdue', 'appointment_reminder'];
  const actions = {
    done: { path: 'done', message: 'done_message' },
    'no-show': { path: 'no-show', message: 'no_show_message' },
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
    return { api: parameters.get('api'), agenda: parameters.get('agenda') };
  }

  function createPushWorker({ settings, fetch, clients, registration }) {
    function show(message, body, buttons) {
      return registration.showNotification(message.title, {
        body,
        icon,
        tag: message.appointment_id,
        // Browsers refuse it without a tag.
        renotify: Boolean(message.appointment_id),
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
        if (response.status === conflictStatus) {
          return message.changed_message;
        }
        return response.ok ? message[action.message] : message.failed_message;
      } catch {
        return message.failed_message;
      }
    }

    async function runAction(action, message) {
      await show(message, await change(action, message), []);
      for (const page of await pages()) {
        page.postMessage({
          type: 'appointment_changed',
          appointment_id: message.appointment_id,
        });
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
        await show(message, message.body, buttonsOf(message));
      }
    }

    async function handleClick(actionId, message) {
      const action = Object.hasOwn(actions, actionId) ? actions[actionId] : null;
      await (action ? runAction(action, message) : open(message));
    }

    return { handlePush, handleClick };
  }

  globalThis.pushWorker = { createPushWorker, settingsFrom };
})();

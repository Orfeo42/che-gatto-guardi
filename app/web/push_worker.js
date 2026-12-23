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

  function parseMessage(payload) {
    const data = payload?.data;
    if (!kinds.includes(data?.kind) || !data.appointment_id) {
      return null;
    }
    return data;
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
        renotify: true,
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
      const [page] = await pages();
      if (!page) {
        const id = encodeURIComponent(message.appointment_id);
        await clients.openWindow(`${settings.agenda}/${id}`);
        return;
      }
      page.postMessage({
        type: 'appointment_opened',
        appointment_id: message.appointment_id,
      });
      await page.focus();
    }

    async function handlePush(payload) {
      const message = parseMessage(payload);
      if (!message) {
        return;
      }
      await show(message, message.body, [
        { action: 'done', title: message.done_label },
        { action: 'no-show', title: message.no_show_label },
      ]);
    }

    async function handleClick(actionId, message) {
      const action = Object.hasOwn(actions, actionId) ? actions[actionId] : null;
      await (action ? runAction(action, message) : open(message));
    }

    return { handlePush, handleClick };
  }

  globalThis.pushWorker = { createPushWorker, settingsFrom };
})();

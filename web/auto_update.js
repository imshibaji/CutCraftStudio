(function () {
  if (window.videoEditsAutoUpdate) return;

  window.videoEditsAutoUpdate = {
    checkLatest: function (apiUrl, onResult) {
      try {
        var sep = apiUrl.indexOf('?') >= 0 ? '&' : '?';
        fetch(apiUrl + sep + '_ts=' + Date.now(), {
          method: 'GET',
          cache: 'no-store',
          headers: { Accept: 'application/vnd.github+json' }
        })
          .then(function (resp) {
            if (!resp.ok) {
              onResult('');
              return null;
            }
            return resp.text();
          })
          .then(function (txt) {
            if (txt !== null) onResult(txt);
          })
          .catch(function () {
            onResult('');
          });
      } catch (e) {
        onResult('');
      }
    },

    reloadLatest: function (versionTag, onDone) {
      var tasks = [];
      try {
        if (navigator.serviceWorker && navigator.serviceWorker.getRegistrations) {
          tasks.push(
            navigator.serviceWorker.getRegistrations().then(function (regs) {
              return Promise.all(
                regs.map(function (r) {
                  return r.update().catch(function () {});
                })
              );
            }).catch(function () {})
          );
        }
        if (window.caches && window.caches.keys) {
          tasks.push(
            window.caches.keys().then(function (keys) {
              return Promise.all(
                keys.map(function (k) {
                  return window.caches.delete(k).catch(function () {});
                })
              );
            }).catch(function () {})
          );
        }
      } catch (e) {}

      Promise.all(tasks).finally(function () {
        if (onDone) onDone();
        try {
          var url = new URL(window.location.href);
          url.searchParams.set('v', versionTag || String(Date.now()));
          url.searchParams.set('_reload', String(Date.now()));
          window.location.replace(url.toString());
        } catch (e) {
          window.location.reload();
        }
      });
    }
  };
})();

(function () {
  'use strict';

  var activeRecognition = null;
  var scanStartMs = 0;
  var segCounter = 0;
  var lines = [];

  function fmtSrtTime(ms) {
    var clamped = Math.max(0, Math.floor(ms));
    var h = Math.floor(clamped / 3600000);
    var m = Math.floor((clamped % 3600000) / 60000);
    var s = Math.floor((clamped % 60000) / 1000);
    var rem = clamped % 1000;
    function p2(v) { return (v < 10 ? '0' : '') + v; }
    function p3(v) { return (v < 10 ? '00' : (v < 100 ? '0' : '')) + v; }
    return p2(h) + ':' + p2(m) + ':' + p2(s) + ',' + p3(rem);
  }

  function findActiveVideo() {
    var found = null;
    function scan(root) {
      if (!root || found) return;
      try {
        var vids = root.querySelectorAll('video');
        if (vids && vids.length > 0) {
          found = vids[0];
          return;
        }
        var all = root.querySelectorAll('*');
        for (var i = 0; i < all.length; i++) {
          if (all[i].shadowRoot) scan(all[i].shadowRoot);
          if (found) return;
        }
      } catch (_) {}
    }
    scan(document);
    return found;
  }

  function currentTimelineMs() {
    var v = findActiveVideo();
    if (v && !isNaN(v.currentTime) && v.currentTime >= 0) {
      return Math.round(v.currentTime * 1000);
    }
    return Math.max(0, Date.now() - scanStartMs);
  }

  window.cutcraftSpeech = {
    isSupported: function () {
      return Boolean(window.SpeechRecognition || window.webkitSpeechRecognition);
    },
    start: function (lang, onUpdate, onDone) {
      var SR = window.SpeechRecognition || window.webkitSpeechRecognition;
      if (!SR) {
        if (onDone) onDone('', 'Web Speech API is not supported in this browser. Use Chrome or Edge, or paste SRT/VTT.');
        return false;
      }
      if (activeRecognition) {
        try { activeRecognition.stop(); } catch (_) {}
        activeRecognition = null;
      }

      lines = [];
      segCounter = 0;
      scanStartMs = Date.now();
      var phraseStartMs = currentTimelineMs();

      var rec = new SR();
      rec.continuous = true;
      rec.interimResults = true;
      rec.lang = lang || 'bn-IN';

      var video = findActiveVideo();
      if (video && video.paused) {
        try {
          video.play();
        } catch (_) {}
      }

      rec.onresult = function (event) {
        var interim = '';
        for (var i = event.resultIndex; i < event.results.length; i++) {
          var res = event.results[i];
          var txt = (res[0] && res[0].transcript ? res[0].transcript : '').trim();
          if (!txt) continue;
          if (res.isFinal) {
            var endMs = Math.max(phraseStartMs + 400, currentTimelineMs());
            segCounter += 1;
            var block =
              segCounter + '\n' +
              fmtSrtTime(phraseStartMs) + ' --> ' + fmtSrtTime(endMs) + '\n' +
              txt;
            lines.push(block);
            phraseStartMs = endMs;
          } else {
            interim += (interim ? ' ' : '') + txt;
          }
        }
        if (onUpdate) {
          onUpdate(lines.join('\n\n'), interim);
        }
      };

      rec.onerror = function (err) {
        var msg = err && err.error ? err.error : 'error';
        if (msg === 'no-speech' || msg === 'aborted') return;
        if (onDone) onDone(lines.join('\n\n'), 'Speech scan stopped: ' + msg);
      };

      rec.onend = function () {
        activeRecognition = null;
        if (onDone) {
          onDone(lines.join('\n\n'), lines.length > 0 ? 'Transcript ready! (' + lines.length + ' segments)' : 'No speech detected. Check microphone/audio playback.');
        }
      };

      activeRecognition = rec;
      try {
        rec.start();
        return true;
      } catch (e) {
        activeRecognition = null;
        if (onDone) onDone('', 'Could not start speech recognition: ' + String(e));
        return false;
      }
    },
    stop: function () {
      if (activeRecognition) {
        try { activeRecognition.stop(); } catch (_) {}
      }
    }
  };
})();

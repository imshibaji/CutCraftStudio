(function () {
  'use strict';

  var graphs = new WeakMap();
  var sharedCtx = null;

  function getAudioContext() {
    if (!sharedCtx) {
      var AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return null;
      sharedCtx = new AC();
    }
    if (sharedCtx.state === 'suspended') {
      try {
        sharedCtx.resume();
      } catch (_) {}
    }
    return sharedCtx;
  }

  // Smooth raised-cosine (sin^2) fade curve for click-free granular pitch shifting
  function createFadeBuffer(ctx, activeTime, fadeTime) {
    var sr = ctx.sampleRate;
    var length1 = Math.max(1, Math.floor(activeTime * sr));
    var length2 = Math.max(1, Math.floor((activeTime - 2 * fadeTime) * sr));
    var totalLen = length1 + length2;
    var buffer = ctx.createBuffer(1, totalLen, sr);
    var p = buffer.getChannelData(0);
    var fadeLength = Math.max(1, Math.floor(fadeTime * sr));
    var fadeIndex1 = fadeLength;
    var fadeIndex2 = length1 - fadeLength;
    for (var i = 0; i < length1; i++) {
      var value;
      if (i < fadeIndex1) {
        value = Math.sin((Math.PI * 0.5 * i) / fadeLength);
        value = value * value;
      } else if (i >= fadeIndex2) {
        value = Math.cos((Math.PI * 0.5 * (i - fadeIndex2)) / fadeLength);
        value = value * value;
      } else {
        value = 1.0;
      }
      p[i] = value;
    }
    for (var j = length1; j < totalLen; j++) {
      p[j] = 0.0;
    }
    return buffer;
  }

  // Linear ramp delay-time modulation buffer (classic dual-tap pitch shifter)
  function createDelayTimeBuffer(ctx, activeTime, fadeTime, shiftUp) {
    var sr = ctx.sampleRate;
    var length1 = Math.max(1, Math.floor(activeTime * sr));
    var length2 = Math.max(1, Math.floor((activeTime - 2 * fadeTime) * sr));
    var totalLen = length1 + length2;
    var buffer = ctx.createBuffer(1, totalLen, sr);
    var p = buffer.getChannelData(0);
    for (var i = 0; i < length1; i++) {
      p[i] = shiftUp ? (length1 - i) / length1 : i / length1;
    }
    for (var j = length1; j < totalLen; j++) {
      p[j] = 0.0;
    }
    return buffer;
  }

  function createImpulseResponse(ctx, roomSize, damping) {
    var sr = ctx.sampleRate;
    var duration = 0.35 + Math.max(0, Math.min(1, roomSize)) * 2.2;
    var decay = 1.2 + Math.max(0, Math.min(1, damping)) * 3.8;
    var length = Math.max(1, Math.floor(sr * duration));
    var impulse = ctx.createBuffer(2, length, sr);
    for (var ch = 0; ch < 2; ch++) {
      var data = impulse.getChannelData(ch);
      for (var i = 0; i < length; i++) {
        data[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / length, decay);
      }
    }
    return impulse;
  }

  function buildPitchShifter(ctx) {
    var bufferTime = 0.100;
    var fadeTime = 0.050;
    var input = ctx.createGain();
    var output = ctx.createGain();

    var mod1Gain = ctx.createGain();
    var mod2Gain = ctx.createGain();
    var mod3Gain = ctx.createGain();
    var mod4Gain = ctx.createGain();

    var fade1 = ctx.createBufferSource();
    var fade2 = ctx.createBufferSource();
    var mod1 = ctx.createBufferSource();
    var mod2 = ctx.createBufferSource();
    var mod3 = ctx.createBufferSource();
    var mod4 = ctx.createBufferSource();

    var shiftDownBuf = createDelayTimeBuffer(ctx, bufferTime, fadeTime, false);
    var shiftUpBuf = createDelayTimeBuffer(ctx, bufferTime, fadeTime, true);
    var fadeBuf = createFadeBuffer(ctx, bufferTime, fadeTime);

    mod1.buffer = shiftDownBuf; mod1.loop = true;
    mod2.buffer = shiftDownBuf; mod2.loop = true;
    mod3.buffer = shiftUpBuf;   mod3.loop = true;
    mod4.buffer = shiftUpBuf;   mod4.loop = true;
    fade1.buffer = fadeBuf;     fade1.loop = true;
    fade2.buffer = fadeBuf;     fade2.loop = true;

    var delay1 = ctx.createDelay(0.5);
    var delay2 = ctx.createDelay(0.5);
    var mix1 = ctx.createGain();
    var mix2 = ctx.createGain();
    mix1.gain.value = 0;
    mix2.gain.value = 0;

    mod1.connect(mod1Gain);
    mod2.connect(mod2Gain);
    mod3.connect(mod3Gain);
    mod4.connect(mod4Gain);

    mod1Gain.connect(delay1.delayTime);
    mod3Gain.connect(delay1.delayTime);
    mod2Gain.connect(delay2.delayTime);
    mod4Gain.connect(delay2.delayTime);

    fade1.connect(mix1.gain);
    fade2.connect(mix2.gain);

    input.connect(delay1);
    input.connect(delay2);
    delay1.connect(mix1);
    delay2.connect(mix2);
    mix1.connect(output);
    mix2.connect(output);

    var t0 = ctx.currentTime + 0.02;
    var tHalf = t0 + (bufferTime - fadeTime);
    mod1.start(t0);
    mod2.start(tHalf);
    mod3.start(t0);
    mod4.start(tHalf);
    fade1.start(t0);
    fade2.start(tHalf);

    return {
      input: input,
      output: output,
      setPitchSemitones: function (semitones) {
        var clamped = Math.max(-12, Math.min(12, Number(semitones) || 0));
        // Convert semitones to classic dual-tap modulation depth
        var ratio = Math.pow(2, clamped / 12);
        var pitchOffset = ratio - 1.0; // >0 = shift up (thin), <0 = shift down (deep)
        var t = ctx.currentTime;
        var downDepth = pitchOffset < 0 ? Math.min(0.45, Math.abs(pitchOffset) * bufferTime) : 0;
        var upDepth = pitchOffset > 0 ? Math.min(0.45, pitchOffset * bufferTime) : 0;
        mod1Gain.gain.setTargetAtTime(downDepth, t, 0.02);
        mod2Gain.gain.setTargetAtTime(downDepth, t, 0.02);
        mod3Gain.gain.setTargetAtTime(upDepth, t, 0.02);
        mod4Gain.gain.setTargetAtTime(upDepth, t, 0.02);
      }
    };
  }

  function ensureGraph(videoEl) {
    var existing = graphs.get(videoEl);
    if (existing) return existing;

    var ctx = getAudioContext();
    if (!ctx) return null;

    var source;
    try {
      source = ctx.createMediaElementSource(videoEl);
    } catch (_) {
      return null;
    }

    // Dry vs Pitch-Shifted crossfade so 0st is 100% transparent
    var dryPitchGain = ctx.createGain();
    var wetPitchGain = ctx.createGain();
    dryPitchGain.gain.value = 1.0;
    wetPitchGain.gain.value = 0.0;

    var pitchShifter = buildPitchShifter(ctx);
    var postPitch = ctx.createGain();

    // Formant warmth / clarity helper matching pitch direction
    var formantFilter = ctx.createBiquadFilter();
    formantFilter.type = 'peaking';
    formantFilter.frequency.value = 1800;
    formantFilter.Q.value = 0.9;
    formantFilter.gain.value = 0;

    // 5-Band EQ matching AudioDspConfig
    var eq60 = ctx.createBiquadFilter(); eq60.type = 'lowshelf'; eq60.frequency.value = 60;
    var eq230 = ctx.createBiquadFilter(); eq230.type = 'peaking'; eq230.frequency.value = 230; eq230.Q.value = 1.1;
    var eq910 = ctx.createBiquadFilter(); eq910.type = 'peaking'; eq910.frequency.value = 910; eq910.Q.value = 1.1;
    var eq3600 = ctx.createBiquadFilter(); eq3600.type = 'peaking'; eq3600.frequency.value = 3600; eq3600.Q.value = 1.1;
    var eq14000 = ctx.createBiquadFilter(); eq14000.type = 'highshelf'; eq14000.frequency.value = 14000;

    // Ring modulation (robot / alien)
    var modOsc = ctx.createOscillator();
    modOsc.type = 'sine';
    modOsc.frequency.value = 55;
    var modCarrierGain = ctx.createGain();
    modCarrierGain.gain.value = 0.0;
    var modWet = ctx.createGain();
    modWet.gain.value = 0.0;
    var modDry = ctx.createGain();
    modDry.gain.value = 1.0;
    var modOut = ctx.createGain();
    var ringNode = ctx.createGain();
    ringNode.gain.value = 0.0;
    modOsc.connect(modCarrierGain);
    modCarrierGain.connect(ringNode.gain);
    modOsc.start();

    // Compressor
    var compressor = ctx.createDynamicsCompressor();
    compressor.threshold.value = -18;
    compressor.knee.value = 24;
    compressor.ratio.value = 1;
    compressor.attack.value = 0.004;
    compressor.release.value = 0.22;

    // Echo
    var echoDelay = ctx.createDelay(1.2);
    echoDelay.delayTime.value = 0.28;
    var echoFeedback = ctx.createGain();
    echoFeedback.gain.value = 0.3;
    var echoWet = ctx.createGain();
    echoWet.gain.value = 0.0;

    // Reverb
    var reverbConvolver = ctx.createConvolver();
    reverbConvolver.buffer = createImpulseResponse(ctx, 0.5, 0.4);
    var reverbWet = ctx.createGain();
    reverbWet.gain.value = 0.0;

    var master = ctx.createGain();
    master.gain.value = 1.0;

    // Signal routing: source -> (dry | pitchShifter) -> postPitch -> formant -> 5-band EQ -> ringMod -> compressor -> (dry | echo | reverb) -> master -> destination
    source.connect(dryPitchGain);
    source.connect(pitchShifter.input);
    pitchShifter.output.connect(wetPitchGain);
    dryPitchGain.connect(postPitch);
    wetPitchGain.connect(postPitch);

    postPitch.connect(formantFilter);
    formantFilter.connect(eq60);
    eq60.connect(eq230);
    eq230.connect(eq910);
    eq910.connect(eq3600);
    eq3600.connect(eq14000);

    eq14000.connect(modDry);
    eq14000.connect(ringNode);
    ringNode.connect(modWet);
    modDry.connect(modOut);
    modWet.connect(modOut);

    modOut.connect(compressor);

    // Dry path
    compressor.connect(master);
    // Echo path
    compressor.connect(echoDelay);
    echoDelay.connect(echoFeedback);
    echoFeedback.connect(echoDelay);
    echoDelay.connect(echoWet);
    echoWet.connect(master);
    // Reverb path
    compressor.connect(reverbConvolver);
    reverbConvolver.connect(reverbWet);
    reverbWet.connect(master);

    master.connect(ctx.destination);

    var graph = {
      ctx: ctx,
      dryPitchGain: dryPitchGain,
      wetPitchGain: wetPitchGain,
      pitchShifter: pitchShifter,
      formantFilter: formantFilter,
      eq60: eq60,
      eq230: eq230,
      eq910: eq910,
      eq3600: eq3600,
      eq14000: eq14000,
      modCarrierGain: modCarrierGain,
      modWet: modWet,
      modDry: modDry,
      compressor: compressor,
      echoDelay: echoDelay,
      echoFeedback: echoFeedback,
      echoWet: echoWet,
      reverbConvolver: reverbConvolver,
      reverbWet: reverbWet,
      lastRoom: 0.5,
      lastDamp: 0.4,
      master: master
    };
    graphs.set(videoEl, graph);
    return graph;
  }

  function applyToVideo(videoEl, cfg) {
    if (!videoEl) return;
    // Keep video playback speed clean & pitch-preserved at the user's Speed setting
    try {
      videoEl.preservesPitch = true;
      videoEl.mozPreservesPitch = true;
      videoEl.webkitPreservesPitch = true;
    } catch (_) {}

    var graph = ensureGraph(videoEl);
    if (!graph) return;
    var ctx = graph.ctx;
    if (ctx.state === 'suspended') {
      try { ctx.resume(); } catch (_) {}
    }
    var t = ctx.currentTime;

    var st = Number(cfg.pitchSemitones) || 0;
    var hasPitch = Math.abs(st) > 0.1;
    graph.pitchShifter.setPitchSemitones(st);
    graph.dryPitchGain.gain.setTargetAtTime(hasPitch ? 0.0 : 1.0, t, 0.025);
    graph.wetPitchGain.gain.setTargetAtTime(hasPitch ? 1.0 : 0.0, t, 0.025);

    // Subtle formant/brightness shaping: thin (+st) brighter, deep (-st) warmer
    if (st > 0.1) {
      graph.formantFilter.frequency.setTargetAtTime(2200 + st * 90, t, 0.03);
      graph.formantFilter.gain.setTargetAtTime(Math.min(5.0, st * 0.4), t, 0.03);
    } else if (st < -0.1) {
      graph.formantFilter.frequency.setTargetAtTime(240, t, 0.03);
      graph.formantFilter.gain.setTargetAtTime(Math.min(6.0, Math.abs(st) * 0.5), t, 0.03);
    } else {
      graph.formantFilter.gain.setTargetAtTime(0.0, t, 0.03);
    }

    graph.eq60.gain.setTargetAtTime(Number(cfg.eq60Hz) || 0, t, 0.02);
    graph.eq230.gain.setTargetAtTime(Number(cfg.eq230Hz) || 0, t, 0.02);
    graph.eq910.gain.setTargetAtTime(Number(cfg.eq910Hz) || 0, t, 0.02);
    graph.eq3600.gain.setTargetAtTime(Number(cfg.eq3600Hz) || 0, t, 0.02);
    graph.eq14000.gain.setTargetAtTime(Number(cfg.eq14000Hz) || 0, t, 0.02);

    var modMix = Math.max(0, Math.min(1, Number(cfg.modulationMix) || 0));
    graph.modCarrierGain.gain.setTargetAtTime(modMix > 0.01 ? 1.0 : 0.0, t, 0.02);
    graph.modWet.gain.setTargetAtTime(modMix, t, 0.02);
    graph.modDry.gain.setTargetAtTime(1.0 - modMix * 0.7, t, 0.02);

    var ratio = Math.max(1, Math.min(20, Number(cfg.compressorRatio) || 1));
    var thresh = Math.max(-60, Math.min(0, Number(cfg.compressorThresholdDb) || -18));
    graph.compressor.ratio.setTargetAtTime(ratio, t, 0.02);
    graph.compressor.threshold.setTargetAtTime(thresh, t, 0.02);

    var echoMix = Math.max(0, Math.min(1, Number(cfg.echoMix) || 0));
    var echoMs = Math.max(50, Math.min(1000, Number(cfg.echoDelayMs) || 280));
    var echoFb = Math.max(0, Math.min(0.8, Number(cfg.echoFeedback) || 0.3));
    graph.echoDelay.delayTime.setTargetAtTime(echoMs / 1000.0, t, 0.03);
    graph.echoFeedback.gain.setTargetAtTime(echoFb, t, 0.03);
    graph.echoWet.gain.setTargetAtTime(echoMix * 0.85, t, 0.03);

    var reverbMix = Math.max(0, Math.min(1, Number(cfg.reverbMix) || 0));
    var room = Math.max(0, Math.min(1, Number(cfg.reverbRoomSize) || 0.5));
    var damp = Math.max(0, Math.min(1, Number(cfg.reverbDamping) || 0.4));
    if (Math.abs(room - graph.lastRoom) > 0.08 || Math.abs(damp - graph.lastDamp) > 0.08) {
      graph.lastRoom = room;
      graph.lastDamp = damp;
      try {
        graph.reverbConvolver.buffer = createImpulseResponse(ctx, room, damp);
      } catch (_) {}
    }
    graph.reverbWet.gain.setTargetAtTime(reverbMix * 0.9, t, 0.03);
  }

  var lastConfig = {};

  function collectMediaElements(root, out) {
    if (!root) return;
    try {
      var list = root.querySelectorAll('video, audio');
      for (var i = 0; i < list.length; i++) {
        out.push(list[i]);
      }
      var all = root.querySelectorAll('*');
      for (var j = 0; j < all.length; j++) {
        if (all[j].shadowRoot) {
          collectMediaElements(all[j].shadowRoot, out);
        }
      }
    } catch (_) {}
  }

  function applyToAll(cfg) {
    lastConfig = cfg || lastConfig || {};
    var media = [];
    collectMediaElements(document, media);
    if (media.length === 0) return;
    for (var i = 0; i < media.length; i++) {
      var el = media[i];
      var already = graphs.has(el);
      applyToVideo(el, lastConfig);
      if (!already && graphs.has(el)) {
        try {
          console.log('[VideoEditsPro AudioDSP] Attached real-time DSP graph to <' + el.tagName.toLowerCase() + '>');
        } catch (_) {}
      }
    }
  }

  // Unlock AudioContext on any user interaction and auto-attach when video starts playing
  ['pointerdown', 'click', 'keydown'].forEach(function (evt) {
    document.addEventListener(evt, function () {
      if (sharedCtx && sharedCtx.state === 'suspended') {
        try { sharedCtx.resume(); } catch (_) {}
      }
    }, { passive: true, capture: true });
  });

  document.addEventListener('play', function (e) {
    if (e && e.target && (e.target.tagName === 'VIDEO' || e.target.tagName === 'AUDIO')) {
      applyToVideo(e.target, lastConfig);
    }
  }, true);

  window.cutcraftAudioDsp = {
    apply: applyToAll
  };
  try {
    console.log('[VideoEditsPro AudioDSP] Engine ready (speed-independent pitch shift + 5-band EQ + echo/reverb/ring-mod)');
  } catch (_) {}
})();

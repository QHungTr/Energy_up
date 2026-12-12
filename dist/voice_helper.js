/* Cross-browser & iOS Safari-safe Voice Recognizer + Synchronous Speaker TTS for EnergyUp:
 * - Calls native SpeechRecognition / webkitSpeechRecognition SYNCHRONOUSLY inside user tap.
 * - Calls native window.speechSynthesis.speak() SYNCHRONOUSLY (ZERO setTimeout, ZERO await)
 *   so iPhone/iPad Safari plays aloud reliably at full loudspeaker volume!
 * - Also supports local/HTTPS PCM WAV -> /api/stt/transcribe failover on desktop/WebViews.
 */
(function () {
  if (window.EnergyUpVoice) return;

  let seq = 0;
  let speakSeq = 0;
  let preferServerStt = false;
  let active = null;
  let lastMicEndedAt = 0;
  let cachedVoices = [];
  let activeUtterance = null;
  let speakResumeTimer = null;
  let speakWatchdog = null;

  // Persistent iPhone/iPad Safari-safe MP3 Audio Engine:
  // 1) navigator.audioSession.type = 'playback' routes sound to main loudspeaker & bypasses iOS Silent switch
  // 2) Persistent unlocked <audio playsinline> plays MP3 loudly even when iPhone side Mute switch is ON
  // 3) Unlocked AudioContext.decodeAudioData() instant failover if <audio>.play() is blocked post-mic
  const SILENT_WAV =
    'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=';
  let mp3Seq = 0;
  let mp3AudioEl = null;
  let mp3AudioElUnlocked = false;
  let mp3UnlockInFlight = false;
  let mp3ActiveBlobUrl = null;
  let mp3Playing = false;
  let sharedAudioCtx = null;
  let activeBufferSource = null;

  function setAudioSession(type) {
    try {
      if (navigator && navigator.audioSession && 'type' in navigator.audioSession) {
        if (navigator.audioSession.type !== type) {
          navigator.audioSession.type = type;
        }
      }
    } catch (_) {}
  }

  function ensureMp3AudioEl() {
    if (!mp3AudioEl) {
      mp3AudioEl = document.createElement('audio');
      mp3AudioEl.preload = 'auto';
      mp3AudioEl.playsInline = true;
      mp3AudioEl.setAttribute('playsinline', 'true');
      mp3AudioEl.setAttribute('webkit-playsinline', 'true');
    }
    return mp3AudioEl;
  }

  function ensureSharedAudioCtx() {
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return null;
      if (!sharedAudioCtx || sharedAudioCtx.state === 'closed') {
        sharedAudioCtx = new Ctx();
      }
      return sharedAudioCtx;
    } catch (_) {
      return null;
    }
  }

  function unlockAudioEngines(fromGesture) {
    if (active) return;
    setAudioSession('playback');

    // 1. Unlock singleton Web Audio API context
    try {
      const ctx = ensureSharedAudioCtx();
      if (ctx) {
        if (ctx.state === 'suspended') {
          ctx.resume().catch(function () {});
        }
        if (fromGesture) {
          const buf = ctx.createBuffer(1, 1, 22050);
          const src = ctx.createBufferSource();
          src.buffer = buf;
          src.connect(ctx.destination);
          src.start(0);
        }
      }
    } catch (_) {}

    // 2. Unlock persistent HTMLAudioElement (only while idle; retries cleanly until .play() resolves!)
    try {
      const el = ensureMp3AudioEl();
      if (!mp3AudioElUnlocked && !mp3UnlockInFlight && !mp3Playing && (el.paused || !el.src)) {
        mp3UnlockInFlight = true;
        el.src = SILENT_WAV;
        el.muted = false;
        el.volume = 0.01;
        const p = el.play();
        if (p && typeof p.then === 'function') {
          p.then(function () {
            mp3UnlockInFlight = false;
            mp3AudioElUnlocked = true;
            if (el.src === SILENT_WAV) {
              el.pause();
              el.currentTime = 0;
            }
            el.volume = 1.0;
          }).catch(function () {
            mp3UnlockInFlight = false;
            el.volume = 1.0;
          });
        } else {
          mp3UnlockInFlight = false;
        }
      }
    } catch (_) {
      mp3UnlockInFlight = false;
    }
  }

  // Capture official iOS Safari media-activation gestures (touchend, click, keydown)
  ['touchend', 'click', 'keydown'].forEach(function (ev) {
    try {
      window.addEventListener(
        ev,
        function () {
          unlockAudioEngines(true);
        },
        { capture: true, passive: true }
      );
    } catch (_) {}
  });

  function revokeMp3Blob() {
    if (mp3ActiveBlobUrl) {
      try { URL.revokeObjectURL(mp3ActiveBlobUrl); } catch (_) {}
      mp3ActiveBlobUrl = null;
    }
  }

  function stopMp3Playback() {
    mp3Seq++;
    mp3Playing = false;
    if (activeBufferSource) {
      try {
        activeBufferSource.onended = null;
        activeBufferSource.stop(0);
        activeBufferSource.disconnect();
      } catch (_) {}
      activeBufferSource = null;
    }
    if (mp3AudioEl) {
      try {
        mp3AudioEl.onended = null;
        mp3AudioEl.onerror = null;
        mp3AudioEl.pause();
        mp3AudioEl.currentTime = 0;
      } catch (_) {}
    }
    revokeMp3Blob();
  }

  function playMp3ViaWebAudio(token, uint8Bytes, onStart, onEnd, onError) {
    const ctx = ensureSharedAudioCtx();
    if (!ctx) {
      if (token === mp3Seq && onError) onError();
      return;
    }
    try {
      setAudioSession('playback');
      const resumePromise =
        ctx.state === 'suspended'
          ? Promise.race([
              ctx.resume(),
              new Promise(function (_, reject) {
                setTimeout(function () {
                  reject(new Error('AudioContext resume timeout'));
                }, 1500);
              }),
            ])
          : Promise.resolve();
      resumePromise
        .then(function () {
          if (token !== mp3Seq) return;
          const copy = uint8Bytes.buffer.slice(
            uint8Bytes.byteOffset,
            uint8Bytes.byteOffset + uint8Bytes.byteLength
          );
          return new Promise(function (resolve, reject) {
            const p = ctx.decodeAudioData(copy, resolve, reject);
            if (p && typeof p.then === 'function') p.then(resolve, reject);
          });
        })
        .then(function (decoded) {
          if (!decoded || token !== mp3Seq) return;
          const source = ctx.createBufferSource();
          const gain = ctx.createGain();
          gain.gain.value = 1.0;
          source.buffer = decoded;
          source.connect(gain);
          gain.connect(ctx.destination);
          activeBufferSource = source;
          mp3Playing = true;
          source.onended = function () {
            if (activeBufferSource === source) activeBufferSource = null;
            mp3Playing = false;
            if (token === mp3Seq && onEnd) onEnd();
          };
          source.start(0);
          if (onStart) onStart();
        })
        .catch(function () {
          mp3Playing = false;
          if (token === mp3Seq && onError) onError();
        });
    } catch (_) {
      mp3Playing = false;
      if (token === mp3Seq && onError) onError();
    }
  }

  function playMp3Bytes(uint8Bytes, onStart, onEnd, onError) {
    stopNativeSpeech();
    stopMp3Playback();
    const token = ++mp3Seq;
    setAudioSession('playback');

    let started = false;
    let fallbackTriggered = false;

    function triggerWebAudioFallback() {
      if (fallbackTriggered || token !== mp3Seq) return;
      fallbackTriggered = true;
      revokeMp3Blob();
      playMp3ViaWebAudio(token, uint8Bytes, onStart, onEnd, onError);
    }

    try {
      const el = ensureMp3AudioEl();
      const blob = new Blob([uint8Bytes], { type: 'audio/mpeg' });
      const blobUrl = URL.createObjectURL(blob);
      mp3ActiveBlobUrl = blobUrl;

      el.onended = function () {
        mp3Playing = false;
        revokeMp3Blob();
        if (token === mp3Seq && onEnd) onEnd();
      };
      el.onerror = function () {
        if (!started) {
          triggerWebAudioFallback();
        } else {
          mp3Playing = false;
          revokeMp3Blob();
          if (token === mp3Seq && onEnd) onEnd();
        }
      };

      el.muted = false;
      el.volume = 1.0;
      el.src = blobUrl;
      mp3Playing = true;

      const playPromise = el.play();
      if (playPromise && typeof playPromise.then === 'function') {
        playPromise
          .then(function () {
            if (token !== mp3Seq) {
              try { el.pause(); } catch (_) {}
              return;
            }
            mp3AudioElUnlocked = true;
            started = true;
            if (onStart) onStart();
          })
          .catch(function () {
            mp3Playing = false;
            triggerWebAudioFallback();
          });
      } else {
        started = true;
        if (onStart) onStart();
      }
    } catch (_) {
      mp3Playing = false;
      triggerWebAudioFallback();
    }
  }

  function isUsableSttBase(url) {
    if (!url) return false;
    const low = String(url).trim().toLowerCase();
    if (!low) return false;
    const onPublicHttps =
      window.location.protocol === 'https:' &&
      window.location.hostname !== 'localhost' &&
      window.location.hostname !== '127.0.0.1';
    if (
      onPublicHttps &&
      (low.startsWith('http://localhost') || low.startsWith('http://127.0.0.1'))
    ) {
      return false;
    }
    return true;
  }

  function isIOSDevice() {
    const ua = navigator.userAgent || '';
    return /iPad|iPhone|iPod/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  }

  function isAppleBrowser() {
    const ua = navigator.userAgent || '';
    return isIOSDevice() || (/Safari/.test(ua) && !/Chrome|Chromium|Edg/.test(ua));
  }

  function refreshVoices() {
    try {
      if (window.speechSynthesis && typeof window.speechSynthesis.getVoices === 'function') {
        const list = window.speechSynthesis.getVoices();
        if (list && list.length > 0) cachedVoices = list;
      }
    } catch (_) {}
    return cachedVoices;
  }

  try {
    if (window.speechSynthesis) {
      refreshVoices();
      window.speechSynthesis.onvoiceschanged = refreshVoices;
    }
  } catch (_) {}

  function pickStrictVoice(lang) {
    const voices = refreshVoices();
    const isVi = lang !== 'en';
    const maleBlock = ['david', 'mark', 'george', 'daniel', 'alex', 'fred', 'guy', 'namminh', 'male'];
    const femaleHints = isVi
      ? ['linh', 'hoaimy', 'an', 'mai', 'google', 'female']
      : ['samantha', 'jenny', 'aria', 'zira', 'karen', 'victoria', 'moira', 'tessa', 'nicky', 'google us english', 'female'];

    const candidates = [];
    for (let i = 0; i < voices.length; i++) {
      const v = voices[i];
      const vLang = String(v.lang || '').toLowerCase().replace('_', '-');
      const vName = String(v.name || '').toLowerCase();
      if (isVi ? !vLang.startsWith('vi') : !vLang.startsWith('en')) continue;
      if (maleBlock.some((m) => vName.includes(m))) continue;
      candidates.push(v);
    }

    for (let i = 0; i < candidates.length; i++) {
      const low = String(candidates[i].name || '').toLowerCase();
      if (femaleHints.some((h) => low.includes(h))) return candidates[i];
    }
    return candidates.length > 0 ? candidates[0] : null;
  }

  function stopNativeSpeech() {
    speakSeq++;
    if (speakResumeTimer) { clearInterval(speakResumeTimer); speakResumeTimer = null; }
    if (speakWatchdog) { clearTimeout(speakWatchdog); speakWatchdog = null; }
    activeUtterance = null;
    try {
      if (window.speechSynthesis && (window.speechSynthesis.speaking || window.speechSynthesis.pending)) {
        window.speechSynthesis.cancel();
      }
    } catch (_) {}
  }

  function speakNative(text, lang, onStart, onEnd, onError) {
    if (!window.speechSynthesis || typeof window.SpeechSynthesisUtterance !== 'function') {
      if (onError) onError();
      return false;
    }

    const isVi = lang !== 'en';
    const voices = refreshVoices();
    const voice = pickStrictVoice(lang);

    // On desktop Windows where voices are loaded and NO Vietnamese voice exists,
    // strictly refuse to speak Vietnamese using Windows English Male (David).
    // On Apple iOS/macOS, let iOS speak vi-VN / en-US natively even if voice list is warming.
    if (!voice && !isAppleBrowser() && voices.length > 0) {
      if (onError) onError();
      return false;
    }

    stopNativeSpeech();
    const token = ++speakSeq;

    function fireUtterance() {
      if (token !== speakSeq) return;
      try {
        try { window.speechSynthesis.resume(); } catch (_) {}

        const u = new SpeechSynthesisUtterance(text);
        u.lang = (voice && voice.lang) ? voice.lang : (isVi ? 'vi-VN' : 'en-US');
        if (voice) u.voice = voice;
        u.volume = 1.0;
        u.rate = isIOSDevice() ? 0.98 : 1.0;
        u.pitch = 1.02;

        let started = false;
        let ended = false;

        function finishOk() {
          if (ended || token !== speakSeq) return;
          ended = true;
          if (speakResumeTimer) { clearInterval(speakResumeTimer); speakResumeTimer = null; }
          if (speakWatchdog) { clearTimeout(speakWatchdog); speakWatchdog = null; }
          activeUtterance = null;
          if (onEnd) onEnd();
        }

        u.onstart = () => {
          if (token !== speakSeq) return;
          started = true;
          if (onStart) onStart();
        };
        u.onend = finishOk;
        u.onerror = () => {
          if (ended || token !== speakSeq) return;
          ended = true;
          if (speakResumeTimer) { clearInterval(speakResumeTimer); speakResumeTimer = null; }
          if (speakWatchdog) { clearTimeout(speakWatchdog); speakWatchdog = null; }
          activeUtterance = null;
          if (onError) onError();
        };

        // Keep strong reference so iOS Safari GC never collects the utterance mid-speech!
        activeUtterance = u;
        if (onStart) onStart();

        // SYNCHRONOUS speak call — critical for iPhone Safari!
        window.speechSynthesis.speak(u);

        // If mic JUST closed on iOS and Safari dropped the very first attempt during audio
        // route switch, retry cleanly once after 380ms.
        const msSinceMic = Date.now() - lastMicEndedAt;
        if (isIOSDevice() && msSinceMic < 800) {
          speakWatchdog = setTimeout(() => {
            if (token !== speakSeq || ended || started) return;
            if (!window.speechSynthesis.speaking && !window.speechSynthesis.pending) {
              try {
                window.speechSynthesis.resume();
                window.speechSynthesis.speak(u);
              } catch (_) {}
            }
          }, 380);
        }

        // Keep Safari awake on longer replies & guarantee completion
        let ticks = 0;
        speakResumeTimer = setInterval(() => {
          if (ended || token !== speakSeq) {
            clearInterval(speakResumeTimer);
            speakResumeTimer = null;
            return;
          }
          ticks++;
          try {
            if (window.speechSynthesis.paused) window.speechSynthesis.resume();
          } catch (_) {}
          if (ticks >= 4 && !window.speechSynthesis.speaking && !window.speechSynthesis.pending) {
            finishOk();
          }
        }, 500);
      } catch (_) {
        if (token === speakSeq && onError) onError();
      }
    }

    fireUtterance();
    return true;
  }

  function encodeWav16k(floatChunks, inputSampleRate) {
    let totalLen = 0;
    for (let i = 0; i < floatChunks.length; i++) totalLen += floatChunks[i].length;
    const merged = new Float32Array(totalLen);
    let offset = 0;
    for (let i = 0; i < floatChunks.length; i++) {
      merged.set(floatChunks[i], offset);
      offset += floatChunks[i].length;
    }

    const targetRate = 16000;
    const ratio = inputSampleRate / targetRate;
    const outLen = Math.max(1, Math.floor(merged.length / ratio));
    const pcm = new Int16Array(outLen);
    for (let i = 0; i < outLen; i++) {
      const idx = Math.min(merged.length - 1, Math.floor(i * ratio));
      const s = Math.max(-1, Math.min(1, merged[idx]));
      pcm[i] = s < 0 ? s * 0x8000 : s * 0x7fff;
    }

    const buffer = new ArrayBuffer(44 + pcm.length * 2);
    const view = new DataView(buffer);
    function writeStr(pos, str) {
      for (let i = 0; i < str.length; i++) view.setUint8(pos + i, str.charCodeAt(i));
    }
    writeStr(0, 'RIFF');
    view.setUint32(4, 36 + pcm.length * 2, true);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    view.setUint32(16, 16, true);
    view.setUint16(20, 1, true);
    view.setUint16(22, 1, true);
    view.setUint32(24, targetRate, true);
    view.setUint32(28, targetRate * 2, true);
    view.setUint16(32, 2, true);
    view.setUint16(34, 16, true);
    writeStr(36, 'data');
    view.setUint32(40, pcm.length * 2, true);
    let p = 44;
    for (let i = 0; i < pcm.length; i++, p += 2) view.setInt16(p, pcm[i], true);

    return { blob: new Blob([buffer], { type: 'audio/wav' }), durationSec: outLen / targetRate };
  }

  function cleanupActive(gracefulStop) {
    const cur = active;
    active = null;
    if (!cur) return;
    lastMicEndedAt = Date.now();
    setAudioSession('playback');
    if (cur.timer) clearTimeout(cur.timer);
    if (cur.rec) {
      try {
        cur.rec.onresult = null;
        cur.rec.onerror = null;
        cur.rec.onend = null;
        if (gracefulStop) cur.rec.stop();
        else cur.rec.abort();
      } catch (_) {}
    }
    if (cur.processor) {
      try { cur.processor.disconnect(); } catch (_) {}
    }
    if (cur.source) {
      try { cur.source.disconnect(); } catch (_) {}
    }
    if (cur.audioCtx) {
      try { cur.audioCtx.close(); } catch (_) {}
    }
    if (cur.stream) {
      try { cur.stream.getTracks().forEach((t) => t.stop()); } catch (_) {}
    }
  }

  function startWavRecorder(token, opts) {
    if (token !== seq) return;
    const md = navigator.mediaDevices;
    if (!md || !md.getUserMedia) {
      opts.onError('unsupported');
      return;
    }

    md.getUserMedia({
      audio: {
        echoCancellation: true,
        noiseSuppression: true,
        autoGainControl: true,
      },
    })
      .then((stream) => {
        if (token !== seq) {
          stream.getTracks().forEach((t) => t.stop());
          return;
        }
        const AudioCtx = window.AudioContext || window.webkitAudioContext;
        const audioCtx = new AudioCtx();
        const source = audioCtx.createMediaStreamSource(stream);
        const processor = audioCtx.createScriptProcessor(4096, 1, 1);
        const chunks = [];
        let heardVoice = false;
        let lastVoiceAt = Date.now();
        const startedAt = Date.now();
        let finishing = false;

        const session = {
          mode: 'wav',
          stream,
          audioCtx,
          source,
          processor,
          finish: (submit) => {
            if (finishing || token !== seq) return;
            finishing = true;
            const rate = audioCtx.sampleRate || 48000;
            cleanupActive(false);
            if (!submit) return;

            const encoded = encodeWav16k(chunks, rate);
            if (encoded.durationSec < 0.25) {
              opts.onError('no-speech');
              return;
            }
            if (!opts.sttBaseUrl) {
              opts.onError('no-backend');
              return;
            }
            opts.onProcessing();
            fetch(opts.sttBaseUrl + '/api/stt/transcribe?lang=' + encodeURIComponent(opts.lang), {
              method: 'POST',
              headers: { 'Content-Type': 'audio/wav' },
              body: encoded.blob,
            })
              .then((res) => {
                if (!res.ok) throw new Error('HTTP ' + res.status);
                return res.json();
              })
              .then((data) => {
                if (token !== seq) return;
                const txt = (data && typeof data.text === 'string') ? data.text.trim() : '';
                if (txt.length > 0) opts.onFinal(txt);
                else opts.onError('no-speech');
              })
              .catch(() => {
                if (token !== seq) return;
                opts.onError('network');
              });
          },
        };
        active = session;
        opts.onReady('wav');

        processor.onaudioprocess = (ev) => {
          if (finishing || token !== seq) return;
          const input = ev.inputBuffer.getChannelData(0);
          chunks.push(new Float32Array(input));
          let sum = 0;
          for (let i = 0; i < input.length; i++) sum += input[i] * input[i];
          const rms = Math.sqrt(sum / input.length);
          opts.onLevel(Math.min(1, rms * 10));

          const now = Date.now();
          if (rms > 0.015) {
            heardVoice = true;
            lastVoiceAt = now;
          }
          if ((heardVoice && now - lastVoiceAt > 1600 && now - startedAt > 1200) || now - startedAt > 16000) {
            session.finish(true);
          }
        };

        const zeroGain = audioCtx.createGain();
        zeroGain.gain.value = 0;
        source.connect(processor);
        processor.connect(zeroGain);
        zeroGain.connect(audioCtx.destination);
      })
      .catch((err) => {
        if (token !== seq) return;
        const name = (err && err.name ? String(err.name) : '').toLowerCase();
        if (name.includes('notallowed') || name.includes('permission')) {
          opts.onError('denied');
        } else if (name.includes('notfound')) {
          opts.onError('no-device');
        } else {
          opts.onError('unsupported');
        }
      });
  }

  function startNativeSpeech(token, opts) {
    const SR = window.SpeechRecognition || window.webkitSpeechRecognition;
    if (!SR) {
      if (opts.sttBaseUrl) {
        preferServerStt = true;
        startWavRecorder(token, opts);
      } else {
        opts.onError(isIOSDevice() ? 'ios-safari-unsupported' : 'unsupported');
      }
      return;
    }

    const rec = new SR();
    rec.lang = opts.lang === 'en' ? 'en-US' : 'vi-VN';
    rec.interimResults = true;
    rec.continuous = false;
    rec.maxAlternatives = 1;

    let latestTranscript = '';
    let finished = false;
    let stopRequested = false;
    const startedAt = Date.now();

    function deliverFinal(text) {
      if (finished || token !== seq) return;
      finished = true;
      cleanupActive(true);
      if (text.length > 0) opts.onFinal(text);
      else opts.onError('no-speech');
    }

    const session = {
      mode: 'native',
      rec,
      finish: (submit) => {
        if (finished || token !== seq) return;
        if (!submit) {
          finished = true;
          cleanupActive(false);
          return;
        }
        const text = latestTranscript.trim();
        if (text.length > 0) {
          deliverFinal(text);
          return;
        }
        stopRequested = true;
        try { rec.stop(); } catch (_) {}
        session.timer = setTimeout(() => {
          deliverFinal(latestTranscript.trim());
        }, 700);
      },
    };
    active = session;

    rec.onstart = () => {
      if (token !== seq || finished) return;
      opts.onReady('native');
    };

    rec.onresult = (event) => {
      if (token !== seq || finished) return;
      let combined = '';
      let sawFinal = false;
      for (let i = 0; i < event.results.length; i++) {
        const r = event.results[i];
        if (r && r[0] && r[0].transcript) combined += r[0].transcript;
        if (r && r.isFinal) sawFinal = true;
      }
      latestTranscript = combined.trim();
      if (latestTranscript.length > 0) {
        opts.onPartial(latestTranscript);
        opts.onLevel(0.65);
      }
      if ((sawFinal || stopRequested) && latestTranscript.length > 0) {
        deliverFinal(latestTranscript);
      }
    };

    rec.onerror = (event) => {
      if (token !== seq || finished) return;
      const code = String(event && event.error ? event.error : 'unknown').toLowerCase();
      if (code === 'not-allowed') {
        finished = true;
        cleanupActive(false);
        opts.onError(isIOSDevice() ? 'ios-denied' : 'denied');
        return;
      }
      if (code === 'service-not-allowed') {
        finished = true;
        cleanupActive(false);
        if (opts.sttBaseUrl) {
          preferServerStt = true;
          startWavRecorder(token, opts);
        } else {
          opts.onError(isIOSDevice() ? 'ios-dictation' : 'denied');
        }
        return;
      }
      if (
        code === 'network' ||
        code === 'audio-capture' ||
        code === 'aborted' ||
        code === 'language-not-supported'
      ) {
        if (opts.sttBaseUrl) {
          finished = true;
          cleanupActive(false);
          preferServerStt = true;
          startWavRecorder(token, opts);
        } else {
          finished = true;
          cleanupActive(false);
          opts.onError(code === 'aborted' ? 'no-speech' : code);
        }
        return;
      }
      if (code === 'no-speech') {
        finished = true;
        cleanupActive(false);
        opts.onError('no-speech');
        return;
      }
      finished = true;
      cleanupActive(false);
      opts.onError(code);
    };

    rec.onend = () => {
      if (token !== seq || finished) return;
      const text = latestTranscript.trim();
      if (text.length > 0) {
        deliverFinal(text);
        return;
      }
      if (!isIOSDevice() && Date.now() - startedAt < 1200 && opts.sttBaseUrl) {
        finished = true;
        cleanupActive(false);
        preferServerStt = true;
        startWavRecorder(token, opts);
        return;
      }
      finished = true;
      cleanupActive(false);
      opts.onError('no-speech');
    };

    try {
      rec.start();
    } catch (e) {
      finished = true;
      cleanupActive(false);
      if (opts.sttBaseUrl) {
        preferServerStt = true;
        startWavRecorder(token, opts);
      } else {
        const msg = String(e || '').toLowerCase();
        opts.onError(
          msg.includes('notallowed')
            ? (isIOSDevice() ? 'ios-denied' : 'denied')
            : (isIOSDevice() ? 'ios-dictation' : 'unsupported')
        );
      }
    }
  }

  window.EnergyUpVoice = {
    unlockSpeaker: function () {
      unlockAudioEngines(true);
      refreshVoices();
    },
    playMp3Bytes: function (uint8Bytes, onStart, onEnd, onError) {
      playMp3Bytes(uint8Bytes, onStart, onEnd, onError);
    },
    stopMp3: function () {
      stopMp3Playback();
    },
    speakNative: function (text, lang, onStart, onEnd, onError) {
      setAudioSession('playback');
      return speakNative(text, lang, onStart, onEnd, onError);
    },
    stopNativeSpeech: function () {
      stopNativeSpeech();
    },
    start: function (lang, sttBaseUrl, onReady, onPartial, onLevel, onProcessing, onFinal, onError) {
      stopNativeSpeech();
      stopMp3Playback();
      cleanupActive(false);
      setAudioSession('play-and-record');
      const token = ++seq;
      const validStt = isUsableSttBase(sttBaseUrl) ? sttBaseUrl : '';
      const opts = {
        lang: lang === 'en' ? 'en' : 'vi',
        sttBaseUrl: validStt,
        onReady: onReady || function () {},
        onPartial: onPartial || function () {},
        onLevel: onLevel || function () {},
        onProcessing: onProcessing || function () {},
        onFinal: onFinal || function () {},
        onError: onError || function () {},
      };
      if (preferServerStt && validStt) {
        startWavRecorder(token, opts);
      } else {
        startNativeSpeech(token, opts);
      }
    },
    stopAndSubmit: function () {
      if (active && typeof active.finish === 'function') {
        active.finish(true);
      }
    },
    cancel: function () {
      seq++;
      cleanupActive(false);
    },
  };
})();

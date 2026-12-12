/* Cross-browser & iOS Safari-safe Voice Recognizer + Native Speaker TTS for EnergyUp:
 * - Calls native W3C SpeechRecognition / webkitSpeechRecognition SYNCHRONOUSLY
 *   inside the user tap gesture (mandatory for iPhone/iPad Safari!).
 * - Unlocks iOS Safari window.speechSynthesis speaker audio on first touch/click,
 *   handles iOS mic-to-speaker audio route handoff delay (~320ms), and picks
 *   Apple's native Vietnamese Female (`Linh`) / English Female (`Samantha`) voices
 *   without ever falling back to Windows English Male (`Microsoft David`).
 */
(function () {
  if (window.EnergyUpVoice) return;

  let seq = 0;
  let speakSeq = 0;
  let preferServerStt = false;
  let active = null;
  let lastMicEndedAt = 0;
  let speakerUnlocked = false;
  let cachedVoices = [];
  let activeUtterance = null;
  let speakDelayTimer = null;
  let speakResumeTimer = null;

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

  // Unlock iOS Safari speaker audio on the user's very first touch/click anywhere
  // so subsequent async doctor replies after mic input play cleanly through loudspeaker!
  function unlockSpeaker(force) {
    if (speakerUnlocked && !force) return;
    if (!window.speechSynthesis || typeof window.SpeechSynthesisUtterance !== 'function') return;
    // Do not interrupt active mic recording or active speech
    if (active || window.speechSynthesis.speaking) return;
    speakerUnlocked = true;
    try {
      refreshVoices();
      const u = new SpeechSynthesisUtterance(' ');
      u.volume = 0;
      u.rate = 2;
      window.speechSynthesis.speak(u);
    } catch (_) {}
  }

  function onFirstUserTouch() {
    unlockSpeaker(false);
    window.removeEventListener('touchend', onFirstUserTouch, true);
    window.removeEventListener('click', onFirstUserTouch, true);
  }
  window.addEventListener('touchend', onFirstUserTouch, { capture: true, passive: true });
  window.addEventListener('click', onFirstUserTouch, { capture: true, passive: true });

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
    if (speakDelayTimer) { clearTimeout(speakDelayTimer); speakDelayTimer = null; }
    if (speakResumeTimer) { clearInterval(speakResumeTimer); speakResumeTimer = null; }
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
    const voice = pickStrictVoice(lang);
    const voices = refreshVoices();

    // Strict language lock: on Windows/desktop where voices are loaded and NO Vietnamese
    // system voice exists, refuse to fall back to Windows English Male (Microsoft David).
    // On Apple iOS/macOS Safari, iOS natively speaks 'vi-VN' (Linh) / 'en-US' (Samantha)
    // even when getVoices() is still warming up.
    if (!voice && !(isAppleBrowser() || voices.length === 0)) {
      if (onError) onError();
      return false;
    }

    const wasSpeaking = window.speechSynthesis.speaking || window.speechSynthesis.pending;
    stopNativeSpeech();
    const token = ++speakSeq;

    // Give iOS Safari ~320ms after mic closes to switch hardware route back to loudspeaker,
    // and ~80ms after cancel() to avoid Safari's cancel-then-speak silent drop bug.
    const msSinceMic = Date.now() - lastMicEndedAt;
    const micHandoffWait = isIOSDevice() && msSinceMic < 600 ? 340 : 0;
    const cancelWait = wasSpeaking ? 90 : 0;
    const delay = Math.max(micHandoffWait, cancelWait, 20);

    speakDelayTimer = setTimeout(() => {
      if (token !== speakSeq) return;
      try {
        const u = new SpeechSynthesisUtterance(text);
        u.lang = voice && voice.lang ? voice.lang : (isVi ? 'vi-VN' : 'en-US');
        if (voice) u.voice = voice;
        u.volume = 1.0;
        u.rate = isIOSDevice() ? 0.98 : 1.0;
        u.pitch = 1.04;

        let ended = false;
        function finishOk() {
          if (ended || token !== speakSeq) return;
          ended = true;
          if (speakResumeTimer) { clearInterval(speakResumeTimer); speakResumeTimer = null; }
          activeUtterance = null;
          if (onEnd) onEnd();
        }

        u.onstart = () => {
          if (token !== speakSeq) return;
          if (onStart) onStart();
        };
        u.onend = finishOk;
        u.onerror = () => {
          if (ended || token !== speakSeq) return;
          ended = true;
          if (speakResumeTimer) { clearInterval(speakResumeTimer); speakResumeTimer = null; }
          activeUtterance = null;
          if (onError) onError();
        };

        // Keep strong JS reference so Safari GC never drops utterance mid-sentence!
        activeUtterance = u;
        if (onStart) onStart();
        window.speechSynthesis.speak(u);

        // Safari keep-alive resume tick + safety completion fallback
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
          if (ticks > 3 && !window.speechSynthesis.speaking && !window.speechSynthesis.pending) {
            finishOk();
          }
        }, 500);
      } catch (_) {
        if (token === speakSeq && onError) onError();
      }
    }, delay);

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
      unlockSpeaker(true);
    },
    speakNative: function (text, lang, onStart, onEnd, onError) {
      return speakNative(text, lang, onStart, onEnd, onError);
    },
    stopNativeSpeech: function () {
      stopNativeSpeech();
    },
    start: function (lang, sttBaseUrl, onReady, onPartial, onLevel, onProcessing, onFinal, onError) {
      stopNativeSpeech();
      cleanupActive(false);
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

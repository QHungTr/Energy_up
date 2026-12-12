/* Dual-engine browser Voice Recognizer for EnergyUp:
 * 1. Primary: Native W3C SpeechRecognition (exact BCP-47 'vi-VN' / 'en-US')
 * 2. Automatic seamless failover: 16kHz mono PCM WAV recorder -> POST /api/stt/transcribe
 *    (ensures mic works even in embedded WebViews, Firefox, or browsers without Google STT key).
 */
(function () {
  if (window.EnergyUpVoice) return;

  let seq = 0;
  let preferServerStt = false;
  let active = null;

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
    view.setUint16(20, 1, true); // PCM
    view.setUint16(22, 1, true); // Mono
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

  function cleanupActive() {
    const cur = active;
    active = null;
    if (!cur) return;
    if (cur.timer) clearTimeout(cur.timer);
    if (cur.rec) {
      try { cur.rec.onresult = null; cur.rec.onerror = null; cur.rec.onend = null; cur.rec.abort(); } catch (_) {}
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
            cleanupActive();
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
                if (txt.length > 0) {
                  opts.onFinal(txt);
                } else {
                  opts.onError('no-speech');
                }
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
          const level = Math.min(1, rms * 10);
          opts.onLevel(level);

          const now = Date.now();
          if (rms > 0.015) {
            heardVoice = true;
            lastVoiceAt = now;
          }
          // Auto-finish 1.6s after user pauses speaking, or at 16s max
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
      preferServerStt = true;
      startWavRecorder(token, opts);
      return;
    }

    const rec = new SR();
    rec.lang = opts.lang === 'en' ? 'en-US' : 'vi-VN';
    rec.interimResults = true;
    rec.continuous = false;
    rec.maxAlternatives = 1;

    let latestTranscript = '';
    let finished = false;
    const startedAt = Date.now();

    const session = {
      mode: 'native',
      rec,
      finish: (submit) => {
        if (finished || token !== seq) return;
        finished = true;
        const text = latestTranscript.trim();
        cleanupActive();
        if (!submit) return;
        if (text.length > 0) {
          opts.onFinal(text);
        } else {
          opts.onError('no-speech');
        }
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
        if (r && r[0] && r[0].transcript) {
          combined += r[0].transcript;
        }
        if (r && r.isFinal) sawFinal = true;
      }
      latestTranscript = combined.trim();
      if (latestTranscript.length > 0) {
        opts.onPartial(latestTranscript);
        opts.onLevel(0.65);
      }
      if (sawFinal && latestTranscript.length > 0) {
        session.finish(true);
      }
    };

    rec.onerror = (event) => {
      if (token !== seq || finished) return;
      const code = String(event && event.error ? event.error : 'unknown').toLowerCase();
      if (code === 'not-allowed') {
        finished = true;
        cleanupActive();
        opts.onError('denied');
        return;
      }
      // Seamless automatic failover to PCM WAV recorder -> /api/stt/transcribe!
      if (
        code === 'network' ||
        code === 'service-not-allowed' ||
        code === 'audio-capture' ||
        code === 'aborted' ||
        code === 'language-not-supported'
      ) {
        finished = true;
        cleanupActive();
        if (opts.sttBaseUrl) {
          preferServerStt = true;
          startWavRecorder(token, opts);
        } else {
          opts.onError('network');
        }
        return;
      }
      if (code === 'no-speech') {
        finished = true;
        cleanupActive();
        opts.onError('no-speech');
        return;
      }
      finished = true;
      cleanupActive();
      opts.onError(code);
    };

    rec.onend = () => {
      if (token !== seq || finished) return;
      const text = latestTranscript.trim();
      if (text.length > 0) {
        session.finish(true);
        return;
      }
      // If WebSpeech silently died quickly (< 1.2s), switch straight to WAV recorder!
      if (Date.now() - startedAt < 1200 && opts.sttBaseUrl) {
        finished = true;
        cleanupActive();
        preferServerStt = true;
        startWavRecorder(token, opts);
        return;
      }
      finished = true;
      cleanupActive();
      opts.onError('no-speech');
    };

    try {
      rec.start();
    } catch (_) {
      finished = true;
      cleanupActive();
      if (opts.sttBaseUrl) {
        preferServerStt = true;
        startWavRecorder(token, opts);
      } else {
        opts.onError('unsupported');
      }
    }
  }

  window.EnergyUpVoice = {
    start: function (lang, sttBaseUrl, onReady, onPartial, onLevel, onProcessing, onFinal, onError) {
      cleanupActive();
      const token = ++seq;
      const opts = {
        lang: lang === 'en' ? 'en' : 'vi',
        sttBaseUrl: sttBaseUrl || '',
        onReady: onReady || function () {},
        onPartial: onPartial || function () {},
        onLevel: onLevel || function () {},
        onProcessing: onProcessing || function () {},
        onFinal: onFinal || function () {},
        onError: onError || function () {},
      };
      if (preferServerStt && opts.sttBaseUrl) {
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
      cleanupActive();
    },
  };
})();

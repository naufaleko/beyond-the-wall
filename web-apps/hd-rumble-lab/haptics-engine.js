// PS5 DualSense-inspired Haptic Envelope -> S10+ LRA PWM Compiler + Acoustic-Tactile Synth

let sharedAudioCtx = null;
let sharedNoiseBuffer = null;

function ensureAudioContext() {
  const AudioCtor = window.AudioContext || window.webkitAudioContext;
  if (!AudioCtor) return null;
  if (!sharedAudioCtx) {
    sharedAudioCtx = new AudioCtor();
  }
  if (sharedAudioCtx.state === 'suspended') {
    sharedAudioCtx.resume().catch(() => {});
  }
  return sharedAudioCtx;
}

function getNoiseBuffer(ctx) {
  if (sharedNoiseBuffer && sharedNoiseBuffer.sampleRate === ctx.sampleRate) {
    return sharedNoiseBuffer;
  }
  const len = Math.floor(ctx.sampleRate * 1.5);
  const buf = ctx.createBuffer(1, len, ctx.sampleRate);
  const data = buf.getChannelData(0);
  for (let i = 0; i < len; i += 1) {
    data[i] = Math.random() * 2 - 1;
  }
  sharedNoiseBuffer = buf;
  return buf;
}

function seededRand(seedStr) {
  let h = 2166136261;
  for (let i = 0; i < seedStr.length; i += 1) {
    h ^= seedStr.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return () => {
    h += 0x6d2b79f5;
    let t = Math.imul(h ^ (h >>> 15), 1 | h);
    t ^= t + Math.imul(t ^ (t >>> 7), 61 | t);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function sampleEnvelope(keyframes, tNorm) {
  if (!Array.isArray(keyframes) || keyframes.length === 0) return 0;
  if (tNorm <= keyframes[0].t) return keyframes[0].amp;
  const last = keyframes[keyframes.length - 1];
  if (tNorm >= last.t) return last.amp;

  for (let i = 0; i < keyframes.length - 1; i += 1) {
    const a = keyframes[i];
    const b = keyframes[i + 1];
    if (tNorm >= a.t && tNorm <= b.t) {
      const span = Math.max(0.0001, b.t - a.t);
      const u = (tNorm - a.t) / span;
      return a.amp + (b.amp - a.amp) * u;
    }
  }
  return 0;
}

// Compiles a continuous 0..1 DualSense amplitude envelope into LRA-friendly PWM [on, off, ...] ms pulses.
export function compileEnvelopeToPwm(cue, options = {}) {
  const scale = Number(options.scale ?? 1.0);
  const minPulseMs = Math.max(6, Math.min(50, Math.round(Number(options.minPulseMs ?? 16))));
  const pwmFrameMs = Math.max(14, Math.min(70, Math.round(Number(options.pwmFrameMs ?? 24))));
  const gapOffset = Math.round(Number(options.gapOffset ?? 0));

  if (Array.isArray(cue.rawPattern) && cue.rawPattern.length > 0) {
    return cue.rawPattern.map((ms, idx) =>
      idx % 2 === 0 ? Math.max(minPulseMs, Math.round(ms * scale)) : Math.max(2, ms + gapOffset),
    );
  }

  const totalMs = Math.max(24, Math.round((cue.durationMs || 220) * scale));
  const keyframes = cue.keyframes || [
    { t: 0, amp: 1 },
    { t: 1, amp: 0 },
  ];
  const texture = cue.texture || 'smooth';
  const rand = seededRand(cue.id || 'cue');

  const raw = [];
  const pushSegment = (isOn, ms) => {
    const dur = Math.max(1, Math.round(ms));
    if (raw.length === 0) {
      if (isOn) raw.push(dur);
      return;
    }
    const lastIsOn = raw.length % 2 === 1;
    if (lastIsOn === isOn) {
      raw[raw.length - 1] += dur;
    } else {
      raw.push(dur);
    }
  };

  if (texture === 'rain' || texture === 'gravel') {
    // Tight stochastic micro-impulses so surface texture feels continuous instead of sparse taps.
    let cursor = 0;
    while (cursor < totalMs) {
      const tNorm = cursor / totalMs;
      const amp = sampleEnvelope(keyframes, tNorm);
      if (amp > 0.12) {
        const pulse = Math.round(minPulseMs + (texture === 'gravel' ? 6 : 3) * amp * (0.7 + rand() * 0.45));
        const gapBase = texture === 'rain' ? 18 - amp * 8 : 13 - amp * 6;
        const gap = Math.max(3, Math.round(gapBase * (0.6 + rand() * 0.7) + gapOffset));
        pushSegment(true, pulse);
        pushSegment(false, gap);
        cursor += pulse + gap;
      } else {
        const step = 12;
        pushSegment(false, step);
        cursor += step;
      }
    }
  } else {
    let cursor = 0;
    while (cursor < totalMs) {
      const frame = Math.min(pwmFrameMs, totalMs - cursor);
      const tMid = (cursor + frame * 0.5) / totalMs;
      let amp = sampleEnvelope(keyframes, tMid);

      if (texture === 'metal') {
        amp = Math.max(0, Math.min(1, amp * (0.78 + rand() * 0.35)));
      } else if (texture === 'crunch') {
        amp = Math.max(0, Math.min(1, amp * (rand() > 0.22 ? 1.0 : 0.48)));
      } else if (texture === 'organic') {
        amp = Math.max(0, Math.min(1, amp * (0.88 + rand() * 0.2)));
      }

      if (amp < 0.08) {
        pushSegment(false, Math.max(4, Math.round(frame * 0.75) + Math.max(0, gapOffset)));
      } else if (amp >= 0.72 && frame >= minPulseMs) {
        // Fuse high-energy peaks into a solid continuous motor drive without micro-gaps.
        pushSegment(true, frame);
      } else {
        const curved = Math.pow(amp, 1.05);
        const maxGap = Math.max(3, Math.min(10, frame - minPulseMs));
        const baseGap = Math.round(maxGap * (1 - curved));
        const offMs = Math.max(2, baseGap + gapOffset);
        const onMs = Math.max(minPulseMs, frame - offMs);
        pushSegment(true, onMs);
        pushSegment(false, offMs);
      }
      cursor += frame;
    }
  }

  // Trim trailing silence so total duration matches active envelope cleanly.
  if (raw.length > 1 && raw.length % 2 === 0) {
    raw.pop();
  }
  return raw.length > 0 ? raw.slice(0, 64) : [minPulseMs];
}

// Multi-layer DualSense acoustic-tactile synth: sub-bass chassis punch + filtered noise + metallic transient.
export function playDualSenseSynth(cue, durationMs, enabled = true) {
  if (!enabled) return;
  const ctx = ensureAudioContext();
  if (!ctx) return;

  const now = ctx.currentTime;
  const durSec = Math.max(0.06, Math.min(2.4, durationMs / 1000));
  const synth = cue.synth || {};
  const subHz = synth.subHz || 64;
  const pitchDrop = synth.pitchDrop ?? 0.55;
  const noiseMix = synth.noiseMix ?? 0.22;
  const noiseFreq = synth.noiseFreq || 850;
  const metalHz = synth.metalHz || 0;
  const keyframes = cue.keyframes || [
    { t: 0, amp: 1 },
    { t: 1, amp: 0 },
  ];

  const master = ctx.createGain();
  master.gain.setValueAtTime(0.001, now);
  keyframes.forEach((kf) => {
    const t = now + Math.max(0, Math.min(1, kf.t)) * durSec;
    master.gain.linearRampToValueAtTime(Math.max(0.001, kf.amp * 0.32), t);
  });
  master.gain.exponentialRampToValueAtTime(0.0008, now + durSec + 0.03);
  master.connect(ctx.destination);

  // Layer 1: Sub-bass body punch (resonates Samsung S10+ stereo AKG chassis in hand)
  const subOsc = ctx.createOscillator();
  const subGain = ctx.createGain();
  subOsc.type = 'sine';
  subOsc.frequency.setValueAtTime(subHz * (1 + pitchDrop * 0.6), now);
  subOsc.frequency.exponentialRampToValueAtTime(Math.max(32, subHz * (1 - pitchDrop * 0.35)), now + durSec);
  subGain.gain.setValueAtTime(0.85, now);
  subOsc.connect(subGain);
  subGain.connect(master);
  subOsc.start(now);
  subOsc.stop(now + durSec + 0.04);

  // Layer 2: Bandpass-filtered tactile noise (gravel, crunch, metal scrape, monster breath)
  if (noiseMix > 0.01) {
    const noiseSrc = ctx.createBufferSource();
    noiseSrc.buffer = getNoiseBuffer(ctx);
    const filter = ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.setValueAtTime(noiseFreq, now);
    filter.Q.setValueAtTime(cue.texture === 'metal' ? 4.5 : 1.4, now);
    const nGain = ctx.createGain();
    nGain.gain.setValueAtTime(noiseMix, now);
    noiseSrc.connect(filter);
    filter.connect(nGain);
    nGain.connect(master);
    noiseSrc.start(now);
    noiseSrc.stop(now + durSec + 0.04);
  }

  // Layer 3: High-frequency metallic transient ping (parry deflect, armor crack)
  if (metalHz > 0) {
    const ringOsc = ctx.createOscillator();
    const ringGain = ctx.createGain();
    ringOsc.type = 'triangle';
    ringOsc.frequency.setValueAtTime(metalHz, now);
    ringOsc.frequency.exponentialRampToValueAtTime(metalHz * 0.86, now + Math.min(0.18, durSec));
    ringGain.gain.setValueAtTime(0.24, now);
    ringGain.gain.exponentialRampToValueAtTime(0.001, now + Math.min(0.22, durSec));
    ringOsc.connect(ringGain);
    ringGain.connect(ctx.destination);
    ringOsc.start(now);
    ringOsc.stop(now + Math.min(0.24, durSec + 0.02));
  }
}

export function playTriggerTickAudio(tension, enabled = true, isRelease = false) {
  if (!enabled) return;
  const ctx = ensureAudioContext();
  if (!ctx) return;
  const now = ctx.currentTime;
  const osc = ctx.createOscillator();
  const gain = ctx.createGain();
  if (isRelease) {
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(160 + tension * 220, now);
    osc.frequency.exponentialRampToValueAtTime(52, now + 0.14);
    gain.gain.setValueAtTime(0.22, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.15);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.16);
    return;
  }
  osc.type = 'sine';
  osc.frequency.setValueAtTime(95 + tension * 190, now);
  gain.gain.setValueAtTime(0.05 + tension * 0.09, now);
  gain.gain.exponentialRampToValueAtTime(0.001, now + 0.028);
  osc.connect(gain);
  gain.connect(ctx.destination);
  osc.start(now);
  osc.stop(now + 0.032);
}

// Optional Web Gamepad API dual-rumble if a real PS5 DualSense / Xbox controller is connected.
export function fireGamepadDualRumble(cue, durationMs) {
  if (typeof navigator === 'undefined' || typeof navigator.getGamepads !== 'function') return false;
  let fired = false;
  const pads = navigator.getGamepads();
  const peakAmp = Math.max(...(cue.keyframes || [{ amp: 0.7 }]).map((k) => k.amp));
  const strong = Math.min(1, peakAmp * (cue.synth?.subHz && cue.synth.subHz < 90 ? 1.0 : 0.7));
  const weak = Math.min(1, peakAmp * (cue.texture === 'metal' || cue.texture === 'gravel' ? 0.95 : 0.55));

  for (const pad of pads) {
    if (!pad || !pad.vibrationActuator || typeof pad.vibrationActuator.playEffect !== 'function') continue;
    try {
      pad.vibrationActuator.playEffect('dual-rumble', {
        startDelay: 0,
        duration: Math.min(1500, Math.round(durationMs)),
        strongMagnitude: strong,
        weakMagnitude: weak,
      });
      fired = true;
    } catch (_) {}
  }
  return fired;
}

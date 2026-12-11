#!/usr/bin/env python3
"""Synthesize the full clean SFX/music library for StormSiege (procedural, CC0).
44.1 kHz 16-bit WAV, trimmed, 5-10ms edge fades, peak <= -1 dBFS."""
import numpy as np
import wave, os, struct

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(42)


def ensure(d):
    os.makedirs(d, exist_ok=True)


def fade(sig, fin=0.006, fout=0.010):
    n_in, n_out = int(SR * fin), int(SR * fout)
    if len(sig) > n_in + n_out:
        sig[:n_in] *= np.linspace(0, 1, n_in)
        sig[-n_out:] *= np.linspace(1, 0, n_out)
    return sig


def norm(sig, peak_db=-1.0):
    peak = np.max(np.abs(sig)) + 1e-9
    target = 10 ** (peak_db / 20)
    return sig / peak * target


def save(sig, path, peak_db=-1.0):
    ensure(os.path.dirname(path))
    sig = np.clip(norm(sig, peak_db), -1, 1)
    pcm = (sig * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def t(dur):
    return np.arange(int(SR * dur)) / SR


def env_exp(n, tau):
    return np.exp(-np.arange(n) / (SR * tau))


def lpf(sig, alpha):
    out = np.empty_like(sig)
    acc = 0.0
    for i in range(len(sig)):
        acc += alpha * (sig[i] - acc)
        out[i] = acc
    return out


def lpf_fast(sig, alpha, passes=1):
    out = sig.copy()
    for _ in range(passes):
        acc = np.zeros_like(out)
        a = np.concatenate(([0], out[:-1]))
        # simple one-pole via cumulative approximation is unstable; do loop-lite with lfilter-like recursion
        b = alpha
        y = np.zeros_like(out)
        for i in range(len(out)):
            y[i] = (1 - b) * (out[i] + b * (y[i-1] if i else 0))
        out = y
    return out


def noise_burst(dur, tau, low=0.0, high=1.0):
    n = int(SR * dur)
    sig = (rng.random(n) * 2 - 1)
    sig = lpf(sig, 0.35)
    sig *= env_exp(n, tau)
    return sig


def gunshot(dur=0.22, crack=0.004, body_tau=0.045, tail_tau=0.09, pitch=1.0, mech=True):
    """Layered shot: supersonic crack + powder body + mech click + tail."""
    n = int(SR * dur)
    sig = np.zeros(n)
    # crack
    k = int(SR * crack)
    sig[:k] += (rng.random(k) * 2 - 1) * 2.2
    # body: filtered noise burst
    body = noise_burst(dur, body_tau)
    sig += body * 1.6
    # low thump
    th = np.sin(2 * np.pi * (95 * pitch) * t(dur)) * env_exp(n, 0.03) * 0.9
    sig += th
    # mech click
    if mech:
        c0 = int(0.02 * SR)
        ck = (rng.random(int(0.006 * SR)) * 2 - 1) * 0.4
        sig[c0:c0 + len(ck)] += ck
    # tail
    tail = noise_burst(dur, tail_tau) * 0.35
    sig += np.roll(tail, int(0.01 * SR))
    return fade(sig, 0.0005, 0.008)


def distant_shot(dur=0.5):
    n = int(SR * dur)
    sig = noise_burst(dur, 0.16)
    sig = lpf(sig, 0.12)
    sig += np.sin(2 * np.pi * 70 * t(dur)) * env_exp(n, 0.12) * 0.5
    return fade(sig)


def reload(pitch=1.0):
    dur = 1.4; sig = np.zeros(int(SR * dur))
    clicks = [(0.05, 0.5), (0.32, 0.7), (0.55, 0.55), (0.95, 0.8), (1.15, 0.6)]
    for pos, amp in clicks:
        k = int(0.02 * SR)
        st = int(pos * SR * pitch)
        seg = (rng.random(k) * 2 - 1)
        seg = lpf(seg, 0.5) * env_exp(k, 0.004) * amp
        sig[st:st + k] += seg
    return fade(sig)


def dry_fire():
    dur = 0.08; k = int(0.012 * SR)
    sig = np.zeros(int(SR * dur))
    seg = lpf(rng.random(k) * 2 - 1, 0.6) * env_exp(k, 0.003)
    sig[int(0.02 * SR):int(0.02 * SR) + k] += seg * 0.9
    return fade(sig)


def footstep(surface="sand"):
    dur = 0.16
    n = int(SR * dur)
    if surface == "sand":
        sig = lpf(noise_burst(dur, 0.045), 0.5) * 0.8
    elif surface == "stone":
        sig = noise_burst(dur, 0.02)
        sig += np.sin(2 * np.pi * 180 * t(dur)) * env_exp(n, 0.012) * 0.25
    elif surface == "wood":
        sig = noise_burst(dur, 0.025)
        sig += np.sin(2 * np.pi * 120 * t(dur)) * env_exp(n, 0.03) * 0.6
    elif surface == "metal":
        sig = noise_burst(dur, 0.03)
        sig += np.sin(2 * np.pi * 320 * t(dur)) * env_exp(n, 0.05) * 0.35
        sig += np.sin(2 * np.pi * 517 * t(dur)) * env_exp(n, 0.04) * 0.2
    else:  # grass
        sig = lpf(noise_burst(dur, 0.05), 0.6) * 0.7
        sig += noise_burst(dur, 0.09) * 0.25
    return fade(sig)


def impact(material="stone"):
    dur = 0.12
    n = int(SR * dur)
    sig = noise_burst(dur, 0.015)
    if material == "metal":
        sig += np.sin(2 * np.pi * 830 * t(dur)) * env_exp(n, 0.05) * 0.4
        sig += np.sin(2 * np.pi * 1240 * t(dur)) * env_exp(n, 0.03) * 0.25
    elif material == "wood":
        sig += np.sin(2 * np.pi * 240 * t(dur)) * env_exp(n, 0.02) * 0.4
    elif material == "flesh":
        sig = lpf(sig, 0.3)
        sig += np.sin(2 * np.pi * 110 * t(dur)) * env_exp(n, 0.02) * 0.5
    else:  # stone/concrete
        sig += noise_burst(dur, 0.04) * 0.3
    return fade(sig)


def hitmarker():
    dur = 0.07
    sig = np.sin(2 * np.pi * 1600 * t(dur)) * env_exp(int(SR * dur), 0.012)
    sig += np.sin(2 * np.pi * 2400 * t(dur)) * env_exp(int(SR * dur), 0.008) * 0.5
    return fade(sig, 0.002, 0.01)


def voice_grunt(f0=140, dur=0.28, pain=True):
    tt = t(dur)
    vib = 1 + 0.06 * np.sin(2 * np.pi * 6 * tt)
    ph = np.cumsum(2 * np.pi * f0 * vib / SR)
    sig = np.zeros(len(tt))
    for h in range(1, 9):
        sig += np.sin(h * ph) / h ** 1.4
    sig = lpf(sig, 0.4)
    n = len(tt)
    sig *= np.sin(np.pi * np.clip(np.arange(n) / n, 0, 1)) ** 1.5
    if pain:
        sig += noise_burst(dur, 0.1) * 0.12
    return fade(sig)


def explosion(dur=1.6, big=1.0):
    n = int(SR * dur)
    sig = noise_burst(dur, 0.28 * big)
    sig = lpf(sig, 0.5)
    sub = np.sin(2 * np.pi * 45 * t(dur)) * env_exp(n, 0.35 * big)
    crackle = noise_burst(dur, 0.05) * env_exp(n, 0.4) * 0.3
    sig = sig * 1.4 + sub * 1.2 + crackle
    return fade(sig, 0.001, 0.05)


def wind_loop(dur=8.0, gusts=True):
    n = int(SR * dur)
    base = lpf(rng.random(n) * 2 - 1, 0.04)
    if gusts:
        lfo = 0.6 + 0.4 * np.sin(2 * np.pi * 0.11 * t(dur)) * np.sin(2 * np.pi * 0.043 * t(dur) + 1.3)
        base *= lfo
    # seamless loop: crossfade end into start
    x = int(SR * 1.0)
    base[:x] = base[:x] * np.linspace(0, 1, x) + base[-x:] * np.linspace(1, 0, x)
    return base[:n - x]


def waves_loop(dur=8.0):
    n = int(SR * dur)
    base = lpf(rng.random(n) * 2 - 1, 0.05)
    swell = 0.5 + 0.5 * np.sin(2 * np.pi * 0.12 * t(dur)) ** 2
    base *= swell
    hiss = lpf(rng.random(n) * 2 - 1, 0.15) * (0.3 + 0.7 * swell) * 0.4
    sig = base + hiss
    x = int(SR * 1.0)
    sig[:x] = sig[:x] * np.linspace(0, 1, x) + sig[-x:] * np.linspace(1, 0, x)
    return sig[:n - x]


def music_menu(dur=16.0):
    """Dark ambient pad loop, D minor."""
    tt = t(dur)
    sig = np.zeros(len(tt))
    roots = [73.42, 87.31, 65.41, 98.0]  # D2 F2 C2 G2
    seg = dur / len(roots)
    for i, f in enumerate(roots):
        s0 = int(i * seg * SR); s1 = int((i + 1) * seg * SR)
        tone = np.zeros(s1 - s0)
        for h, a in [(1, 1), (2, .5), (3, .3), (4.01, .18), (6, .08)]:
            tone += a * np.sin(2 * np.pi * f * h * t(seg))
        env = np.sin(np.pi * np.arange(s1 - s0) / (s1 - s0)) ** 1.2
        sig[s0:s1] += lpf(tone, 0.3) * env
    sig = lpf(sig, 0.5)
    x = int(SR * 2.0)
    sig[:x] = sig[:x] * np.linspace(0, 1, x) + sig[-x:] * np.linspace(1, 0, x)
    return sig[:len(sig) - x]


def music_combat(dur=8.0, bpm=132):
    """Percussive combat loop with driving low pulse."""
    tt = t(dur)
    sig = np.zeros(len(tt))
    beat = 60.0 / bpm
    n_beats = int(dur / beat)
    for b in range(n_beats):
        st = int(b * beat * SR)
        # kick
        kd = 0.14; kn = int(kd * SR)
        f = np.linspace(120, 45, kn)
        kick = np.sin(np.cumsum(2 * np.pi * f / SR)) * env_exp(kn, 0.05)
        sig[st:st + kn] += kick * (1.0 if b % 2 == 0 else 0.8)
        # snare-ish on off beats
        if b % 2 == 1:
            sn = noise_burst(0.12, 0.03) * 0.6
            sig[st:st + len(sn)] += sn
        # hat
        h = noise_burst(0.03, 0.006) * 0.25
        hs = st + int(beat * 0.5 * SR)
        if hs + len(h) < len(sig):
            sig[hs:hs + len(h)] += h
    # low drone
    sig += lpf(np.sin(2 * np.pi * 55 * tt), 0.5) * 0.25
    x = int(SR * 0.5)
    sig[:x] = sig[:x] * np.linspace(0, 1, x) + sig[-x:] * np.linspace(1, 0, x)
    return sig[:len(sig) - x]


def ui_click(f=900, dur=0.05):
    sig = np.sin(2 * np.pi * f * t(dur)) * env_exp(int(SR * dur), 0.012)
    return fade(sig, 0.002, 0.008)


def build():
    w = lambda sub, name, sig, db=-1.0: save(sig, os.path.join(OUT, sub, name), db)
    # weapons
    for i in range(4):
        w("weapons", f"rifle_{i+1}.wav", gunshot(0.22, pitch=1.0 + i * 0.03))
    for i in range(3):
        w("weapons", f"smg_{i+1}.wav", gunshot(0.14, body_tau=0.03, pitch=1.35 + i * 0.03))
    for i in range(2):
        w("weapons", f"sniper_{i+1}.wav", gunshot(0.45, body_tau=0.07, tail_tau=0.2, pitch=0.7))
    for i in range(3):
        w("weapons", f"pistol_{i+1}.wav", gunshot(0.16, body_tau=0.035, pitch=1.2))
    for i in range(2):
        w("weapons", f"shotgun_{i+1}.wav", gunshot(0.35, body_tau=0.09, pitch=0.85))
    for i in range(3):
        w("weapons", f"distant_{i+1}.wav", distant_shot(), -6.0)
    w("weapons", "reload_rifle.wav", reload())
    w("weapons", "reload_pistol.wav", reload(0.8))
    w("weapons", "dry_fire.wav", dry_fire())
    w("weapons", "grenade_bounce.wav", impact("metal"), -4.0)
    # impacts
    for m in ("stone", "metal", "wood", "flesh", "sand"):
        for i in range(3):
            s = impact(m if m != "sand" else "stone")
            if m == "sand":
                s = lpf(s, 0.3)
            w("impacts", f"{m}_{i+1}.wav", s, -3.0)
    w("impacts", "hitmarker.wav", hitmarker(), -6.0)
    # footsteps
    for surf in ("sand", "stone", "wood", "metal", "grass"):
        for i in range(4):
            s = footstep(surf)
            s = s * (0.9 + rng.random() * 0.2)
            w("footsteps", f"{surf}_{i+1}.wav", s, -6.0)
    # voices
    for i in range(3):
        w("voices", f"pain_{i+1}.wav", voice_grunt(150 + i * 25), -4.0)
    for i in range(2):
        w("voices", f"death_{i+1}.wav", voice_grunt(110 - i * 15, 0.5), -4.0)
    # explosions
    for i in range(3):
        w("explosions", f"explosion_{i+1}.wav", explosion(1.4 + i * 0.3), -1.5)
    # ambience
    w("ambience", "desert_wind.wav", wind_loop(), -10.0)
    w("ambience", "island_waves.wav", waves_loop(), -10.0)
    w("ambience", "castle_wind.wav", wind_loop(10.0), -12.0)
    # music
    w("music", "menu_theme.wav", music_menu(), -9.0)
    w("music", "combat_theme.wav", music_combat(), -8.0)
    # ui
    w("ui", "click.wav", ui_click(), -12.0)
    w("ui", "hover.wav", ui_click(1300, 0.03), -16.0)
    w("ui", "buy.wav", ui_click(700, 0.09), -10.0)
    w("ui", "error.wav", ui_click(240, 0.12), -10.0)
    print("audio done")


if __name__ == "__main__":
    build()

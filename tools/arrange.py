"""Render the camp's three original tunes, one loop per instrument.
Run python3 tools/arrange.py with NumPy, SciPy, FFmpeg, libfluidsynth and the
TimGM6mb GM instrument bank installed. No player needs these tools.
"""
import ctypes as ct
from ctypes.util import find_library
from pathlib import Path
import os
import re
import subprocess
import numpy as np
from scipy import signal

RATE = 24000
OUT = Path(__file__).resolve().parents[1] / 'songs'
BANK = os.getenv('GM_BANK', '/usr/share/sounds/sf2/TimGM6mb.sf2')
# Each bar gives its chord and the tune. Durations are in eighth notes, with
# one by default. Uppercase is the next octave, dots are rests. Keys define
# the accidentals. All layers share this grid, including the pickup to bar 1.
SCORES = {
    'boots': (120, 4, 'G', """
    G  g2bdb2ag | D  f2a2d2.f | G  gba2b2d2 | C  e2g2C3b
    Am a2eaC2ba | G  b2g2d2gb | A  a2e2a2bC | D  D3C a2fd
    G  b3a g2bd | C  C2e2g2bC | G  D2bDg2ab | D  a2f2d2.f
    Em g2bg e2fg | C  e2g2C2bg | D  afdaD2f2 | G  g4.2db
    """),
    'soup': (100, 3, 'D', """
    D  f3agf | A  e2a3e | D  d2faD2 | G  b3ag2
    D  a2fdaf | Em g2e3f | A  e2ceag | D  f4.a
    Bm b2dfb2 | F#m a3gf2 | G  g2b2ag | D  f2a3f
    Em e2b3g | G  d2g2bg | A  a2gece | D  d4.a
    """),
    'socks': (112.5, 4, 'Am', """
    Am aeacb2a2 | Dm f2df a2gf | E  e2e2.bag | Am a3e c2ea
    C  g2egC2ge | G  d2gd b3g | Dm f2af d2af | E  e4.2ee
    Am C2be a2ca | Dm D2Ca f2df | E  egbe a2bg | Am a4.2ce
    """)
}
# (GM program, nominal RMS). Drums use the GM percussion channel.
PARTS = {'harmonica': (22, .120), 'violin': (40, .110), 'guitar': (25, .135),
         'accordion': (21, .110), 'snare': (None, .080), 'claps': (None, .036)}
NAMES = 'cdefgabCDEFGAB'
WHITE = [60, 62, 64, 65, 67, 69, 71]
ROOTS = dict(zip('CDEFGAB', WHITE))


def arrange(tune, part):
    bpm, meter, key, bars = SCORES[tune]
    bars = [bar.strip().split(maxsplit=1) for bar in bars.strip().replace('\n', '|').split('|')]
    length = len(bars)*meter
    events = []
    random = np.random.default_rng(71)
    scale = [p + (n in {'G':'f','D':'fc','Am':''}[key]) for p,n in zip(WHITE,'cdefgab')]
    scale += [p+12 for p in scale]

    def hit(beat, duration, note, velocity):
        start = max(0, beat + random.uniform(-.006, .006))
        volume = int(velocity + random.uniform(-4, 4))
        events.append((start, note, volume))
        events.append((start+duration, note, 0))

    for bar, (chord, line) in enumerate(bars):
        root = ROOTS[chord[0]] + ('#' in chord) - 12
        if root > 52:
            root -= 12
        triad = [root, root+(3 if 'm' in chord else 4), root+7]
        at = bar*meter
        # Short, alternating bass and offbeat chords. Leave the top voice clear.
        if part in ('guitar','accordion'):
            guitar = part == 'guitar'
            for i in range(meter):
                if i == 0 or (i == 2 and meter == 4):
                    hit(at+i, .79, root if i == 0 else root+7, 88 if guitar else 72)
                else:
                    for j,pitch in enumerate(triad):
                        hit(at+i+j*.024, .36 if meter == 4 else .46, pitch+12, 62 if guitar else 54)
                if guitar and i == meter-1:
                    hit(at+i+.54, .28, triad[1]+12, 52)
        if part == 'snare':
            # Alternating sticking, flams, ghost notes and a short press roll.
            for i in range(meter):
                t = at+i
                if i == meter-1 and bar % 4 == 3:
                    for j in range(7):
                        hit(t+j/7, .09, 38, 43+j*8)
                elif i == 0:
                    if bar % 2 == 0:
                        hit(t-.055, .04, 38, 48)
                    hit(t, .18, 38, 97)
                    if meter == 4:
                        hit(t+.5, .12, 38, 53)
                else:
                    hit(t, .16, 38, 74 if i != 2 else 60)
                    if (i+bar)%2 and meter == 4:
                        hit(t+.5, .11, 38, 48)
                        hit(t+.75, .10, 38, 38)
                    elif i == meter-1:
                        hit(t+.5, .12, 38, 59)
        step = 0
        for token, count in re.findall(r'([a-gA-G.])(\d?)', line):
            span = int(count or 1)
            onset = at + step/2
            # Light swing in the two-step, a straighter march and a waltz.
            swing = .092 if tune == 'socks' else .022
            late = swing if step%2 else 0
            duration = span/2 - late + (swing if (step+span)%2 else 0)
            step += span
            if token == '.' or part == 'snare':
                continue
            deg = NAMES.index(token)
            pitch = scale[deg]
            if key == 'Am' and chord == 'E' and token == 'g':
                pitch += 1
            t = onset + late
            strong = 9 if onset == at else 0
            # Pass the tune between reeds and fiddle. The second voice uses
            # chord tones on strong beats and diatonic thirds on passing notes.
            harmony = scale[deg+2]
            if onset.is_integer() and (onset-at)%2==0:
                harmony = min([x+24 for x in triad]+[x+12 for x in triad],
                              key=lambda n: abs(n-harmony))
            response = bar%4 in (2,3)
            if part == 'harmonica':
                note = harmony if response and onset != at else pitch
                hit(t, duration*.86, note, 78+strong)
            if part == 'violin':
                note = pitch if response else harmony
                if span >= 3 and bar%2 == 0:
                    hit(t, duration-.34, note, 75+strong)
                    hit(t+duration-.32, .12, note+2, 59)
                    hit(t+duration-.17, .14, note, 66)
                else:
                    hit(t, duration*.95, note, 75+strong)
            if part == 'guitar':
                hit(t+.042, duration*.91, pitch, 85+strong)
            if part == 'accordion':
                hit(t+.012, duration*.85, pitch, 77+strong)
        assert step == meter*2, (tune, line, step)
    return bpm, length, events


def synthesize(events, program, frames, spb):
    """Use the local GM bank as an instrument. Render a full warm-up pass
    before cropping, so the room and last chord ring across the loop seam."""
    lib = ct.CDLL(find_library('fluidsynth'))
    ptr, integer = ct.c_void_p, ct.c_int

    def bind(name, result, *args):
        fn = getattr(lib, name)
        fn.restype, fn.argtypes = result, args
        return fn

    settings = bind('new_fluid_settings',ptr)()
    bind('fluid_settings_setnum',integer,ptr,ct.c_char_p,ct.c_double)(settings,b'synth.sample-rate',RATE)
    bind('fluid_settings_setint',integer,ptr,ct.c_char_p,integer)(settings,b'synth.chorus.active',0)
    synth = bind('new_fluid_synth',ptr,ptr)(settings)
    bank = bind('fluid_synth_sfload',integer,ptr,ct.c_char_p,integer)(synth,os.fsencode(BANK),1)
    assert bank >= 0, BANK
    channel = 9 if program is None else 0
    if channel == 0:
        bind('fluid_synth_program_change',integer,ptr,integer,integer)(synth,0,program)
    on = bind('fluid_synth_noteon',integer,ptr,integer,integer,integer)
    off = bind('fluid_synth_noteoff',integer,ptr,integer,integer)
    write = bind('fluid_synth_write_float',integer,ptr,integer,ptr,integer,integer,ptr,integer,integer)
    left, right = np.zeros((2,2*frames), np.float32)
    cursor = 0
    timeline = [(round(beat*spb)+k*frames,n,v) for k in range(2) for beat,n,v in events]
    for sample, note, velocity in sorted(timeline)+[(2*frames,0,0)]:
        sample = min(2*frames,sample)
        if sample > cursor:
            write(synth,sample-cursor,left.ctypes.data,cursor,1,right.ctypes.data,cursor,1)
            cursor = sample
        if velocity:
            on(synth,channel,note,velocity)
        else:
            off(synth,channel,note)
    bind('delete_fluid_synth',None,ptr)(synth)
    bind('delete_fluid_settings',None,ptr)(settings)
    return (left[frames:]+right[frames:])*.5


def claps(beats, spb):
    rng = np.random.default_rng(47)
    track = np.zeros(beats*spb)
    time = np.arange(RATE//5)/RATE
    filt = signal.butter(2, [700,5100], btype='bandpass',fs=RATE,output='sos')
    for beat in range(beats):
        for tap in (0, .009, .018, .032):
            pos = int((tap+rng.uniform(.001,.009))*RATE) + beat*spb
            noise = signal.sosfilt(filt, rng.normal(size=len(time)))
            env = np.exp(-time*(31 if tap > .03 else 180))
            track[pos:pos+len(time)] += noise*env*rng.uniform(.6,1)
    return track


def render():
    OUT.mkdir(exist_ok=True)
    for tune in SCORES:
        for part, (program, gain) in PARTS.items():
            bpm, beats, events = arrange(tune,part)
            spb = round(RATE*60/bpm)
            audio = claps(beats,spb) if part == 'claps' else synthesize(events,program,beats*spb,spb)
            rms = np.sqrt(np.mean(audio**2))
            assert rms > 1e-6
            output = .85*np.tanh(audio*gain/(rms*.85))
            subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(RATE),'-ac','1',
                            '-i','-','-c:a','libvorbis','-q:a','4',str(OUT/f'{tune}_{part}.ogg')],
                           input=output.astype('<f4').tobytes(), check=True)


if __name__ == '__main__':
    render()

"""Rebuild the original Midnight Dispatch sound bank with Python's standard library."""

from array import array
from math import cos, exp, pi, sin, tanh
from pathlib import Path
from random import Random
import sys
import wave

RATE = 32000
ROOT = Path(__file__).resolve().parents[1]
TAU = 2 * pi


class Sample:
    def __init__(self, seconds, seed):
        self.samples = [0.] * round(RATE * seconds)
        self.rng = Random(seed)

    def ring(self, start, modes, release, attack=.0006, sweep=0.):
        """Decaying mechanical resonances. Sweep gives plungers and rubber their bend."""
        offset = round(RATE * start)
        for frequency, level, sustain in modes:
            length = min(len(self.samples) - offset, round(RATE * release * sustain * 7))
            for i in range(length):
                t = i / RATE
                envelope = (1 - exp(-t / attack)) * exp(-t / (release * sustain))
                phase = TAU * frequency * (t + sweep * .022 * (1 - exp(-t / .022)))
                self.samples[offset + i] += level * envelope * sin(phase)

    def noise(self, start, level, decay, low_cut, high_cut, attack=.0005):
        """Noise between two one-pole lowpass outputs for unpitched impact components."""
        offset = round(RATE * start)
        slow_alpha = 1 - exp(-TAU * low_cut / RATE)
        fast_alpha = 1 - exp(-TAU * high_cut / RATE)
        slow = fast = 0.
        length = min(len(self.samples) - offset, round(RATE * decay * 8))
        for i in range(length):
            t = i / RATE
            noise = self.rng.uniform(-1., 1.)
            slow += slow_alpha * (noise - slow)
            fast += fast_alpha * (noise - fast)
            envelope = (1 - exp(-t / attack)) * exp(-t / decay)
            self.samples[offset + i] += level * envelope * (fast - slow)

    def whistle(self, start, duration, frequencies, level):
        offset = round(RATE * start)
        length = min(len(self.samples) - offset, round(RATE * duration))
        drift = (1.6, 2.3, 1.1)
        for i in range(length):
            t = i / RATE
            envelope = min(1., t / .065, (duration - t) / .105)
            for j, frequency in enumerate(frequencies):
                phase = TAU * frequency * (t - .004 * (1 - exp(-t / .07)))
                phase += .13 * sin(TAU * drift[j] * t + j)
                self.samples[offset + i] += level * envelope * (sin(phase) + .16 * sin(phase * 3.)) / (1 + j * .5)

    def strike(self, start, pitch, level, decay=.15):
        self.ring(start, [(pitch, level, 1.), (pitch * 2.71, level * .31, .55),
                          (pitch * 4.06, level * .11, .24)], decay, .002)
        self.noise(start, level * .35, .009, 600, 5200)

    def impact(self, start, level, pitch=165, decay=.026):
        self.ring(start, [(pitch, .9 * level, 1.), (pitch * 2.2, level * .59, .64),
                          (pitch * 4.53, level * .3, .38)], decay, sweep=.25)
        self.noise(start, level * 1.6, .012, 330, 5100)

    def export(self, name, peak=.85, reflections=True):
        data = self.samples[:]
        if reflections:
            # Three short cabinet reflections keep the mechanisms dry and close.
            for delay, amount in ((.0083, .12), (.0131, -.075), (.0218, .048)):
                offset = round(RATE * delay)
                for i in range(offset, len(data)):
                    data[i] += self.samples[i - offset] * amount
        maximum = max(abs(x) for x in data) or 1.
        pcm = array('h')
        for i, value in enumerate(data):
            fade = min(1., (len(data) - i) / (RATE * .008)) if reflections else 1.
            pcm.append(round(32767 * peak * tanh(1.13 * value / maximum) / tanh(1.13) * fade))
        if sys.byteorder != 'little':
            pcm.byteswap()
        with wave.open(str(ROOT / f'{name}.wav'), 'wb') as target:
            target.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
            target.writeframes(pcm.tobytes())


def hardware():
    # The plunger, coil stop and linkage each have a distinct attack and placement.
    for index, pitch in enumerate((178, 198)):
        for powered in (False, True):
            sample = Sample(.125, 100 + index + 3 * powered)
            sample.impact(0, .85 if powered else .46, pitch if powered else pitch * 1.44,
                          .022 if powered else .013)
            sample.noise(.005, 1.4 if powered else .7, .01, 1200, 7400)
            sample.impact(.012 if powered else .008, .29, pitch * 1.87, .012)
            sample.ring(.001, [(78, .35, 1), (319, .13, 1)], .032)
            sample.export(('flip_up_' if powered else 'flip_down_') + ('l' if index == 0 else 'r'))

    sample = Sample(.13, 201)
    sample.impact(0., .26, 245, .017)
    sample.ring(0, [(520, .5, .7), (1513, .6, .4), (2490, .25, .3)], .025)
    sample.export('flipper')
    # Coil, steel skirt, and a delayed wood knock read as separate transients on a phone.
    sample = Sample(.21, 202)
    sample.noise(0, 1.5, .005, 1250, 7400)
    sample.impact(.002, .96, 172, .037)
    sample.ring(.005, [(325, .74, 1), (693, .4, .7), (1530, .22, .33)], .043, sweep=.42)
    sample.impact(.016, .78, 118, .046)
    sample.impact(.044, .26, 261, .012)
    sample.export('bumper')
    sample = Sample(.19, 225)
    sample.noise(0, .7, .003, 1400, 6400)
    sample.impact(.004, .32, 610, .008)
    sample.strike(.009, 1120, .47, .054)
    sample.export('rollover')
    sample = Sample(.085, 226)
    sample.impact(0, .65, 510, .009)
    sample.noise(.003, .53, .006, 1700, 5100)
    sample.export('match_tick')
    sample = Sample(.16, 227)
    sample.impact(0, .78, 195, .026)
    sample.impact(.022, .32, 630, .014)
    sample.export('match_stop')
    sample = Sample(.3, 228)
    sample.ring(0, [(1463, .46, 1), (3335, .30, .65)], .038)
    sample.impact(.002, .74, 245, .026)
    sample.impact(.027, .86, 153, .036)
    sample.ring(.029, [(448, .55, 1), (952, .29, .62)], .061, sweep=.39)
    sample.export('buffer')
    sample = Sample(.15, 203)
    sample.impact(0, .55, 305, .026)
    sample.ring(.002, [(386, .9, 1), (771, .3, .8)], .028, sweep=1.2)
    sample.noise(.001, .85, .013, 800, 8100)
    sample.export('sling')
    sample = Sample(.115, 204)
    sample.impact(0, .3, 205, .015)
    sample.ring(0, [(1340, .34, 1), (2470, .22, .4), (5100, .13, .55)], .025)
    sample.export('wall')
    sample = Sample(.25, 205)
    sample.impact(0, .5, 486, .02)
    sample.ring(0, [(934, .25, 1), (2419, .36, .46)], .035)
    sample.strike(.013, 880, .35, .071)
    sample.export('target')
    sample = Sample(.235, 206)
    for i, t in enumerate((0, .015, .035, .061, .099, .156)):
        sample.impact(t, .55 / (1 + .22 * i), 820 - i * 24, .005)
        sample.noise(t, .5 / (1 + i * .26), .006, 650, 6800)
    sample.export('spinner')
    sample = Sample(.5, 207)
    sample.impact(0, .35, 280, .034)
    sample.noise(.012, .88, .12, 350, 1530, .039)
    for i, t in enumerate((.062, .114, .174, .243, .319)):
        sample.ring(t, [(1780, .22, 1), (980, .2, .85)], .024, sweep=-.1)
    sample.export('ramp')
    sample = Sample(.36, 208)
    sample.ring(0, [(890, .28, 1), (1735, .48, .8), (2920, .24, .6)], .092)
    sample.noise(.016, .68, .067, 820, 3600, .011)
    sample.impact(.11, .16, 560, .018)
    sample.export('rail')
    sample = Sample(.52, 209)
    for i in range(3):
        sample.ring(.05 * i, [(589 + i * 26, .45 / (1 + i * .4), 1),
                               (2680 - i * 100, .3, .6)], .047)
    sample.noise(.026, 1.1, .13, 280, 1800, .055)
    sample.export('orbit')
    sample = Sample(.34, 210)
    sample.impact(0, 1., 109, .038)
    sample.ring(.007, [(449, .37, 1), (1135, .26, .6), (2142, .15, .4)], .065, sweep=.15)
    sample.noise(.016, .85, .04, 180, 5400)
    sample.impact(.046, .31, 286, .018)
    sample.export('plunge')
    sample = Sample(.22, 211)
    sample.impact(0, .85, 83, .046)
    sample.noise(0, 1.22, .028, 90, 750)
    sample.impact(.024, .36, 178, .022)
    sample.export('nudge')
    sample = Sample(.64, 212)
    for t, pitch, level in ((0, 216, .68), (.098, 176, .5), (.19, 119, .7), (.271, 142, .34), (.341, 164, .18)):
        sample.impact(t, level, pitch)
    sample.noise(.046, .65, .092, 160, 1400, .02)
    sample.export('drain')
    sample = Sample(.66, 213)
    for t, pitch, level in ((0, 2564, .68), (.064, 3030, .33), (.16, 2023, .36)):
        sample.ring(t, [(pitch, level, 1), (pitch * 1.72, level * .48, .8)], .068)
    sample.noise(.052, .65, .037, 1150, 6100)
    sample.impact(.212, .55, 238, .022)
    sample.impact(.298, .32, 286, .015)
    sample.export('coin')
    sample = Sample(.27, 214)
    sample.impact(0, 1, 101, .056)
    sample.impact(.003, .73, 246, .036)
    sample.noise(0, 1.8, .017, 160, 4900)
    sample.impact(.07, .15, 184, .018)
    sample.export('knock')


def signals():
    # A dispatcher's bell and a two-reed steam whistle are the table's voices.
    motifs = {
        'start': [(0, 587, .65), (.14, 740, .58), (.285, 988, .72)],
        'ball_save': [(0, 740, .5), (.12, 988, .6), (.235, 880, .68)],
        'lock': [(0, 494, .55), (.105, 587, .7)],
        'match': [(0, 494, .62), (.105, 587, .64), (.235, 740, .65), (.415, 587, .5)],
        'jackpot': [(0, 587, .62), (.105, 740, .54), (.218, 988, .65), (.37, 1175, .65)],
        'switch_bank': [(0, 659, .52), (.075, 831, .58), (.165, 1109, .64)],
    }
    for index, (name, notes) in enumerate(motifs.items()):
        sample = Sample(notes[-1][0] + .64, 300 + index)
        for t, pitch, level in notes:
            sample.strike(t, pitch, level, .165)
        if name == 'start':
            sample.impact(0, .32, 154, .022)
        sample.export(name)
    sample = Sample(.52, 306)
    sample.ring(0, [(224, .5, 1), (448, .24, .8), (672, .12, .8)], .075, .005)
    sample.ring(.13, [(224, .54, 1), (448, .21, .8)], .082, .005)
    sample.export('tilt_warning')
    sample = Sample(.89, 307)
    sample.ring(0, [(174, .8, 1), (347, .32, .84), (523, .21, .65)], .24, .011, sweep=.18)
    sample.impact(.185, .52, 98, .038)
    sample.strike(.32, 146.8, .72, .12)
    sample.export('tilt')
    sample = Sample(1.52, 308)
    sample.strike(0, 740, .6)
    sample.strike(.165, 988, .53)
    sample.whistle(.19, .28, (350, 451, 576), .34)
    sample.whistle(.56, .73, (351, 449, 573), .34)
    sample.noise(.57, .22, .27, 940, 3800, .08)
    sample.export('multiball')
    sample = Sample(.73, 309)
    sample.whistle(.005, .5, (431, 547, 698), .65)
    sample.noise(.006, .54, .19, 800, 4100, .045)
    sample.export('whistle')


def rolling_ball():
    # Seamless rolling vibration with a broad wooden resonance and fine grain.
    sample = Sample(1.1, 410)
    slow = fast = 0.
    for i in range(len(sample.samples)):
        phase = i / len(sample.samples)
        noise = sample.rng.uniform(-1., 1.)
        slow += .012 * (noise - slow)
        fast += .085 * (noise - fast)
        flutter = .84 + .09 * cos(TAU * 8 * phase) + .07 * cos(TAU * 17 * phase)
        sample.samples[i] = (fast - slow) * flutter + .023 * sin(TAU * 88 * phase)
    # Windowed overlap preserves texture at the loop boundary.
    overlap = round(RATE * .08)
    for i in range(overlap):
        weight = .5 - .5 * cos(pi * i / overlap)
        sample.samples[i] = sample.samples[i - overlap] * (1 - weight) + sample.samples[i] * weight
    del sample.samples[-overlap:]
    sample.export('rolling', peak=.65, reflections=False)


if __name__ == '__main__':
    hardware()
    signals()
    rolling_ball()

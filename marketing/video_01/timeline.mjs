// One clock for sound and picture (seconds). BAR is the length of one bar of
// the song, so the rounds change on the beat and the end loops to the start.
export const BAR = 2.5535;
export const T = {
  bar: BAR,
  r1: BAR, reveal1: 3 * BAR,
  r2: 4 * BAR, chord: 4 * BAR + 0.5, reveal2: 4 * BAR + 3.7,
  r3: 4 * BAR + 5.5, notes: 4 * BAR + 6.2, again: 4 * BAR + 9.7,
  outro: 4 * BAR + 12.9, logo: 5 * BAR + 12.9, end: 6 * BAR + 12.9,
};
export const FPS = 30;

// PROTOTYPE - NOT FOR PRODUCTION
// Question: (none: brought in as it was, see brief.md)
// Date: 2026-12-02
// Every tuning value lives here, each with value, min, max and step. The game reads them live
// through tune.<name> (index.html); the tweak panel (tune.js) writes them back here.
// The values below are the ones the game had when it came in (tag baseline/find-the-space).
window.CONFIG = {
  // ---- How fast the child must decide (seconds; the bar runs from start to end over the match)
  lv1_time_start: { value: 3, min: 1, max: 8, step: 0.1 },     // level 1 "Ouvrir ou fermer ?"
  lv1_time_end: { value: 2.2, min: 1, max: 8, step: 0.1 },
  lv2_time_start: { value: 4, min: 1, max: 8, step: 0.1 },     // level 2 "Choisis ta place"
  lv2_time_end: { value: 3, min: 1, max: 8, step: 0.1 },
  lv3_time_start: { value: 4, min: 1, max: 8, step: 0.1 },     // level 3 "Vrai match"
  lv3_time_end: { value: 2.8, min: 1, max: 8, step: 0.1 },
  live_time_start_ms: { value: 2500, min: 1000, max: 6000, step: 100 }, // live match, per phase (ms)
  live_time_end_ms: { value: 1900, min: 1000, max: 6000, step: 100 },
  slow_tempo: { value: 1.7, min: 1, max: 3, step: 0.1 },       // "Calme" speed: times the decision time
  live_slow_tempo: { value: 1.5, min: 1, max: 3, step: 0.1 },  // same, in the live match

  // ---- How close is "well placed" (pitch units, the pitch is 100 wide and 140 long)
  good_radius_5: { value: 15, min: 5, max: 40, step: 1 },      // 5 a side: counts as good
  close_radius_5: { value: 25, min: 5, max: 50, step: 1 },     // 5 a side: counts as close
  good_radius_8: { value: 13, min: 5, max: 40, step: 1 },
  close_radius_8: { value: 22, min: 5, max: 50, step: 1 },
  good_radius_11: { value: 11, min: 5, max: 40, step: 1 },
  close_radius_11: { value: 19, min: 5, max: 50, step: 1 },
  hint_after_errors: { value: 2, min: 1, max: 10, step: 1 },   // wrong answers in a row before the yellow hint zone

  // ---- Match length
  match_situations: { value: 8, min: 4, max: 16, step: 2 },    // situations in levels 1-3 (half OUVRIR, half FERMER)
  live_phases: { value: 30, min: 10, max: 60, step: 2 },       // phases in the live match (two halves)
  theme_situations: { value: 6, min: 3, max: 12, step: 1 },    // situations in a practice theme

  // ---- Stars at the end of a match (share of the points)
  stars_3: { value: 0.7, min: 0, max: 1, step: 0.05 },
  stars_2: { value: 0.45, min: 0, max: 1, step: 0.05 },
  stars_1: { value: 0.2, min: 0, max: 1, step: 0.05 },

  // ---- Reading the game (V2 exercises and explanations)
  lane_cut: { value: 6, min: 2, max: 12, step: 0.5 },          // a defender this close to the pass line can cut it (pitch units)
  free_room: { value: 18, min: 6, max: 30, step: 1 },        // this much room around you counts as fully free
  drill_situations: { value: 6, min: 3, max: 12, step: 1 },    // moments in one exercise
  drill_time_easy: { value: 14, min: 4, max: 30, step: 1 },    // seconds to choose, first moments
  drill_time_hard: { value: 8, min: 3, max: 30, step: 1 },     // seconds to choose, last moments
  drill_good: { value: 0.8, min: 0.5, max: 1, step: 0.02 },    // share of the best spot's score that counts as good
  drill_close: { value: 0.55, min: 0.2, max: 0.9, step: 0.05 },// share that counts as almost

  // ---- Camera (V2): frames the action instead of the whole pitch while the child decides
  cam_focus: { value: 'on', options: ['on', 'off'] },
  cam_min_w: { value: 62, min: 40, max: 100, step: 2 },        // narrowest view, pitch units across
  cam_min_h: { value: 66, min: 40, max: 140, step: 2 },        // shortest view, pitch units deep

  // ---- Look (V2): colour grade and floodlights of the 3D view
  look_exposure: { value: 0.78, min: 0.5, max: 1.2, step: 0.01 },  // was 0.74
  look_saturation: { value: 1.25, min: 0.8, max: 1.6, step: 0.01 }, // was 1.14
  look_contrast: { value: 0.38, min: 0, max: 0.8, step: 0.02 },     // was 0.22
  look_ambient: { value: 0.46, min: 0.2, max: 1, step: 0.02 },       // sky light, was 0.66
  look_key: { value: 1.1, min: 0.4, max: 1.6, step: 0.05 },        // main floodlight, was 0.86

  // ---- Movement
  voice_fallback: { value: 'on', options: ['on', 'off'] },     // with no recorded voice: the device's best speech voice, or silence
  body: { value: 'real', options: ['real', 'old'] },            // realistic bodies (V2) or the old built-in players; read at start
  mocap: { value: 'on', options: ['on', 'off'] },               // real captured motion (V2) or the old hand-made motion
  stride_scale: { value: 1, min: 0.5, max: 1.6, step: 0.05 },   // longer strides = slower legs for the same speed (fix skating feet)
  player_height: { value: 19.5, min: 14, max: 24, step: 0.5 }, // player size on the pitch, read at start (was 17)
  run_speed: { value: 38, min: 10, max: 80, step: 1 },         // players' running speed (pitch units per second)
};

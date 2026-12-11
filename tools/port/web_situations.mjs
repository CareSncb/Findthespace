// Rebuilds src/godot/data/situations.json from the web game (src/game.html):
// every SITS moment with its decoy advice, 11-a-side spot, 5-a-side-only flag,
// alternatives, forced opponents, mates and press flag, plus the web tuning
// the match engine reads. Ids already used by the Godot game are kept so
// saved progress still points at the same moments.
// Usage: node tools/port/web_situations.mjs [older scenario_data.gd whose ids to keep]
import fs from 'node:fs';

const html = fs.readFileSync('src/game.html', 'utf8');
const section = html.slice(html.indexOf('const D={'), html.indexOf('const altsOf'));
const scope = {};
new Function('scope', section.replace(/const (D|S|SITS|ALTS)=/g, 'scope.$1=').replace(/\bD\[/g, 'scope.D[').replace(/\bS\(/g, 'scope.S(') + '')(scope);
const { SITS, ALTS } = scope;

const configStart = html.indexOf('window.CONFIG = {');
const config = new Function(html.slice(configStart, html.indexOf('};', configStart) + 2).replace('window.CONFIG =', 'return'))();
const tuning = {};
for (const key of ['lv1_time_start', 'lv1_time_end', 'lv2_time_start', 'lv2_time_end', 'lv3_time_start', 'lv3_time_end',
  'live_time_start_ms', 'live_time_end_ms', 'slow_tempo', 'live_slow_tempo', 'good_radius_5', 'close_radius_5',
  'good_radius_8', 'close_radius_8', 'good_radius_11', 'close_radius_11', 'hint_after_errors', 'match_situations',
  'live_phases', 'theme_situations', 'lane_cut', 'free_room', 'run_speed']) tuning[key] = config[key].value;

// Ids the Godot game already uses: the built-in table and the earlier port.
const known = [];
const gd = fs.readFileSync(process.argv[2] || 'src/godot/scripts/scenario_data.gd', 'utf8');
for (const line of gd.split('\n')) {
  const m = line.match(/^\t(\{"id": ".*\}),?\s*$/);
  if (m) { try { known.push(JSON.parse(m[1])); } catch (e) { /* not a scenario line */ } }
}
// The theme moments of the first Godot port (_theme(...) lines), same moments as the web.
const themeLine = /_theme\("(\w+)", "(\w+)", "(\w+)", "(\w+)", \[([\d.,]+)\], \[([\d.,]+)\]/g;
for (const m of gd.matchAll(themeLine)) {
  known.push({ id: m[1], theme: m[2], role: m[3], state: m[4], ball: m[5].split(',').map(Number), target: m[6].split(',').map(Number) });
}
const previous = JSON.parse(fs.readFileSync('src/godot/data/situations.json', 'utf8'));
known.push(...previous.situations);
const keyOf = (role, state, ball, target) => `${role}|${state}|${ball.join(',')}|${target.join(',')}`;
const knownIds = new Map(known.map(k => [keyOf(k.role, k.state, k.ball.map(Number), k.target.map(Number)), k.id]));
// A theme moment whose good spot moved a little keeps its id too (same theme, role, state and ball).
for (const k of known) if (k.theme) { const key = `${k.theme}|${k.role}|${k.state}|${k.ball.join(',')}`; if (!knownIds.has(key)) knownIds.set(key, k.id); }

const counters = {};
const used = new Set();
const situations = SITS.map((sit) => {
  const state = sit.s === 'dicht' ? 'close' : 'open';
  let id = knownIds.get(keyOf(sit.role, state, sit.ball, sit.ideal)) || (sit.th ? knownIds.get(`${sit.th}|${sit.role}|${state}|${sit.ball.join(',')}`) : undefined);
  if (!id || used.has(id)) {
    const group = `${sit.role.toLowerCase()}_${sit.th || 'base'}_${state}`;
    do { counters[group] = (counters[group] || 0) + 1; id = `web_${group}_${counters[group]}`; } while (used.has(id) || knownIds.has(id));
  }
  used.add(id);
  const item = {
    id, theme: sit.th || '', role: sit.role, state, ball: sit.ball, target: sit.ideal,
    decoys: sit.d.map(([p]) => p), decoy_tips: sit.d.map(([, t]) => ({ fr: t[1], nl: t[0] })),
    tip: { fr: sit.tip[1], nl: sit.tip[0] },
  };
  if (sit.i11) item.target_11 = sit.i11;
  if (sit.only5) item.only5 = true;
  if (sit.press) item.press = true;
  if (sit.f) item.forced_opponents = sit.f;
  if (sit.mates) item.mates = sit.mates;
  return item;
});
const alternatives = {};
for (const [key, spots] of Object.entries(ALTS)) alternatives[key.replace('|dicht|', '|close|')] = spots;
const blockTip = { fr: scope.D.BLOCK[1], nl: scope.D.BLOCK[0] };
const sameTip = { fr: scope.D.SAME[1], nl: scope.D.SAME[0] };

const out = {
  _doc: 'Every tactical moment of the web game (src/game.html SITS and ALTS), rebuilt by tools/port/web_situations.mjs. Coordinates: 100 x 140 field, their goal at y = 0, ours at y = 140. state open = our ball, close = theirs. target = the ideal spot (target_11 replaces it in 11-a-side); decoys = wrong spots with decoy_tips; a decoy whose tip is the block advice also places an opponent there. theme: "" = everyday, or press2 / one2 / back / set. forced_opponents / mates: an opponent / team mate stands on each point. press: no team mate presses the ball, it is your job. only5: 5-a-side only. alternatives: other good spots keyed role|state|ball. tuning: the web CONFIG values the match engine uses (times in seconds unless _ms).',
  tuning, block_tip: blockTip, same_tip: sameTip, situations, alternatives,
};
fs.writeFileSync('src/godot/data/situations.json', JSON.stringify(out, null, 1) + '\n');
console.log(`${situations.length} situations, ${Object.keys(alternatives).length} alternative sets, ${[...knownIds.values()].filter(id => used.has(id)).length} known ids kept`);

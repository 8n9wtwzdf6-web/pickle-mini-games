const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const { test } = require('node:test');
const html = fs.readFileSync(`${__dirname}/index.html`, 'utf8');
const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
function section(start, end) {
  const a = script.indexOf(start), b = script.indexOf(end, a + start.length);
  assert.ok(a >= 0 && b > a, `Missing script section: ${start}`);
  return script.slice(a, b);
}
const state = vm.createContext({});
vm.runInContext(section('var ET =', 'var G =') + section('function makeWave(', 'function startWave('), state);
const run = code => vm.runInContext(code, state);
const wave = n => Array.from(run(`makeWave(${n})`));

test('inline game script parses', () => { new vm.Script(script); });
test('waves 1–2 contain only plague zombies and runners', () => {
  for (const n of [1, 2]) assert.deepEqual([...new Set(wave(n).map(x => x.t))].sort(), ['runner', 'zombie']);
});
test('waves 3–4 add armor and poison casters without later enemies', () => {
  for (const n of [3, 4]) assert.deepEqual([...new Set(wave(n).map(x => x.t))].sort(), ['armor', 'caster', 'runner', 'zombie']);
});
test('waves 5–6 open on three fronts and introduce wisps and bulls, not bosses', () => {
  for (const n of [5, 6]) {
    const q = wave(n), kinds = new Set(q.map(x => x.t));
    assert.deepEqual(q.slice(0, 3).map(x => x.r).sort(), [0, 1, 2]);
    assert.ok(kinds.has('wisp') && kinds.has('bull') && !kinds.has('boss'));
  }
});
test('wave 7 onward includes bosses and escalates', () => {
  for (const n of [7, 8, 22, 100]) assert.ok(wave(n).some(x => x.t === 'boss'), `wave ${n} has no boss`);
  assert.ok(wave(22).length > wave(7).length);
});

test('a caster death makes exactly one hostile poison zone', () => {
  const calls = [];
  const ctx = { G: { wave: 3, kills: 0 }, world: { remove() {} }, combatText() {}, burst() {},
    addMoney() {}, addExp() {}, addZone(...args) { calls.push(args); } };
  vm.runInNewContext(section('function damageEnemy(', 'function damageUnit(') + `
    var e = { kind: 'caster', x: 1, z: 2, hp: 10, atk: 15, scale: 1, t: { gold: 1, exp: 1 } };
    damageEnemy(e, 4); damageEnemy(e, 10); damageEnemy(e, 10);
  `, ctx);
  assert.equal(ctx.G.kills, 1);
  assert.equal(calls.length, 1);
  assert.deepEqual(calls[0].slice(0, 3), ['poison', 1, 2]);
});

test('the commoner heals nearby defenders but not distant ones', () => {
  const ctx = { G: { rank: 1, skillCd: 0, throneHp: 200, throneMax: 1000 }, RANKS: [0, { sk: { cd: 20 } }],
    UNITS: [{ x: 3, z: 0, hp: 40, maxHp: 90, y: 0 }, { x: 100, z: 0, hp: 40, maxHp: 90 }],
    BLDS: [], player: { x: 0, y: 0, z: 0 }, addMoney() {}, gainMul: () => 1,
    toast() {}, burst() {}, combatText() {}, pulseFx() {} };
  vm.runInNewContext(section('function useSkill(', '/* ---------------------------------------------------------- 12. HUD */') + 'useSkill();', ctx);
  assert.equal(ctx.UNITS[0].hp, 90);
  assert.equal(ctx.UNITS[1].hp, 40);
  assert.equal(ctx.G.throneHp, 200);
  assert.equal(ctx.G.skillCd, 20);
});

test('the wave timer reserves room for all three lanes before launching a batch', () => {
  const ctx = { G: { wave: 5, waveOn: true, spawnT: 0, spawnQ: wave(5) }, ENEMY_CAP: 46,
    ENEMIES: Array(44).fill(null), spawnEnemy(kind, lane) { ctx.ENEMIES.push({ kind, lane }); } };
  const timer = section('function updateWave(', '/* ---------------------------------------------------------- 16.');
  vm.runInNewContext(timer + 'updateWave(0.1);', ctx);
  assert.equal(ctx.ENEMIES.length, 44);
  ctx.ENEMIES.pop();
  vm.runInNewContext(timer + 'updateWave(0.7);', ctx);
  assert.deepEqual(ctx.ENEMIES.slice(-3).map(e => e.lane), [0, 1, 2]);
});

test('a siege strike displaces a barricade away from the bull', () => {
  const ctx = { combatText() {}, bullSlam() {}, burst() {} };
  vm.runInNewContext(section('function knockAway(', 'function makeWave(') + `
    var wall = { x: 3, z: 0, hp: 200, mesh: { visible: true } };
    hitBarricade(wall, { kind: 'bull', x: 0, z: 0, atk: 45 });
    for (var i=0;i<30;i++) applyKnockback(wall, 1/60);
  `, ctx);
  assert.equal(ctx.wall.hp, 155);
  assert.ok(Math.abs(ctx.wall.x - 13) < 1e-9);
  assert.equal(ctx.wall.z, 0);
});

test('boss roar damages only in range and summons at most two pairs', () => {
  const ctx = { UNITS: [{ x: 3, z: 0, hp: 200 }, { x: 26, z: 0, hp: 200 }], ENEMIES: [], ENEMY_CAP: 46,
    impactFx() {}, combatText() {}, knockAway() {}, damageUnit(u, d) { u.hp -= d; },
    spawnEnemy(kind, lane, boss) { ctx.ENEMIES.push({ kind, lane, boss }); } };
  vm.runInNewContext(section('function bossRoar(', 'function updateEnemies(') + `
    var boss = { x: 0, z: 0, atk: 20, lane: 2, summons: 0 };
    bossRoar(boss); bossRoar(boss); bossRoar(boss);
  `, ctx);
  assert.equal(ctx.UNITS[0].hp, 161);
  assert.equal(ctx.UNITS[1].hp, 200);
  assert.deepEqual(ctx.ENEMIES.map(e => [e.kind, e.lane]), [['zombie', 2], ['runner', 2], ['zombie', 2], ['runner', 2]]);
});

test('rocket ground impact damages nearby enemies and creates lingering fire', () => {
  const zones = [], impacts = [];
  const ctx = { ENEMIES: [{ x: 2, z: 0, hp: 100 }, { x: 9, z: 0, hp: 100 }],
    damageEnemy(e, d) { e.hp -= d; }, addZone(...args) { zones.push(args); }, impactFx(...args) { impacts.push(args); } };
  vm.runInNewContext(section('function hitProjectile(', 'var projMatrix') +
    `hitProjectile({ kind: 'rocket', tx: 0, tz: 0, aoe: 7, dmg: 20, color: 0xff6622 });`, ctx);
  assert.equal(ctx.ENEMIES[0].hp, 86);
  assert.equal(ctx.ENEMIES[1].hp, 100);
  assert.equal(impacts.length, 1);
  assert.deepEqual(zones[0].slice(0, 4), ['fire', 0, 0, 7]);
});

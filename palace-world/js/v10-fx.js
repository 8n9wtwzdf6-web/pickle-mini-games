/* =========================================================================
   궁궐 디펜스 V10 — 타격감 4대 강화 (히트스톱 · 카메라 흔들림 · 궤적 · 치명타 숫자)
   -------------------------------------------------------------------------
   이 모듈은 "얼마나" 만 정하고, 실제 카메라·지오메트리는 index.html 이 적용한다.
     PalaceV10FX.kick('crit'|'skill'|'boss'|'hit')
     PalaceV10FX.sample(dt) -> { hitstop, scale, sx, sy, sz, active }
     PalaceV10FX.trail(kind) -> { len, col, life }   (무기 궤적 파라미터)
   ========================================================================= */
(function (root) {
  'use strict';

  var KICKS = {
    hit:   { hitstop: 0.035, shake: 0.06, decay: 9.0 },
    crit:  { hitstop: 0.070, shake: 0.13, decay: 8.0 },
    skill: { hitstop: 0.100, shake: 0.22, decay: 6.5 },
    boss:  { hitstop: 0.150, shake: 0.34, decay: 5.0 }
  };
  var TRAILS = {
    sword:  { len: 2.4, life: 0.22, col: 0xffc86a },
    bow:    { len: 3.2, life: 0.18, col: 0x8bffc0 },
    staff:  { len: 2.6, life: 0.26, col: 0xc9a6ff },
    dagger: { len: 1.7, life: 0.14, col: 0xff7ad8 },
    spear:  { len: 3.6, life: 0.20, col: 0x6ad4ff }
  };

  var hitstop = 0, shake = 0, decay = 8, phase = 0, lastKick = 0, kicks = 0, enabled = true;

  function kick(kind) {
    if (!enabled) return null;
    var k = KICKS[kind] || KICKS.hit;
    hitstop = Math.max(hitstop, k.hitstop);
    shake = Math.max(shake, k.shake);
    decay = k.decay;
    lastKick = kind;
    kicks++;
    return { kind: kind, hitstop: hitstop, shake: shake };
  }

  function sample(dt) {
    phase += dt * 26;
    var active = hitstop > 0 || shake > 0.001;
    var sx = 0, sy = 0, sz = 0;
    if (shake > 0.001) {
      sx = Math.sin(phase * 1.7) * shake;
      sy = Math.cos(phase * 2.3) * shake * 0.62;
      sz = Math.sin(phase * 1.1) * shake * 0.35;
      shake = Math.max(0, shake - dt * decay * 0.5);
    }
    var scale = 1;
    if (hitstop > 0) {
      /* 히트스톱: 전투 시간만 느려지고 카메라는 그대로 */
      scale = 0.12;
      hitstop = Math.max(0, hitstop - dt);
    }
    return { hitstop: hitstop > 0, scale: scale, sx: sx, sy: sy, sz: sz, active: active, last: lastKick };
  }

  function trail(kind) { return TRAILS[kind] || TRAILS.sword; }
  function idle() { hitstop = 0; shake = 0; return true; }
  function setEnabled(on) { enabled = !!on; return enabled; }
  function info() { return { enabled: enabled, shake: Math.round(shake * 1000) / 1000, hitstop: hitstop > 0, kicks: kicks }; }

  root.PalaceV10FX = { kick: kick, sample: sample, trail: trail, idle: idle, setEnabled: setEnabled, info: info,
    KINDS: Object.keys(KICKS) };
})(typeof window !== 'undefined' ? window : this);

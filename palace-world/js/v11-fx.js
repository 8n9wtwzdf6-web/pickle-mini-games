/* =========================================================================
   궁궐 디펜스 V11 — 차수 연출 (3D 잔상 · 오라 링 · 스킬 색)
   -------------------------------------------------------------------------
   1차 파랑 #3b82f6 → 2차 빨강 #ef4444 → 3차 보라 #a855f7
   이 모듈은 "어떤 색·어떤 크기로" 만 정하고, 실제 메시는 index.html 이 만든다.
     PalaceV11FX.color(n)                  -> '#3b82f6' | '#ef4444' | '#a855f7'
     PalaceV11FX.hex(n)                    -> 0x3b82f6 ...
     PalaceV11FX.trail(kind, n)            -> { len, life, col, ghost }
     PalaceV11FX.aura(n)                   -> { col, r, op, spin, ring }
     PalaceV11FX.slash(n)                  -> { col, w, ghosts, life }
     PalaceV11FX.vfx(n)                    -> { col, burst, ring }
   ========================================================================= */
(function (root) {
  'use strict';
  var D = root.PALACE_V11_DATA;

  var TRAIL_BASE = {
    sword: { len: 2.9, life: 0.26 },
    bow: { len: 3.6, life: 0.2 },
    staff: { len: 3.0, life: 0.3 },
    dagger: { len: 2.1, life: 0.17 },
    spear: { len: 4.1, life: 0.24 }
  };

  function def(n) { return (D && D.CHASU[(n | 0) > D.CHASU_MAX ? D.CHASU_MAX : (n | 0)]) || { col: '#9fb4d6', hex: 0x9fb4d6 }; }
  function color(n) { return def(n).col; }
  function hex(n) { return def(n).hex; }

  function trail(kind, n) {
    var b = TRAIL_BASE[kind] || TRAIL_BASE.sword;
    var k = n | 0;
    return { len: b.len * (1 + k * 0.16), life: b.life * (1 + k * 0.22),
      col: k ? hex(n) : 0xffd670, ghost: k, base: b };
  }
  function aura(n) {
    var k = n | 0;
    return { col: k ? hex(n) : 0xffd670, r: 1.15 + k * 0.28, op: 0.26 + k * 0.1,
      spin: 0.6 + k * 0.45, ring: k > 0, glow: k >= 2 };
  }
  function slash(n) {
    var k = n | 0;
    return { col: k ? hex(n) : 0xffe0a0, w: 1 + k * 0.35, ghosts: k ? 2 + k : 0,
      life: 0.16 + k * 0.05 };
  }
  function vfx(n) {
    var k = n | 0;
    return { col: k ? hex(n) : 0xffd670, burst: 22 + k * 12, ring: k ? hex(n) : 0xffd670 };
  }
  function info() {
    return { colors: (D ? D.CHASU : []).map(function (c) { return { n: c.n, col: c.col, ko: c.nm.ko, en: c.nm.en }; }) };
  }

  root.PalaceV11FX = { color: color, hex: hex, trail: trail, aura: aura, slash: slash, vfx: vfx, info: info };
})(typeof window !== 'undefined' ? window : this);

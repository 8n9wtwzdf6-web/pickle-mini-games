/* =========================================================================
   궁궐 디펜스 V11 — 웨이브 클리어 3택 부적(부온, Boon) 카드
   -------------------------------------------------------------------------
   · 웨이브를 깰 때마다 부적 카드 3장 중 1장을 고른다 (로그라이크 중첩)
   · 어명(4웨이브마다)과 겹치지 않게 4의 배수 웨이브에서는 열지 않는다
   · 하단 HUD(HP·스킬 버튼)를 가리지 않는 바텀 시트 — 게임을 멈추지 않는다
   · AI 자동 전투(autoSkip)면 1.2초 뒤, 아니면 15초 뒤 가장 좋은 카드로 자동 선택
   · 모든 문구는 { ko, en } 쌍 — EN 모드에 한글이 새지 않게 한다
   수치·이름은 여기, 전투 반영은 index.html 의 PalaceBoon.mul(key) 호출 지점.
   ========================================================================= */
(function (root) {
  'use strict';

  var VERSION = '11.1';

  /* -------------------------------------------------------------- 희귀도 */
  var RARITY = {
    common:    { ko: '일반', en: 'Common',    col: '#9fb4d6', glow: 'rgba(159,180,214,.35)', w: 60, score: 1 },
    rare:      { ko: '희귀', en: 'Rare',      col: '#5ab0ff', glow: 'rgba(90,176,255,.45)',  w: 27, score: 2 },
    epic:      { ko: '영웅', en: 'Epic',      col: '#b483ff', glow: 'rgba(180,131,255,.5)',  w: 10, score: 3 },
    legendary: { ko: '전설', en: 'Legendary', col: '#ffd05e', glow: 'rgba(255,208,94,.55)',  w: 3,  score: 4 }
  };
  var RARITY_ORDER = ['common', 'rare', 'epic', 'legendary'];

  /* ---------------------------------------------------------------- 부적 */
  /* key  : 전투에서 읽는 배율 이름 (mul) · val : 1중첩당 값 */
  var BOONS = [
    { id: 'iron', ic: '⚔️', r: 'common', max: 5, val: 0.12,
      nm: { ko: '무쇠 검결', en: 'Iron Edge' },
      ds: { ko: '아군·탑 공격력 +12%', en: 'Allies & towers ATK +12%' } },
    { id: 'tax', ic: '🪙', r: 'common', max: 5, val: 0.15,
      nm: { ko: '세도가의 인장', en: 'Tax Seal' },
      ds: { ko: '금전 획득 +15%', en: 'Gold gain +15%' } },
    { id: 'scholar', ic: '📜', r: 'common', max: 5, val: 0.20,
      nm: { ko: '장원급제', en: 'Top Scholar' },
      ds: { ko: '경험치 획득 +20%', en: 'EXP gain +20%' } },
    { id: 'wall', ic: '🧱', r: 'common', max: 5, val: 150,
      nm: { ko: '성벽 보강', en: 'Rampart' },
      ds: { ko: '어좌 최대 HP +150 · 즉시 +150 회복', en: 'Throne max HP +150, heal +150 now' } },

    { id: 'volley', ic: '🏹', r: 'rare', max: 4, val: 0.18,
      nm: { ko: '화살 세례', en: 'Arrow Volley' },
      ds: { ko: '원거리 유닛 공격력 +18%', en: 'Ranged units ATK +18%' } },
    { id: 'medic', ic: '⚕️', r: 'rare', max: 3, val: 0.40,
      nm: { ko: '의관 파견', en: 'Royal Physician' },
      ds: { ko: '어좌 회복량 +40%', en: 'Throne healing +40%' } },
    { id: 'reinforce', ic: '🛡️', r: 'rare', max: 3, val: 0,
      nm: { ko: '긴급 증원', en: 'Emergency Muster' },
      ds: { ko: '정전 앞에 창병·포수 즉시 소환', en: 'Summon a spear & cannon guard at once' } },
    { id: 'greed', ic: '🏆', r: 'rare', max: 3, val: 0.30,
      nm: { ko: '탐욕의 성배', en: 'Goblet of Greed' },
      ds: { ko: '금전 획득 +30%', en: 'Gold gain +30%' } },

    { id: 'drum', ic: '🥁', r: 'epic', max: 3, val: 0.10,
      nm: { ko: '진군의 북', en: 'War Drum' },
      ds: { ko: '아군 공격 속도 +10%', en: 'Ally attack speed +10%' } },
    { id: 'frost', ic: '❄️', r: 'epic', max: 3, val: 0.08,
      nm: { ko: '서리 결계', en: 'Frost Ward' },
      ds: { ko: '적 이동 속도 -8%', en: 'Enemy move speed -8%' } },
    { id: 'talisman', ic: '⚡', r: 'epic', max: 3, val: 0.08,
      nm: { ko: '천둥 부적', en: 'Thunder Charm' },
      ds: { ko: '신분 스킬 재사용 대기 -8%', en: 'Skill cooldown -8%' } },

    { id: 'dragon', ic: '🐉', r: 'legendary', max: 2, val: 0.35,
      nm: { ko: '황룡의 가호', en: 'Gold Dragon' },
      ds: { ko: '전군 공격력 +35%', en: 'All forces ATK +35%' } },
    { id: 'jade', ic: '💠', r: 'legendary', max: 2, val: 2,
      nm: { ko: '옥새의 축복', en: 'Jade Seal' },
      ds: { ko: '웨이브 클리어 옥패 +2', en: 'Wave clear jade +2' } }
  ];

  var BY_ID = {};
  for (var i = 0; i < BOONS.length; i++) BY_ID[BOONS[i].id] = BOONS[i];

  /* 부적 id → 전투에서 읽는 배율 이름 (즉시 효과형은 배율이 없다) */
  var EFFECT_KEY = {
    iron: 'atk', dragon: 'atk', tax: 'gold', greed: 'gold', scholar: 'xp',
    volley: 'ranged', medic: 'heal', drum: 'spd', frost: 'slow', talisman: 'skill'
  };

  /* ---------------------------------------------------------------- 상태 */
  var st = {};            /* [id] = 중첩 수 */
  var picks = 0;
  var offerIds = null;    /* 지금 떠 있는 카드 id 3장 */
  var left = 0;           /* 자동 선택까지 남은 초 */
  var limit = 0;          /* 이번에 준 시간 */
  var autoMode = false;
  var lastWave = 0;
  var seq = 0;            /* 오퍼마다 새로 그리기 위한 번호 */
  var B = {
    S: function (ko, en) { return (root.PALACE_LANG === 'en') ? en : ko; },
    toast: function () {}, banner: function () {},
    wave: function () { return 0; },
    auto: function () { return false; },
    throne: function () { return { hp: 1000, max: 1000 }; },
    addThroneMax: function () {},
    healThrone: function () {},
    spawn: function () {},
    addGold: function () {}, addJade: function () {},
    jade: function () { return 0; }
  };

  function S(ko, en) { return B.S(ko, en); }
  function stack(id) { return st[id] || 0; }
  function totalPicks() { return picks; }
  function boonCount() { var n = 0; for (var k in st) if (st[k] > 0) n++; return n; }

  /* -------------------------------------------------------------- 배율 */
  function mul(key) {
    var m = 1;
    if (key === 'atk') m = (1 + 0.12 * stack('iron')) * (1 + 0.35 * stack('dragon'));
    else if (key === 'ranged') m = 1 + 0.18 * stack('volley');
    else if (key === 'gold') m = (1 + 0.15 * stack('tax')) * (1 + 0.30 * stack('greed'));
    else if (key === 'xp') m = 1 + 0.20 * stack('scholar');
    else if (key === 'heal') m = 1 + 0.40 * stack('medic');
    else if (key === 'spd') m = 1 + 0.10 * stack('drum');
    else if (key === 'slow') m = Math.pow(0.92, stack('frost'));
    else if (key === 'skill') m = Math.max(0.4, 1 - 0.08 * stack('talisman'));
    return m;
  }
  function jadeBonus() { return 2 * stack('jade'); }

  /* ------------------------------------------------------------ 카드 뽑기 */
  function weightOf(r, wave) {
    var w = RARITY[r].w;
    if (r === 'legendary') w += Math.min(12, Math.floor((wave || 0) / 6));
    if (r === 'epic') w += Math.min(8, Math.floor((wave || 0) / 10));
    return w;
  }
  function eligible() {
    var out = [];
    for (var i = 0; i < BOONS.length; i++) {
      var b = BOONS[i];
      if (stack(b.id) < b.max) out.push(b);
    }
    return out;
  }
  function rollOffer(wave) {
    var pool = eligible();
    var picked = [];
    var guard = 0;
    while (picked.length < 3 && pool.length > 0 && guard++ < 80) {
      var sum = 0, j;
      for (j = 0; j < pool.length; j++) sum += weightOf(pool[j].r, wave);
      var roll = Math.random() * sum, acc = 0, idx = pool.length - 1;
      for (j = 0; j < pool.length; j++) {
        acc += weightOf(pool[j].r, wave);
        if (roll <= acc) { idx = j; break; }
      }
      picked.push(pool[idx].id);
      pool.splice(idx, 1);
    }
    return picked;
  }
  function bestOf(ids) {
    var best = ids[0], bestScore = -1;
    for (var i = 0; i < ids.length; i++) {
      var b = BY_ID[ids[i]];
      if (!b) continue;
      var s = RARITY[b.r].score / (1 + 0.35 * stack(b.id));
      if (s > bestScore) { bestScore = s; best = b.id; }
    }
    return best;
  }

  /* ----------------------------------------------------------------- CSS */
  function ensureCss() {
    if (document.getElementById('booncss')) return;
    var css = [
      /* 하단 HUD 위에 뜨는 바텀 시트 — 화면을 덮지 않는다
         bottom 160px = 하단 HUD(스킬 원형 146px + 여백) 위로 완전히 비켜서는 높이 */
      '#boon{position:absolute;left:0;right:0;bottom:calc(env(safe-area-inset-bottom) + 160px);z-index:12;',
      'display:none;justify-content:center;padding:0 8px;pointer-events:none;',
      'font-family:inherit;-webkit-tap-highlight-color:transparent}',
      '#boon.on{display:flex}',
      '#boon .bnWrap{width:100%;max-width:560px;pointer-events:none;padding:4px 0 2px;border-radius:18px;',
      'background:radial-gradient(ellipse at 50% 100%,rgba(6,9,18,.72),rgba(6,9,18,0) 78%)}',
      '#boon .bnHead{display:flex;align-items:center;gap:6px;padding:0 4px 5px;',
      'text-shadow:0 2px 8px #000}',
      '#boon .bnKick{font-size:8px;font-weight:900;letter-spacing:.16em;color:#9fe6ff;',
      'background:rgba(8,18,34,.86);border:1px solid rgba(120,210,255,.45);border-radius:99px;padding:3px 7px}',
      '#boon .bnTitle{font-size:12px;font-weight:900;color:#fff3d6;letter-spacing:-.2px}',
      '#boon .bnTimer{margin-left:auto;display:flex;align-items:center;gap:4px;font-size:9px;font-weight:900;color:#ffe0a0}',
      '#boon .bnTimer i{font-style:normal;font-family:ui-monospace,monospace;font-size:12px;',
      'min-width:26px;text-align:center;color:#ffd670}',
      '#boon .bnTimer b{display:block;width:52px;height:3px;border-radius:99px;background:rgba(8,10,18,.9);overflow:hidden}',
      '#boon .bnTimer b s{display:block;height:100%;width:100%;background:linear-gradient(90deg,#ffd670,#ff8a4a);text-decoration:none}',
      '#boon .bnCards{display:grid;grid-template-columns:repeat(3,1fr);gap:6px}',
      '#boon .bnCard{position:relative;pointer-events:auto;display:flex;flex-direction:column;align-items:center;',
      'gap:3px;padding:10px 5px 8px;min-height:150px;justify-content:flex-start;border-radius:14px;cursor:pointer;text-align:center;overflow:hidden;',
      'color:#f2f6ff;background:linear-gradient(180deg,rgba(40,34,56,.97),rgba(11,11,19,.98));',
      'border:1.5px solid var(--c);box-shadow:0 12px 26px -16px #000,0 0 22px -12px var(--c),inset 0 1px 0 rgba(255,255,255,.14);',
      'animation:bnIn .22s ease-out both;font-family:inherit}',
      '#boon .bnCard:active{transform:translateY(1px) scale(.985)}',
      '#boon .bnCard::before{content:"";position:absolute;inset:0;pointer-events:none;',
      'background:radial-gradient(120% 78% at 50% 108%,var(--g),transparent 62%),linear-gradient(180deg,rgba(255,255,255,.07),transparent 46%)}',
      '#boon .bnCard::after{content:"";position:absolute;left:0;right:0;top:0;height:38%;pointer-events:none;',
      'background:linear-gradient(180deg,rgba(255,255,255,.13),transparent)}',
      '#boon .bnCard .bnRar{position:relative;font-size:7px;font-weight:900;letter-spacing:.14em;color:var(--c);',
      'border:1px solid var(--c);border-radius:99px;padding:1px 5px;background:rgba(0,0,0,.42)}',
      '#boon .bnCard .bnIc{position:relative;font-size:30px;line-height:1.25;filter:drop-shadow(0 0 10px var(--c))}',
      '#boon .bnCard .bnNm{font-size:10.5px;font-weight:900;letter-spacing:-.3px;color:#fff6e2;line-height:1.15}',
      '#boon .bnCard .bnDs{font-size:8.4px;line-height:1.34;color:#b9c8e2;min-height:24px;flex:1}',
      '#boon .bnCard .bnSt{display:flex;gap:2px;margin-top:1px;font-size:7px;color:var(--c);font-weight:900}',
      '#boon .bnCard .bnSt em{font-style:normal;opacity:.9}',
      '#boon .bnCard .bnKey{margin-top:2px;width:100%;font-size:8px;font-weight:900;padding:3px 0;border-radius:7px;',
      'color:#1b1206;background:linear-gradient(180deg,#ffe6a8,#e0ab3e);border:1px solid rgba(255,235,190,.7)}',
      '#boon .bnCard.dis{opacity:.42;pointer-events:none}',
      '@keyframes bnIn{0%{opacity:0;transform:translateY(14px) scale(.96)}100%{opacity:1;transform:none}}',
      '@media (max-width:430px){#boon{padding:0 6px}',
      '#boon .bnCard{padding:9px 4px 7px;min-height:146px}#boon .bnCard .bnIc{font-size:26px}',
      '#boon .bnCard .bnNm{font-size:9.6px}#boon .bnCard .bnDs{font-size:7.8px}}',
      '@media (min-height:900px){#boon{padding:0 10px}}'
    ].join('');
    var el = document.createElement('style');
    el.id = 'booncss';
    el.textContent = css;
    document.body.appendChild(el);
  }

  /* ------------------------------------------------------------------ DOM */
  function layer() {
    var el = document.getElementById('boon');
    if (el) return el;
    el = document.createElement('div');
    el.id = 'boon';
    el.setAttribute('role', 'dialog');
    document.body.appendChild(el);
    return el;
  }

  function cardHtml(b) {
    var r = RARITY[b.r];
    var n = stack(b.id);
    var pips = '';
    for (var i = 0; i < b.max; i++) pips += (i < n ? '●' : '○');
    return '<button class="bnCard" data-boon="' + b.id + '"' +
      ' style="--c:' + r.col + ';--g:' + r.glow + '">' +
      '<span class="bnRar">' + S(r.ko, r.en).toUpperCase() + '</span>' +
      '<span class="bnIc">' + b.ic + '</span>' +
      '<span class="bnNm">' + S(b.nm.ko, b.nm.en) + '</span>' +
      '<span class="bnDs">' + S(b.ds.ko, b.ds.en) + '</span>' +
      '<span class="bnSt">' + pips + (n ? ' <em>' + n + '/' + b.max + '</em>' : '') + '</span>' +
      '<span class="bnKey">' + (n ? S('중첩 강화', 'STACK UP') : S('선택', 'SELECT')) + '</span>' +
      '</button>';
  }

  function render() {
    ensureCss();
    var el = layer();
    if (!offerIds || !offerIds.length) { el.classList.remove('on'); el.innerHTML = ''; return; }
    var secs = Math.max(0, Math.ceil(left));
    var pct = limit > 0 ? Math.max(0, Math.min(100, left / limit * 100)) : 0;
    var html = '<div class="bnWrap">' +
      '<div class="bnHead">' +
      '<span class="bnKick">' + S('웨이브 ' + lastWave + ' 클리어', 'WAVE ' + lastWave + ' CLEAR') + '</span>' +
      '<span class="bnTitle">' + S('전령의 부적', "Herald's Boon") + '</span>' +
      '<span class="bnTimer"><i>' + secs + '</i>' + S('초', 's') + '<b><s style="width:' + pct + '%"></s></b></span>' +
      '</div><div class="bnCards">' + offerIds.map(function (id) { return cardHtml(BY_ID[id]); }).join('') +
      '</div></div>';
    el.innerHTML = html;
    el.classList.add('on');
    if (!el.dataset.bound) {
      el.addEventListener('click', function (ev) {
        var btn = ev.target && ev.target.closest ? ev.target.closest('[data-boon]') : null;
        if (!btn) return;
        ev.preventDefault();
        ev.stopPropagation();
        pick(btn.getAttribute('data-boon'));
      });
      el.dataset.bound = '1';
    }
  }

  /* ---------------------------------------------------------------- 선택 */
  function applyImmediate(id) {
    var b = BY_ID[id];
    if (!b) return;
    if (id === 'wall') {
      B.addThroneMax(150);
      B.healThrone(150);
    } else if (id === 'reinforce') {
      B.spawn('changbyeong');
      B.spawn('posu');
    }
  }

  function pick(id) {
    if (!BY_ID[id]) return { ok: false, reason: 'unknown' };
    if (!offerIds || offerIds.indexOf(id) < 0) return { ok: false, reason: 'notoffered', offer: offerIds || [] };
    var b = BY_ID[id];
    if (stack(id) >= b.max) return { ok: false, reason: 'max' };
    st[id] = stack(id) + 1;
    picks += 1;
    applyImmediate(id);
    var n = st[id];
    B.toast(S('부적 · ' + b.nm.ko + ' ' + n + '중첩', 'Boon · ' + b.nm.en + ' x' + n), b.r === 'legendary' ? 'gold' : '');
    if (b.r === 'legendary' && B.banner) {
      B.banner(S('전설 부적!', 'LEGENDARY BOON!'), S(b.nm.ko, b.nm.en), 'jackpot', 2.2);
    }
    close();
    return { ok: true, id: id, stack: n, max: b.max, rarity: b.r, mul: mul(EFFECT_KEY[b.id] || 'atk') };
  }

  function close() {
    offerIds = null; left = 0;
    var el = document.getElementById('boon');
    if (el) { el.classList.remove('on'); el.innerHTML = ''; }
    return true;
  }

  /* -------------------------------------------------------------- 오퍼 */
  function offer(wave, force) {
    lastWave = wave == null ? B.wave() : wave;
    if (!force && lastWave > 0 && lastWave % 4 === 0) return { ok: false, reason: 'edict' };
    var ids = rollOffer(lastWave);
    if (!ids.length) return { ok: false, reason: 'maxed' };
    offerIds = ids;
    autoMode = !!B.auto();
    limit = autoMode ? 1.2 : 15;
    left = limit;
    seq += 1;
    render();
    return { ok: true, wave: lastWave, ids: ids.slice(), auto: autoMode, secs: limit };
  }

  /* 웨이브 클리어 훅 — 4의 배수(어명)는 건너뛴다 */
  function onWave(wave) {
    if (wave == null) wave = B.wave();
    if (wave < 1) return { ok: false, reason: 'wave' };
    if (wave % 4 === 0) return { ok: false, reason: 'edict' };
    if (offerIds) return { ok: false, reason: 'open', ids: offerIds.slice() };
    return offer(wave, true);
  }

  function tick(dt) {
    if (!offerIds) return null;
    left -= dt;
    if (left <= 0) {
      var pickId = bestOf(offerIds);
      left = 0;
      var r = pick(pickId);
      r.auto = true;
      return r;
    }
    /* 매 프레임 DOM 을 다시 그리지 않는다 — 0.25초 간격 + 마지막 3초는 매초 */
    if (Math.floor(left * 4) !== Math.floor((left + dt) * 4)) {
      var t = document.querySelector('#boon .bnTimer i');
      var bar = document.querySelector('#boon .bnTimer b s');
      if (t) t.textContent = String(Math.max(0, Math.ceil(left)));
      if (bar) bar.style.width = (limit > 0 ? left / limit * 100 : 0) + '%';
    }
    return null;
  }

  function grant(id, n) {
    if (!BY_ID[id]) return { ok: false, reason: 'unknown' };
    var b = BY_ID[id];
    var add = (n == null ? 1 : n);
    if (add > 0) applyImmediate(id);
    st[id] = Math.max(0, Math.min(b.max, stack(id) + add));
    return { ok: true, id: id, stack: st[id], max: b.max };
  }

  function reset() {
    st = {}; picks = 0;
    close();
    return true;
  }

  function state() {
    return {
      version: VERSION, stacks: (function () { var o = {}; for (var k in st) o[k] = st[k]; return o; })(),
      picks: picks, count: boonCount(), wave: lastWave, offer: offerIds ? offerIds.slice() : null,
      open: !!offerIds, left: Math.round(left * 10) / 10, auto: autoMode,
      atk: Math.round(mul('atk') * 1000) / 1000, gold: Math.round(mul('gold') * 1000) / 1000,
      xp: Math.round(mul('xp') * 1000) / 1000, jade: jadeBonus(),
      maxStacks: (function () { var o = {}; for (var i = 0; i < BOONS.length; i++) o[BOONS[i].id] = BOONS[i].max; return o; })()
    };
  }

  function hud() {
    var el = document.getElementById('boon');
    if (!el || !el.classList.contains('on')) return { built: !!el, open: false };
    var wrap = el.querySelector('.bnWrap');
    var r = (wrap || el).getBoundingClientRect();   /* 실제 시트(카드 묶음) 크기 */
    var bc = document.getElementById('bottomCenter');
    var br = bc ? bc.getBoundingClientRect() : null;
    var cards = el.querySelectorAll('.bnCard');
    var cr = cards.length ? cards[0].getBoundingClientRect() : null;
    return {
      built: true, open: true, x: Math.round(r.x), y: Math.round(r.y),
      w: Math.round(r.width), h: Math.round(r.height),
      cards: cards.length, firstCard: cr ? { x: Math.round(cr.x), y: Math.round(cr.y), w: Math.round(cr.width), h: Math.round(cr.height) } : null,
      hudTop: br ? Math.round(br.y) : null, clearsHud: br ? r.bottom <= br.y + 1 : null,
      text: el.innerText.replace(/\n/g, ' | ')
    };
  }

  function init(bridge) {
    if (bridge) for (var k in bridge) if (bridge[k] !== undefined) B[k] = bridge[k];
    ensureCss();
    layer();
    return { version: VERSION, boons: BOONS.length, rarities: RARITY_ORDER.slice() };
  }

  root.PalaceBoon = {
    VERSION: VERSION, RARITY: RARITY, RARITY_ORDER: RARITY_ORDER, BOONS: BOONS, BY_ID: BY_ID,
    init: init, state: state, offer: offer, onWave: onWave, pick: pick, close: close,
    tick: tick, mul: mul, jadeBonus: jadeBonus, grant: grant, reset: reset, hud: hud,
    addGold: function (n) { B.addGold(n); return true; },
    addExp: function (n) { if (B.addExp) B.addExp(n); return true; },
    bestOf: bestOf, version: function () { return VERSION; }
  };
})(window);

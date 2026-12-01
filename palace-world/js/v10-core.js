/* =========================================================================
   궁궐 디펜스 V10 — 성장 로직 (직업 · Lv.200 · 강화 · 보석 · 펫 · 출석 · 버프 · 오프라인)
   -------------------------------------------------------------------------
   화면(index.html)은 이 모듈에 상태를 맡기고, 여기서는 숫자와 규칙만 다룬다.
   게임 쪽 손이 필요한 일(금전·옥패 차감, 3D 연출, 피해 적용)은 bridge 로 받는다.
     PalaceV10.init({ S, toast, banner, gold, addGold, jade, addJade, gearList,
                      damage, onLevel, onJob, onZone, onPet, invalidate })
   ========================================================================= */
(function (root) {
  'use strict';

  var D = root.PALACE_V10_DATA;
  var KEY = 'palace_def_v10';
  var MAX = D.LEVEL_CAP;

  /* ------------------------------------------------------------ 경험치 곡선 */
  var NEED = [0, 0];               /* NEED[lv] = lv → lv+1 에 필요한 경험치 */
  var CUM = [0, 0];                /* CUM[lv]  = lv 도달까지 누적 */
  function needFor(lv) { return Math.round(36 + 14 * lv + 2.2 * lv * lv); }
  (function buildCurve() {
    var acc = 0;
    for (var lv = 1; lv < MAX; lv++) {
      NEED[lv] = needFor(lv);
      CUM[lv] = acc;
      acc += NEED[lv];
    }
    NEED[MAX] = 0;
    CUM[MAX] = acc;
  })();

  /* ------------------------------------------------ Lv.50 신규 패스 (마일스톤) */
  var PASS50 = [
    { lv: 10, jade: 50, gold: 2000 },
    { lv: 20, jade: 80, gold: 4000, gem: { t: 'ruby', g: 1 } },
    { lv: 30, jade: 120, gold: 6000 },
    { lv: 40, jade: 180, gold: 9000, gem: { t: 'sapphire', g: 2 } },
    { lv: 50, jade: 300, gold: 15000, gem: { t: 'diamond', g: 5 }, big: true }
  ];

  /* ------------------------------------------------------------------- 상태 */
  function fresh() {
    var gems = {};
    for (var i = 0; i < D.GEM_TYPES.length; i++) gems[D.GEM_TYPES[i].id] = [0, 0, 0, 0, 0];
    return {
      v: 10, job: 'warrior', lv: 1, xp: 0, sp: 0, zone: 'z1',
      skillLv: {}, enhance: {}, sockets: {}, gems: gems,
      pets: {}, pet: 'qinglong', cape: 1,
      attend: { last: '', total: 0, streak: 0 },
      buffs: { cardUntil: 0, hotUntil: 0 },
      own: { aihunt: false, aipass: false },
      autoHunt: true,
      passClaimed: {},
      lastLogoutAt: 0,
      quests: { day: '', kills: 0, enh: 0, waves: 0, claimed: {} },
      totalKills: 0, totalEnhance: 0, createdAt: 0
    };
  }
  var S = fresh();
  var B = {
    S: function (ko, en) { return (root.PALACE_LANG === 'en') ? en : ko; },
    toast: function () {}, banner: function () {},
    gold: function () { return 0; }, addGold: function () {},
    jade: function () { return 0; }, addJade: function () {},
    gearList: function () { return []; },
    damage: function () { return 0; },
    onLevel: function () {}, onJob: function () {}, onZone: function () {}, onPet: function () {},
    invalidate: function () {}, now: function () { return Date.now(); }
  };

  function isEn() { return root.PALACE_LANG === 'en'; }
  function Sx(ko, en) { return isEn() ? en : ko; }

  /* ------------------------------------------------------------------ 저장 */
  function save() {
    try { root.localStorage.setItem(KEY, JSON.stringify(S)); } catch (e) {}
  }
  function load() {
    var raw = null;
    try { raw = root.localStorage.getItem(KEY); } catch (e) {}
    var base = fresh();
    if (raw) {
      try {
        var o = JSON.parse(raw) || {};
        for (var k in base) if (!(k in o)) o[k] = base[k];
        if (!o.gems) o.gems = base.gems;
        for (var gi = 0; gi < D.GEM_TYPES.length; gi++) {
          var gid = D.GEM_TYPES[gi].id;
          if (!o.gems[gid] || o.gems[gid].length !== 5) o.gems[gid] = [0, 0, 0, 0, 0];
        }
        o.attend = o.attend || base.attend;
        o.buffs = o.buffs || base.buffs;
        o.own = o.own || base.own;
        o.quests = o.quests || base.quests;
        S = o;
      } catch (e) { S = base; }
    } else S = base;
    S.lv = Math.max(1, Math.min(MAX, S.lv | 0));
    S.xp = Math.max(0, S.xp | 0);
    return S;
  }

  /* --------------------------------------------------------------- 경험치 */
  function buffPct() {
    var now = B.now(), p = 0;
    if (S.buffs.cardUntil > now) p += 20;
    if (S.buffs.hotUntil > now) p += 30;
    return Math.min(D.XP_BUFF_CAP, p);
  }
  function buffState() {
    var now = B.now();
    function row(until) {
      return { on: until > now, left: Math.max(0, until - now),
        leftLabel: until > now ? clock(until - now) : null };
    }
    return { card: row(S.buffs.cardUntil), hot: row(S.buffs.hotUntil),
      total: buffPct(), cap: D.XP_BUFF_CAP };
  }
  function clock(ms) {
    var m = Math.max(0, Math.floor(ms / 60000));
    var d = Math.floor(m / 1440), h = Math.floor((m % 1440) / 60), mi = m % 60;
    if (isEn()) {
      if (d > 0) return d + 'd ' + pad(h) + 'h';
      if (h > 0) return h + 'h ' + pad(mi) + 'm';
      return mi + 'm';
    }
    if (d > 0) return d + '일 ' + pad(h) + '시간';
    if (h > 0) return h + '시간 ' + pad(mi) + '분';
    return mi + '분';
  }
  function pad(n) { return n < 10 ? '0' + n : '' + n; }

  function xpNeed(lv) { lv = Math.max(1, Math.min(MAX, lv | 0)); return lv >= MAX ? 0 : NEED[lv]; }
  function levelFromTotal(total) {
    var lv = 1;
    for (var i = MAX - 1; i >= 1; i--) { if (total >= CUM[i]) { lv = i; break; } }
    if (total >= CUM[MAX]) lv = MAX;
    return Math.max(1, Math.min(MAX, lv));
  }
  function totalXp() { return CUM[S.lv] + S.xp; }
  function levelInfo() {
    var need = xpNeed(S.lv);
    return { lv: S.lv, xp: S.xp, need: need, pct: need ? Math.min(100, Math.round(S.xp / need * 100)) : 100,
      sp: S.sp, cap: MAX, job: S.job, total: totalXp(), buff: buffPct() };
  }
  function addXp(n) {
    n = Math.max(0, Math.round(n || 0));
    if (n <= 0) return { lv: S.lv, up: false, gained: 0, xp: S.xp, need: xpNeed(S.lv) };
    var mul = 1 + buffPct() / 100;
    var gained = Math.max(1, Math.round(n * mul));
    var before = S.lv;
    S.xp += gained;
    var up = 0;
    while (S.lv < MAX && S.xp >= xpNeed(S.lv)) {
      S.xp -= xpNeed(S.lv);
      S.lv++;
      up++;
      S.sp += 2;
    }
    if (S.lv >= MAX) S.xp = 0;
    save();
    if (up) {
      var pi = levelFromTotal(totalXp());
      B.onLevel(S.lv);
      B.toast(Sx('🎉 Lv.' + S.lv + ' 달성! 스킬 포인트 +' + (2 * up),
        '🎉 Lv.' + S.lv + '! +' + (2 * up) + ' skill points'), 'gold');
      if (before < 50 && S.lv >= 50) {
        B.banner(Sx('Lv.50 신규 패스 해금!', 'LEVEL 50 PASS UNLOCKED'),
          Sx('패스 보상을 받아 성장을 가속하세요', 'Claim the pass rewards to boost your growth'), 'rank', 3.2);
      }
    }
    return { lv: S.lv, up: up > 0, ups: up, gained: gained, xp: S.xp, need: xpNeed(S.lv), sp: S.sp };
  }

  /* --------------------------------------------------------------- 직업 */
  function jobDef(id) { return D.JOB_BY_ID[id] || D.JOBS[0]; }
  function jobs() {
    var out = [];
    for (var i = 0; i < D.JOBS.length; i++) {
      var j = D.JOBS[i];
      out.push({ id: j.id, ko: j.nm.ko, en: j.nm.en, ic: j.ic, col: j.col, tags: j.tags,
        dko: j.ds.ko, den: j.ds.en, base: j.base, current: j.id === S.job,
        wpn: j.wpn.kind, skills: D.SKILL_TREES[j.id].length });
    }
    return out;
  }
  function setJob(id) {
    if (!D.JOB_BY_ID[id]) return { ok: false, reason: 'unknown' };
    if (S.job === id) return { ok: true, job: id, same: true };
    S.job = id;
    save();
    B.onJob(id);
    var j = jobDef(id);
    B.toast(Sx('직업 변경 · ' + j.nm.ko, 'Job changed · ' + j.nm.en), 'gold');
    B.invalidate();
    return { ok: true, job: id, ko: j.nm.ko, en: j.nm.en, base: j.base };
  }

  /* --------------------------------------------------------------- 스킬 트리 */
  function tree(job) { return D.SKILL_TREES[job || S.job] || []; }
  function nodeLv(id) { return S.skillLv[id] | 0; }
  function skills(job) {
    var list = tree(job), out = [];
    for (var i = 0; i < list.length; i++) {
      var nd = list[i], lv = nodeLv(nd.id);
      out.push({ id: nd.id, row: nd.row, col: nd.col, kind: nd.kind, lv: lv, max: nd.max,
        reqLv: nd.lv, ko: nd.nm.ko, en: nd.nm.en, dko: nd.ds.ko, den: nd.ds.en,
        cost: 1, eff: nd.eff,
        unlocked: S.lv >= nd.lv, canLearn: S.lv >= nd.lv && lv < nd.max && S.sp >= 1,
        maxed: lv >= nd.max, active: nd.kind === 'active' });
    }
    return out;
  }
  function learn(id) {
    var list = tree(), nd = null;
    for (var i = 0; i < list.length; i++) if (list[i].id === id) nd = list[i];
    if (!nd) return { ok: false, reason: 'unknown' };
    if (S.lv < nd.lv) return { ok: false, reason: 'level', need: nd.lv, lv: S.lv };
    if (nodeLv(id) >= nd.max) return { ok: false, reason: 'max' };
    if (S.sp < 1) return { ok: false, reason: 'sp', sp: S.sp };
    S.sp -= 1;
    S.skillLv[id] = nodeLv(id) + 1;
    save();
    B.invalidate();
    return { ok: true, id: id, lv: S.skillLv[id], max: nd.max, sp: S.sp };
  }
  function resetSkills() {
    if (B.jade() < 100) return { ok: false, reason: 'jade', need: 100 };
    B.addJade(-100);
    var refund = 0;
    for (var k in S.skillLv) { if (S.skillLv[k]) refund += S.skillLv[k]; }
    S.skillLv = {};
    S.sp += refund;
    save();
    B.invalidate();
    return { ok: true, refund: refund, sp: S.sp };
  }
  /* 패시브 효과 합산 */
  function skillPct(key) {
    var list = tree(), total = 0;
    for (var i = 0; i < list.length; i++) {
      var nd = list[i], lv = nodeLv(nd.id);
      if (lv && nd.eff && nd.eff[key]) total += nd.eff[key] * lv;
    }
    return total;
  }
  function activeSkill(slot) {
    var list = tree(), acts = [];
    for (var i = 0; i < list.length; i++) if (list[i].kind === 'active' && nodeLv(list[i].id) > 0) acts.push(list[i]);
    acts.sort(function (a, b) { return a.lv - b.lv; });
    if (slot === undefined) return acts;
    return acts[slot] || null;
  }

  /* --------------------------------------------------------------- 사냥터 */
  function zoneDef(id) { return D.ZONE_BY_ID[id] || D.ZONES[0]; }
  function zones() {
    var out = [];
    for (var i = 0; i < D.ZONES.length; i++) {
      var z = D.ZONES[i];
      out.push({ id: z.id, ko: z.nm.ko, en: z.nm.en, ic: z.ic, lvMin: z.lvMin, lvMax: z.lvMax,
        dko: z.ds.ko, den: z.ds.en, light: z.light, tint: z.tint,
        xpMul: z.xpMul, goldMul: z.goldMul, dropMul: z.dropMul,
        current: z.id === S.zone, unlocked: S.lv >= z.lvMin,
        need: Math.max(0, z.lvMin - S.lv) });
    }
    return out;
  }
  function setZone(id) {
    var z = D.ZONE_BY_ID[id];
    if (!z) return { ok: false, reason: 'unknown' };
    if (S.lv < z.lvMin) return { ok: false, reason: 'level', need: z.lvMin, lv: S.lv };
    S.zone = id;
    save();
    B.onZone(id);
    B.toast(Sx('사냥터 이동 · ' + z.nm.ko + ' (경험치 x' + z.xpMul + ')',
      'Hunting ground · ' + z.nm.en + ' (EXP x' + z.xpMul + ')'), 'gold');
    B.invalidate();
    return { ok: true, zone: id, ko: z.nm.ko, en: z.nm.en, xpMul: z.xpMul, light: z.light };
  }
  function zone() { var z = zoneDef(S.zone); return { id: z.id, ko: z.nm.ko, en: z.nm.en, xpMul: z.xpMul, light: z.light }; }
  /* 웨이브 적 종류 가중치 — makeWave 가 참고한다 */
  function zonePool() { var z = zoneDef(S.zone); return z.pool; }

  /* ------------------------------------------------------- 장비 강화 1~50성 */
  function gearById(id) {
    var list = B.gearList() || [];
    for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
    return null;
  }
  function stars(id) { return Math.max(0, Math.min(50, (S.enhance[id] | 0))); }
  function starBonus(st) {
    /* 별당 무기 공격력 +2.5% · 50성에서 치명타 +10% */
    st = st === undefined ? 0 : st;
    return { atkPct: st * 2.5, critAdd: st >= 50 ? 10 : 0,
      tier: st >= 50 ? 5 : st >= 40 ? 4 : st >= 30 ? 3 : st >= 20 ? 2 : st >= 10 ? 1 : 0 };
  }
  function chanceFor(st) {
    /* st = 현재 별 → st+1 성공 확률 */
    if (st < 15) return Math.round((0.95 - st * 0.012) * 1000) / 1000;
    if (st < 30) return Math.round((0.62 - (st - 15) * 0.012) * 1000) / 1000;
    if (st < 40) return Math.round((0.40 - (st - 30) * 0.010) * 1000) / 1000;
    return Math.round((0.25 - (st - 40) * 0.010) * 1000) / 1000;
  }
  function enhanceCost(id) {
    var it = gearById(id), rar = it ? ({ common: 0, rare: 1, epic: 2, legendary: 3, mythic: 4 })[it.rarity] || 0 : 0;
    var st = stars(id);
    return { gold: Math.round((140 + st * st * 46 + st * 220) * (1 + rar * 0.35)), jade: 0 };
  }
  function enhance(id, opts) {
    opts = opts || {};
    var it = gearById(id);
    if (!it) return { ok: false, reason: 'gear' };
    var st = stars(id);
    if (st >= 50) return { ok: false, reason: 'max', stars: st };
    var cost = enhanceCost(id);
    var protect = opts.protect === true || opts.jade === true;
    if (B.gold() < cost.gold) return { ok: false, reason: 'gold', need: cost.gold, gold: Math.round(B.gold()) };
    if (protect && B.jade() < 20) return { ok: false, reason: 'jade', need: 20, jade: Math.round(B.jade()) };
    var chance = chanceFor(st) + (protect ? 0.25 : 0);
    chance = Math.min(0.98, Math.round(chance * 1000) / 1000);
    B.addGold(-cost.gold);
    if (protect) B.addJade(-20);
    S.totalEnhance++;
    var roll = Math.random();
    var success = roll < chance;
    /* 실패해도 별은 떨어지지 않는다 (확정 시안) — 금전만 소모, 다음 시도 확률이 조금 오른다 */
    if (success) S.enhance[id] = st + 1;
    save();
    questAdd('enh', 1);
    B.onEnhance && B.onEnhance(id, S.enhance[id] | 0, success);
    B.invalidate();
    var bonus = starBonus(stars(id));
    return { ok: true, id: id, success: success, stars: stars(id), before: st, chance: chance,
      gold: cost.gold, jade: protect ? 20 : 0, tier: bonus.tier, atkPct: bonus.atkPct,
      protect: protect, roll: Math.round(roll * 1000) / 1000 };
  }

  /* ------------------------------------------------------- 보석 장착 · 합성 */
  function gemCount(type, grade) {
    var arr = S.gems[type] || [0, 0, 0, 0, 0];
    return arr[Math.max(0, Math.min(4, grade - 1))] | 0;
  }
  function gemAdd(type, grade, n) {
    if (!S.gems[type]) S.gems[type] = [0, 0, 0, 0, 0];
    var i = Math.max(0, Math.min(4, grade - 1));
    S.gems[type][i] = Math.max(0, (S.gems[type][i] | 0) + n);
  }
  function socketList(id) {
    var arr = S.sockets[id];
    if (!arr || !arr.length) { arr = []; S.sockets[id] = arr; }
    return arr;
  }
  function socketGem(id, type, grade) {
    if (!D.GEM_TYPE_BY_ID[type]) return { ok: false, reason: 'type' };
    if (!gemCount(type, grade)) return { ok: false, reason: 'none', type: type, grade: grade };
    var arr = socketList(id);
    if (arr.length >= D.SOCKETS_PER_GEAR) return { ok: false, reason: 'full', sockets: arr.slice() };
    gemAdd(type, grade, -1);
    arr.push({ t: type, g: grade });
    save();
    B.invalidate();
    return { ok: true, id: id, sockets: arr.slice(), left: gemCount(type, grade) };
  }
  function unsocket(id, idx) {
    var arr = socketList(id);
    var g = arr[idx];
    if (!g) return { ok: false, reason: 'empty' };
    arr.splice(idx, 1);
    gemAdd(g.t, g.g, 1);
    save();
    B.invalidate();
    return { ok: true, id: id, sockets: arr.slice(), back: g };
  }
  function synthGem(type, grade) {
    if (grade >= 5) return { ok: false, reason: 'max' };
    if (gemCount(type, grade) < 3) return { ok: false, reason: 'mats', have: gemCount(type, grade), need: 3 };
    gemAdd(type, grade, -3);
    gemAdd(type, grade + 1, 1);
    save();
    B.invalidate();
    return { ok: true, type: type, from: grade, to: grade + 1, have: gemCount(type, grade), made: gemCount(type, grade + 1) };
  }
  function gems() {
    var out = [];
    for (var i = 0; i < D.GEM_TYPES.length; i++) {
      var t = D.GEM_TYPES[i], rows = [];
      for (var g = 1; g <= 5; g++) {
        rows.push({ grade: g, n: gemCount(t.id, g), bonus: gemValue(t.id, g) });
      }
      out.push({ id: t.id, ic: t.ic, ko: t.nm.ko, en: t.nm.en, col: t.col, stat: t.stat,
        statKo: t.statNm.ko, statEn: t.statNm.en, rows: rows, total: rows.reduce(function (a, r) { return a + r.n; }, 0) });
    }
    return out;
  }
  function gemValue(type, grade) {
    var t = D.GEM_TYPE_BY_ID[type];
    if (!t) return {};
    var v = t.per[grade - 1] || 0;
    var o = {};
    if (type === 'ruby') o = { atkPct: v };
    else if (type === 'sapphire') o = { critAdd: v, manaPct: (t.perMp[grade - 1] || 0) };
    else if (type === 'emerald') o = { spdPct: v, rngPct: (t.perRng[grade - 1] || 0) };
    else o = { hpPct: v, defPct: (t.perDef[grade - 1] || 0) };
    return o;
  }
  function gemBonusTotal() {
    var acc = { atkPct: 0, critAdd: 0, manaPct: 0, spdPct: 0, rngPct: 0, hpPct: 0, defPct: 0 };
    for (var id in S.sockets) {
      var arr = S.sockets[id] || [];
      for (var i = 0; i < arr.length; i++) {
        var v = gemValue(arr[i].t, arr[i].g);
        for (var k in v) acc[k] += v[k];
      }
    }
    return acc;
  }

  /* --------------------------------------------------------------- 펫 · 망토 */
  function petLv(id) { return Math.max(1, Math.min(D.PET_MAX_LV, S.pets[id] | 0 || 1)); }
  function pets() {
    var out = [];
    for (var i = 0; i < D.PETS.length; i++) {
      var p = D.PETS[i], lv = petLv(p.id);
      var scale = 1 + (lv - 1) * 0.08;
      out.push({ id: p.id, ko: p.nm.ko, en: p.nm.en, ic: p.ic, tierKo: p.tier.ko, tierEn: p.tier.en,
        col: p.col, lv: lv, maxLv: D.PET_MAX_LV, lvReq: p.lvReq,
        unlocked: S.lv >= p.lvReq, active: S.pet === p.id,
        auraKo: p.auraDs.ko, auraEn: p.auraDs.en,
        aura: p.aura, scale: Math.round(scale * 100) / 100,
        capeKo: p.cape.ko, capeEn: p.cape.en,
        skill: p.skill, skillKo: p.skill.ds.ko, skillEn: p.skill.ds.en,
        need: Math.max(0, p.lvReq - S.lv),
        upCost: { gold: Math.round(1200 * lv * (1 + lv * 0.12)), jade: 12 + lv * 2 } });
    }
    return out;
  }
  function setPet(id) {
    var p = D.PET_BY_ID[id];
    if (!p) return { ok: false, reason: 'unknown' };
    if (S.lv < p.lvReq) return { ok: false, reason: 'level', need: p.lvReq, lv: S.lv };
    S.pet = id;
    if (!S.pets[id]) S.pets[id] = 1;
    save();
    B.onPet(id);
    B.invalidate();
    return { ok: true, pet: id, ko: p.nm.ko, en: p.nm.en, lv: petLv(id) };
  }
  function upgradePet(id) {
    var p = D.PET_BY_ID[id];
    if (!p) return { ok: false, reason: 'unknown' };
    if (S.lv < p.lvReq) return { ok: false, reason: 'level', need: p.lvReq };
    var lv = petLv(id);
    if (lv >= D.PET_MAX_LV) return { ok: false, reason: 'max', lv: lv };
    var cost = { gold: Math.round(1200 * lv * (1 + lv * 0.12)), jade: 12 + lv * 2 };
    if (B.gold() < cost.gold) return { ok: false, reason: 'gold', need: cost.gold };
    if (B.jade() < cost.jade) return { ok: false, reason: 'jade', need: cost.jade };
    B.addGold(-cost.gold);
    B.addJade(-cost.jade);
    S.pets[id] = lv + 1;
    save();
    B.invalidate();
    return { ok: true, pet: id, lv: lv + 1, max: D.PET_MAX_LV, aura: petAura(id) };
  }
  function petAura(id) {
    var p = D.PET_BY_ID[id || S.pet];
    if (!p) return {};
    var lv = petLv(p.id), scale = 1 + (lv - 1) * 0.08;
    var o = {};
    for (var k in p.aura) o[k] = Math.round(p.aura[k] * scale * 10) / 10;
    return o;
  }
  function cape() {
    var lv = Math.max(1, Math.min(10, S.cape | 0 || 1));
    var tier = D.CAPE_TIERS[0];
    for (var i = 0; i < D.CAPE_TIERS.length; i++) if (lv >= D.CAPE_TIERS[i].lv) tier = D.CAPE_TIERS[i];
    return { lv: lv, maxLv: 10, ko: tier.nm.ko, en: tier.nm.en, col: tier.col,
      atkPct: lv * 2, hpPct: lv, upCost: { gold: 2000 * lv, jade: 10 * lv } };
  }
  function upgradeCape() {
    var c = cape();
    if (c.lv >= 10) return { ok: false, reason: 'max' };
    if (B.gold() < c.upCost.gold) return { ok: false, reason: 'gold', need: c.upCost.gold };
    if (B.jade() < c.upCost.jade) return { ok: false, reason: 'jade', need: c.upCost.jade };
    B.addGold(-c.upCost.gold);
    B.addJade(-c.upCost.jade);
    S.cape = c.lv + 1;
    save();
    B.invalidate();
    return { ok: true, lv: S.cape, name: cape() };
  }

  /* ------------------------------------------------------- 30일 출석부 */
  function today() {
    var d = new Date(B.now());
    return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate());
  }
  function daysBetween(a, b) {
    if (!a || !b) return 99;
    var da = new Date(a + 'T00:00:00'), db = new Date(b + 'T00:00:00');
    return Math.round((db - da) / 86400000);
  }
  function attendance() {
    var t = today(), gap = daysBetween(S.attend.last, t);
    var streak = S.attend.streak | 0;
    if (gap > 1) streak = 0;
    var claimedToday = S.attend.last === t;
    var nextIdx = claimedToday ? (S.attend.total % 30) : ((S.attend.total) % 30);
    var grid = [];
    for (var i = 0; i < D.ATTENDANCE.length; i++) {
      var r = D.ATTENDANCE[i];
      var claimed = (i < S.attend.total);
      grid.push({ d: r.d, kind: r.kind, n: r.n, gem: r.gem || null, milestone: !!r.milestone,
        claimed: claimed, today: !claimedToday && i === (S.attend.total % 30) });
    }
    return { streak: streak, total: S.attend.total, claimedToday: claimedToday, today: t,
      grid: grid, day: (S.attend.total % 30) + 1 };
  }
  function claimAttendance() {
    var a = attendance();
    if (a.claimedToday) return { ok: false, reason: 'done', day: a.day };
    var idx = S.attend.total % 30;
    var r = D.ATTENDANCE[idx];
    var got = applyAttend(r);
    S.attend.total++;
    S.attend.last = today();
    S.attend.streak = a.streak + 1;
    save();
    B.invalidate();
    return { ok: true, day: r.d, kind: r.kind, n: r.n, gem: r.gem || null, got: got,
      streak: S.attend.streak, total: S.attend.total, milestone: !!r.milestone };
  }
  function applyAttend(r) {
    if (r.kind === 'gold') { B.addGold(r.n); return { gold: r.n }; }
    if (r.kind === 'jade') { B.addJade(r.n); return { jade: r.n }; }
    if (r.kind === 'xp') { addXp(r.n); return { xp: r.n }; }
    if (r.kind === 'gem') { gemAdd(r.gem, r.n, 1); return { gem: r.gem, grade: r.n }; }
    return {};
  }

  /* -------------------------------------------- 옥패 5종 패키지 · 경험치 버프 */
  function packages() {
    var out = [];
    for (var i = 0; i < D.PACKAGES.length; i++) {
      var p = D.PACKAGES[i];
      out.push({ id: p.id, ko: p.nm.ko, en: p.nm.en, ic: p.ic, jade: p.jade, bonus: p.bonus,
        total: p.jade + p.bonus, krw: p.krw, best: !!p.best });
    }
    return out;
  }
  function buyPackage(id) {
    var p = null;
    for (var i = 0; i < D.PACKAGES.length; i++) if (D.PACKAGES[i].id === id) p = D.PACKAGES[i];
    if (!p) return { ok: false, reason: 'unknown' };
    var add = p.jade + p.bonus;
    B.addJade(add);
    save();
    B.invalidate();
    B.toast(Sx('💠 ' + p.nm.ko + ' 지급 · +' + add + ' 옥패 (테스트 구매)',
      '💠 ' + p.nm.en + ' · +' + add + ' jade (test purchase)'), 'gold');
    return { ok: true, id: id, added: add, jade: B.jade(), test: true };
  }
  function buffs() {
    var st = buffState(), out = [];
    for (var i = 0; i < D.XP_BUFFS.length; i++) {
      var b = D.XP_BUFFS[i];
      var on = b.kind === 'card' ? st.card.on : st.hot.on;
      var left = b.kind === 'card' ? st.card.left : st.hot.left;
      out.push({ id: b.id, kind: b.kind, ko: b.nm.ko, en: b.nm.en, ic: b.ic, pct: b.pct,
        hours: b.hours, jade: b.jade, active: on, left: left, leftLabel: on ? clock(left) : null });
    }
    return { list: out, total: st.total, cap: st.cap, card: st.card, hot: st.hot };
  }
  function buyBuff(id) {
    var b = null;
    for (var i = 0; i < D.XP_BUFFS.length; i++) if (D.XP_BUFFS[i].id === id) b = D.XP_BUFFS[i];
    if (!b) return { ok: false, reason: 'unknown' };
    if (B.jade() < b.jade) return { ok: false, reason: 'jade', need: b.jade, jade: Math.round(B.jade()) };
    B.addJade(-b.jade);
    var now = B.now(), key = b.kind === 'card' ? 'cardUntil' : 'hotUntil';
    var base = Math.max(now, S.buffs[key] || 0);
    S.buffs[key] = base + b.hours * 3600000;
    save();
    B.invalidate();
    return { ok: true, id: id, kind: b.kind, until: S.buffs[key], total: buffPct(),
      left: S.buffs[key] - now, leftLabel: clock(S.buffs[key] - now) };
  }
  /* 테스트·시뮬레이션용: 버프 남은 시간을 직접 지정 */
  function setBuff(kind, ms) {
    var key = kind === 'card' ? 'cardUntil' : 'hotUntil';
    S.buffs[key] = B.now() + Math.max(0, ms | 0);
    save();
    return buffPct();
  }

  /* ------------------------------------------------- AI 자동사냥 · 무한패스 */
  function ai() {
    return { autoHunt: !!S.autoHunt && !!S.own.aihunt, owned: !!S.own.aihunt,
      pass: !!S.own.aipass, lastLogoutAt: S.lastLogoutAt || 0 };
  }
  function buyAi(id) {
    var item = null;
    for (var i = 0; i < D.AI_ITEMS.length; i++) if (D.AI_ITEMS[i].id === id) item = D.AI_ITEMS[i];
    if (!item) return { ok: false, reason: 'unknown' };
    if (S.own[id]) return { ok: false, reason: 'owned' };
    if (B.jade() < item.jade) return { ok: false, reason: 'jade', need: item.jade, jade: Math.round(B.jade()) };
    B.addJade(-item.jade);
    S.own[id] = true;
    if (id === 'aihunt') S.autoHunt = true;
    save();
    B.invalidate();
    B.toast(Sx('✅ ' + item.nm.ko + ' 활성화', '✅ ' + item.nm.en + ' activated'), 'gold');
    return { ok: true, id: id, owned: true, autoHunt: !!S.autoHunt, jade: B.jade() };
  }
  function autoHunt(on) {
    if (on === undefined) return { on: !!S.autoHunt, owned: !!S.own.aihunt };
    if (on && !S.own.aihunt) return { ok: false, reason: 'owned', on: false, owned: false };
    S.autoHunt = !!on;
    save();
    return { ok: true, on: !!S.autoHunt, owned: !!S.own.aihunt };
  }

  /* ------------------------------------------------------- 오프라인 사냥 */
  var OFFLINE_CAP = 12 * 3600000;
  function offlineReward(atMs) {
    var now = atMs === undefined ? B.now() : atMs;
    var last = S.lastLogoutAt || 0;
    if (!last) return { ok: false, reason: 'fresh' };
    var ms = Math.max(0, Math.min(OFFLINE_CAP, now - last));
    var hours = Math.floor(ms / 3600000 * 10) / 10;
    if (hours < 0.2) return { ok: false, reason: 'short', hours: hours };
    if (!S.own.aipass) return { ok: false, reason: 'pass', hours: hours, capped: OFFLINE_CAP };
    var z = zoneDef(S.zone);
    var xp = Math.round(hours * (S.lv * 62 + 340) * z.xpMul);
    var gold = Math.round(hours * (S.lv * 48 + 260) * z.goldMul);
    var gems = Math.floor(hours / 3 * z.dropMul);
    return { ok: true, hours: hours, ms: ms, capped: OFFLINE_CAP, xp: xp, gold: gold,
      gems: Math.max(0, Math.min(10, gems)), zone: z.nm.ko, zoneEn: z.nm.en };
  }
  function collectOffline(atMs) {
    var r = offlineReward(atMs);
    if (!r.ok) return r;
    B.addGold(r.gold);
    addXp(r.xp);
    var got = [];
    for (var i = 0; i < r.gems; i++) {
      var t = D.GEM_TYPES[i % D.GEM_TYPES.length].id;
      gemAdd(t, 1 + (i % 2), 1);
      got.push(t);
    }
    S.lastLogoutAt = B.now();
    S.manualSeen = false;
    save();
    B.invalidate();
    return { ok: true, xp: r.xp, gold: r.gold, gems: got, hours: r.hours, levelUp: levelInfo().lv };
  }
  function markLogout(atMs, manual) {
    S.lastLogoutAt = atMs === undefined ? B.now() : atMs;
    /* 테스트/시뮬레이션으로 시각을 지정하면 자동 갱신(15초)이 덮어쓰지 않는다 */
    S.manualSeen = !!manual;
    save();
    return S.lastLogoutAt;
  }

  /* ------------------------------------------------------- 일일 퀘스트 */
  function questDay() { return today(); }
  function quests() {
    var d = questDay();
    if (S.quests.day !== d) {
      S.quests = { day: d, kills: 0, enh: 0, waves: 0, claimed: {} };
      save();
    }
    var q = S.quests, out = [];
    var prog = { q_kill: q.kills | 0, q_enh: q.enh | 0, q_wave: q.waves | 0 };
    for (var i = 0; i < D.QUESTS.length; i++) {
      var def = D.QUESTS[i], cur = Math.min(def.need, prog[def.id] || 0);
      out.push({ id: def.id, ko: def.ko, en: def.en, need: def.need, cur: cur,
        done: cur >= def.need, claimed: !!q.claimed[def.id], gold: def.gold, jade: def.jade,
        pct: Math.round(cur / def.need * 100) });
    }
    return { day: d, list: out, auto: true };
  }
  function questAdd(kind, n) {
    var d = questDay();
    if (S.quests.day !== d) S.quests = { day: d, kills: 0, enh: 0, waves: 0, claimed: {} };
    if (kind === 'kill') S.quests.kills += (n || 1);
    else if (kind === 'enh') S.quests.enh += (n || 1);
    else if (kind === 'wave') S.quests.waves += (n || 1);
    save();
  }
  function claimQuest(id) {
    var q = quests(), row = null;
    for (var i = 0; i < q.list.length; i++) if (q.list[i].id === id) row = q.list[i];
    if (!row) return { ok: false, reason: 'unknown' };
    if (row.claimed) return { ok: false, reason: 'claimed' };
    if (!row.done) return { ok: false, reason: 'progress', cur: row.cur, need: row.need };
    S.quests.claimed[id] = true;
    B.addGold(row.gold);
    B.addJade(row.jade);
    save();
    B.invalidate();
    return { ok: true, id: id, gold: row.gold, jade: row.jade };
  }

  /* ------------------------------------------------------- Lv.50 패스 보상 */
  function lv50pass() {
    var out = [];
    for (var i = 0; i < PASS50.length; i++) {
      var r = PASS50[i];
      out.push({ lv: r.lv, jade: r.jade, gold: r.gold, gem: r.gem || null, big: !!r.big,
        unlocked: S.lv >= r.lv, claimed: !!S.passClaimed[r.lv] });
    }
    return { lv: S.lv, rows: out, nextLv: (function () {
      for (var i = 0; i < PASS50.length; i++) if (S.lv < PASS50[i].lv) return PASS50[i].lv;
      return 0;
    })() };
  }
  function claimPass(lv) {
    var r = null;
    for (var i = 0; i < PASS50.length; i++) if (PASS50[i].lv === lv) r = PASS50[i];
    if (!r) return { ok: false, reason: 'unknown' };
    if (S.lv < r.lv) return { ok: false, reason: 'level', need: r.lv, lv: S.lv };
    if (S.passClaimed[lv]) return { ok: false, reason: 'claimed' };
    S.passClaimed[lv] = true;
    B.addJade(r.jade);
    B.addGold(r.gold);
    if (r.gem) gemAdd(r.gem.t, r.gem.g, 1);
    save();
    B.invalidate();
    if (r.big) B.banner(Sx('Lv.50 패스 완주!', 'LEVEL 50 PASS COMPLETE'),
      Sx('옥패 +' + r.jade + ' · 5등급 보석 지급', '+' + r.jade + ' jade · grade 5 gem'), 'jackpot', 3);
    return { ok: true, lv: lv, jade: r.jade, gold: r.gold, gem: r.gem || null };
  }

  /* ------------------------------------------------------- 전투 보정치 */
  function mods() {
    var j = jobDef(S.job).base;
    var gb = gemBonusTotal(), pa = petAura(S.pet), cp = cape();
    var wpnStars = 0;
    var list = B.gearList() || [];
    for (var i = 0; i < list.length; i++) {
      if (list[i].slot === 'weapon' && list[i].equipped) wpnStars = Math.max(wpnStars, stars(list[i].id));
    }
    var sb = starBonus(wpnStars);
    var atkPct = skillPct('atkPct') + (pa.atkPct || 0) + (gb.atkPct || 0) + cp.atkPct + sb.atkPct;
    var hpPct = skillPct('hpPct') + (pa.hpPct || 0) + (gb.hpPct || 0) + cp.hpPct;
    var defPct = skillPct('defPct') + (pa.defPct || 0) + (gb.defPct || 0);
    var spdPct = skillPct('spdPct') + (pa.spdPct || 0) + (gb.spdPct || 0);
    var rngPct = skillPct('rngPct') + (gb.rngPct || 0);
    var critAdd = skillPct('critAdd') + (pa.critAdd || 0) + (gb.critAdd || 0) + sb.critAdd + j.crit * 100;
    return {
      job: S.job, lv: S.lv,
      atkMul: Math.round(j.atk * (1 + atkPct / 100) * 1000) / 1000,
      hpMul: Math.round(j.hp * (1 + hpPct / 100) * 1000) / 1000,
      defMul: Math.round((1 + defPct / 100) * 1000) / 1000,
      spdMul: Math.round(j.spd * (1 + spdPct / 100) * 1000) / 1000,
      rngMul: Math.round((1 + rngPct / 100) * 1000) / 1000,
      crit: Math.round(critAdd * 10) / 1000,
      critDmg: Math.round((1 + (skillPct('critDmg') + (pa.critDmg || 0)) / 100) * 1000) / 1000,
      manaMul: Math.round((1 + (skillPct('manaPct') + (gb.manaPct || 0)) / 100) * 1000) / 1000,
      cdMul: Math.round((1 - skillPct('cdPct') / 100) * 1000) / 1000,
      rng: Math.round(j.rng * (1 + rngPct / 100) * 10) / 10,
      weaponStars: wpnStars, starTier: sb.tier,
      parts: { atkPct: Math.round(atkPct * 10) / 10, hpPct: Math.round(hpPct * 10) / 10,
        defPct: Math.round(defPct * 10) / 10, spdPct: Math.round(spdPct * 10) / 10,
        rngPct: Math.round(rngPct * 10) / 10, critAdd: Math.round(critAdd * 10) / 10 }
    };
  }

  /* 사냥 한 마리 처치 → 경험치 + 보석 드롭 + 퀘스트 */
  function onKill(enemy) {
    var e = enemy || {};
    var base = (e.exp || e.t && e.t.exp || 8);
    var z = zoneDef(S.zone);
    var xp = Math.round(base * 5 * z.xpMul);
    var r = addXp(xp);
    S.totalKills = (S.totalKills | 0) + 1;
    questAdd('kill', 1);
    var drop = null;
    if (Math.random() < 0.05 * z.dropMul) {
      var t = D.GEM_TYPES[Math.floor(Math.random() * D.GEM_TYPES.length)].id;
      var g = Math.random() < 0.12 * z.dropMul ? 3 : Math.random() < 0.4 ? 2 : 1;
      gemAdd(t, g, 1);
      drop = { t: t, g: g };
      B.onGemDrop && B.onGemDrop(t, g);
    }
    save();
    return { xp: r.gained, lv: r.lv, up: r.up, drop: drop };
  }
  function onWave(n) { questAdd('wave', 1); save(); return { wave: n }; }

  /* ------------------------------------------------------- HUD · 요약 */
  function hud() {
    var li = levelInfo(), z = zone(), b = buffState();
    var j = jobDef(S.job);
    return { ko: j.nm.ko, en: j.nm.en, ic: j.ic, col: j.col, job: S.job,
      lv: li.lv, cap: MAX, xpPct: li.pct, sp: li.sp,
      zoneKo: z.ko, zoneEn: z.en, zone: z.id,
      buffPct: b.total, cardLeft: b.card.on ? b.card.leftLabel : null,
      hotLeft: b.hot.on ? b.hot.leftLabel : null,
      autoHunt: !!(S.autoHunt && S.own.aihunt), aiPass: !!S.own.aipass };
  }
  function version() { return D.VERSION; }

  function init(bridge) {
    if (bridge) for (var k in bridge) if (typeof bridge[k] === 'function' || typeof bridge[k] !== 'undefined') B[k] = bridge[k];
    load();
    if (!S.createdAt) { S.createdAt = B.now(); save(); }
    return S;
  }
  function state() { return S; }
  function reset() { S = fresh(); save(); B.invalidate(); return S; }

  root.PalaceV10 = {
    VERSION: D.VERSION,
    init: init, state: state, save: save, load: load, reset: reset, version: version,
    /* 성장 */
    levelInfo: levelInfo, addXp: addXp, xpNeed: xpNeed, levelCap: MAX, buffPct: buffPct,
    buffState: buffState, clock: clock,
    /* 직업 · 스킬 */
    jobs: jobs, setJob: setJob, jobDef: jobDef,
    skills: skills, learn: learn, resetSkills: resetSkills, activeSkill: activeSkill,
    /* 사냥터 */
    zones: zones, setZone: setZone, zone: zone, zonePool: zonePool,
    /* 강화 · 보석 */
    stars: stars, starBonus: starBonus, enhance: enhance, enhanceCost: enhanceCost, chanceFor: chanceFor,
    gems: gems, socketGem: socketGem, unsocket: unsocket, synthGem: synthGem, gemValue: gemValue,
    socketsOf: function (id) { return (S.sockets[id] || []).slice(); }, gemCount: gemCount,
    giveGem: function (t, g, n) { gemAdd(t, g, n || 1); save(); return gemCount(t, g); },
    gemBonus: gemBonusTotal,
    /* 펫 · 망토 */
    pets: pets, setPet: setPet, upgradePet: upgradePet, petAura: petAura,
    cape: cape, upgradeCape: upgradeCape,
    /* 출석 · 패키지 · 버프 */
    attendance: attendance, claimAttendance: claimAttendance,
    packages: packages, buyPackage: buyPackage,
    buffs: buffs, buyBuff: buyBuff, setBuff: setBuff,
    /* AI */
    ai: ai, buyAi: buyAi, autoHunt: autoHunt,
    offline: offlineReward, collectOffline: collectOffline, markLogout: markLogout, OFFLINE_CAP: OFFLINE_CAP,
    /* 퀘스트 · 패스 */
    quests: quests, claimQuest: claimQuest, questAdd: questAdd,
    lv50pass: lv50pass, claimPass: claimPass,
    /* 전투 */
    mods: mods, onKill: onKill, onWave: onWave,
    hud: hud
  };
})(typeof window !== 'undefined' ? window : this);

/* =========================================================================
   궁궐 디펜스 V11 — 성장 로직
   (이벤트 던전 · 문파 · 개인 상점 · Lv.10 단위 장비 · 1~3차 차수 강화 · 필드 드랍)
   -------------------------------------------------------------------------
   화면·3D 는 index.html 이 맡고, 여기서는 숫자와 규칙만 다룬다.
     PalaceV11.init({ gold, addGold, jade, addJade, gearList, addGear, gemGive,
                      stars, equip, toast, banner, invalidate, now })
   ========================================================================= */
(function (root) {
  'use strict';

  var D = root.PALACE_V11_DATA;
  var KEY = 'palace_def_v11';

  function isEn() { return root.PALACE_LANG === 'en'; }
  function Sx(ko, en) { return isEn() ? en : ko; }
  function clamp(v, lo, hi) { v = Number(v) || 0; return v < lo ? lo : v > hi ? hi : v; }
  function num(n) { return String(Math.round(n || 0)).replace(/\B(?=(\d{3})+(?!\d))/g, ','); }
  function pad2(n) { return n < 10 ? '0' + n : '' + n; }
  function clock(ms) {
    var s = Math.max(0, Math.ceil(ms / 1000));
    var m = Math.floor(s / 60), ss = s % 60;
    return pad2(m) + ':' + pad2(ss);
  }
  function today(d) {
    var t = d ? new Date(d) : new Date();
    return t.getFullYear() + '-' + pad2(t.getMonth() + 1) + '-' + pad2(t.getDate());
  }

  var B = {
    S: function (ko, en) { return Sx(ko, en); },
    toast: function () {}, banner: function () {},
    gold: function () { return 0; }, addGold: function () {},
    jade: function () { return 0; }, addJade: function () {},
    gearList: function () { return []; },
    addGear: function () { return false; },
    gemGive: function () { return 0; },
    stars: function () { return 0; },
    equip: function () { return null; },
    invalidate: function () {},
    now: function () { return Date.now(); }
  };

  /* ------------------------------------------------------------------ 상태 */
  function fresh() {
    return {
      v: 11, day: '',
      tickets: { exp: D.DUNGEONS.exp.tickets, rush: D.DUNGEONS.rush.tickets },
      runs: { exp: 0, rush: 0 },
      rushBest: { score: 0, kills: 0, best: 0 },
      boss: { nextAt: 0, kills: 0, last: null, seen: 0 },
      guild: {
        id: '', name: Sx('무명 문파', 'Nameless Sect'), created: false,
        contrib: 0, coins: 0, members: 1, shop: {},
        pvp: { wins: 0, losses: 0, rating: 1000, last: null, played: 0 }
      },
      tiers: {}, chasu: {},
      stall: { listings: [], nextId: 1, sold: [], refreshAt: 0, rival: {}, bought: {} },
      loot: [], drops: 0, lastDrop: null,
      dg: null
    };
  }
  var S = fresh();

  function save() { try { root.localStorage.setItem(KEY, JSON.stringify(S)); } catch (e) {} }
  function load() {
    var raw = null;
    try { raw = root.localStorage.getItem(KEY); } catch (e) {}
    var base = fresh();
    if (raw) {
      try {
        var o = JSON.parse(raw) || {};
        for (var k in base) if (!(k in o)) o[k] = base[k];
        if (!o.tickets) o.tickets = base.tickets;
        if (!o.guild) o.guild = base.guild;
        if (!o.guild.pvp) o.guild.pvp = base.guild.pvp;
        if (!o.stall) o.stall = base.stall;
        if (!o.boss) o.boss = base.boss;
        S = o;
      } catch (e) { S = base; }
    } else S = base;
    if (!S.boss.nextAt) S.boss.nextAt = B.now() + D.DUNGEONS.boss.respawn * 1000;
    return S;
  }
  function daily() {
    var d = today();
    if (S.day === d) return false;
    S.day = d;
    S.tickets = { exp: D.DUNGEONS.exp.tickets, rush: D.DUNGEONS.rush.tickets };
    S.runs = { exp: 0, rush: 0 };
    save();
    return true;
  }

  /* ------------------------------------------------------------ 이벤트 던전 */
  function dungeonCfg(id) { return D.DUNGEONS[id] || null; }
  function bossLeft() { return Math.max(0, (S.boss.nextAt || 0) - B.now()); }
  function dungeons() {
    daily();
    var out = [];
    for (var i = 0; i < D.DUNGEON_ORDER.length; i++) {
      var id = D.DUNGEON_ORDER[i], c = D.DUNGEONS[id];
      var row = {
        id: id, ic: c.ic, col: c.col, ko: c.nm.ko, en: c.nm.en, tagKo: c.tag.ko, tagEn: c.tag.en,
        dko: c.ds.ko, den: c.ds.en, howKo: c.how.ko, howEn: c.how.en,
        tickets: c.tickets, left: S.tickets[id] === undefined ? c.tickets : S.tickets[id],
        runs: S.runs[id] || 0, dur: c.dur
      };
      if (id === 'exp') { row.gear = 'EXP x' + c.xpMul; row.bonus = c.bonus.xp; }
      if (id === 'rush') { row.best = S.rushBest.score || 0; row.bestKills = S.rushBest.kills || 0; }
      if (id === 'boss') {
        row.leftMs = bossLeft();
        row.countdown = clock(row.leftMs);
        row.ready = row.leftMs <= 0;
        row.kills = S.boss.kills || 0;
        row.respawn = c.respawn;
      }
      out.push(row);
    }
    return out;
  }
  function bossPick() {
    var lv = (root.PalaceV10 && root.PalaceV10.state) ? root.PalaceV10.state().lv : 1;
    var idx = Math.min(2, Math.floor(lv / 70));
    return D.FIELD_BOSSES[idx];
  }
  function dungeonStart(id) {
    daily();
    var c = dungeonCfg(id);
    if (!c) return { ok: false, reason: 'unknown' };
    if (id === 'boss') {
      if (bossLeft() > 0) return { ok: false, reason: 'cooldown', left: bossLeft(), leftLabel: clock(bossLeft()) };
      return { ok: true, type: id, dur: 0, boss: bossPick(), cfg: c };
    }
    var left = S.tickets[id] === undefined ? c.tickets : S.tickets[id];
    if (left <= 0) return { ok: false, reason: 'tickets', left: 0 };
    S.tickets[id] = left - 1;
    S.runs[id] = (S.runs[id] || 0) + 1;
    S.dg = { type: id, at: B.now() };
    save();
    return { ok: true, type: id, left: S.tickets[id], dur: c.dur,
      plan: id === 'exp' ? { waves: c.waves, per: c.per, xpMul: c.xpMul } : { interval: c.interval, pack: c.pack, xpMul: c.xpMul } };
  }

  /* 던전 완료 보상 (index 가 실제 스폰·처치를 끝내고 부른다) */
  function dungeonReward(type, stats) {
    stats = stats || {};
    var c = dungeonCfg(type);
    if (!c) return { ok: false, reason: 'unknown' };
    var kills = Math.max(0, Math.round(stats.kills || 0));
    var out = { ok: true, type: type, kills: kills, xp: 0, gold: 0, jade: 0, gems: [], gear: null };
    if (type === 'exp') {
      out.xp = Math.round(c.bonus.xp * (stats.cleared ? 1 : 0.45));
      out.gold = Math.round(c.bonus.gold * (stats.cleared ? 1 : 0.4));
      out.jade = stats.cleared ? c.bonus.jade : Math.round(c.bonus.jade * 0.3);
      if (stats.cleared) {
        out.gems.push({ t: c.bonus.gem.t, g: c.bonus.gem.g });
        if (Math.random() < 0.5) out.gear = tierDropId(1);
      }
      if (stats.cleared && root.PalaceV10) root.PalaceV10.questAdd('wave', 1);
    } else if (type === 'rush') {
      var score = Math.max(0, Math.round(stats.score || kills * 12));
      out.score = score;
      out.xp = Math.round(score * 6.2);
      out.gold = Math.round(score * 8);
      out.jade = Math.min(320, Math.round(score / 40));
      if (score >= 900) out.gems.push({ t: c.bestGem.t, g: c.bestGem.g });
      if (score >= 1500) out.gems.push({ t: c.bestGem.t, g: c.bestGem.g });
      if (score > (S.rushBest.score || 0)) {
        S.rushBest = { score: score, kills: kills, best: score };
        out.newBest = true;
      }
    } else if (type === 'boss') {
      var r = c.reward;
      out.xp = Math.round(2600 * c.expMul * 0.35);
      out.gold = r.gold; out.jade = r.jade;
      var gtypes = ['ruby', 'sapphire', 'emerald', 'diamond'];
      for (var i = 0; i < r.gems; i++) out.gems.push({ t: gtypes[i % 4], g: 3 + (i % 2) });
      out.gear = tierDropId(2);
      S.boss.kills = (S.boss.kills || 0) + 1;
      S.boss.nextAt = B.now() + c.respawn * 1000;
      S.boss.last = { at: B.now(), jade: r.jade, gold: r.gold, gear: out.gear };
      guildAddContrib(60, true);
    }
    if (out.gold) B.addGold(out.gold);
    if (out.jade) B.addJade(out.jade);
    for (var g = 0; g < out.gems.length; g++) {
      var gm = out.gems[g];
      B.gemGive(gm.t, gm.g, 1);
    }
    if (out.gear) tierGrant(out.gear, 1, true);
    save();
    B.invalidate();
    return out;
  }
  function rushFinish(score, kills) { return dungeonReward('rush', { score: score, kills: kills }); }

  /* -------------------------------------------------------------- 필드 보스 */
  function bossInfo() {
    var left = bossLeft();
    var b = bossPick();
    return { id: b.id, ic: b.ic, ko: b.nm.ko, en: b.nm.en, col: b.col, tier: b.tier,
      leftMs: left, countdown: clock(left), ready: left <= 0, respawn: D.DUNGEONS.boss.respawn,
      kills: S.boss.kills || 0, hpMul: D.DUNGEONS.boss.hpMul };
  }
  function bossSpawned() {
    if (bossLeft() > 0) return { ok: false, reason: 'cooldown', left: bossLeft() };
    S.boss.nextAt = B.now() + 600 * 1000;   /* 소환 뒤 다시 10분 대기 (죽이면 리셋) */
    save();
    return { ok: true, boss: bossPick() };
  }

  /* --------------------------------------------------------------- 문파 */
  function guildLevelOf(contrib) {
    var lv = 1;
    for (var i = 0; i < D.GUILD_LEVELS.length; i++) if (contrib >= D.GUILD_LEVELS[i].need) lv = D.GUILD_LEVELS[i].lv;
    return lv;
  }
  function guildNeedNext(contrib) {
    for (var i = 0; i < D.GUILD_LEVELS.length; i++) if (contrib < D.GUILD_LEVELS[i].need) return D.GUILD_LEVELS[i].need;
    return D.GUILD_LEVELS[D.GUILD_LEVELS.length - 1].need;
  }
  function myGuildPower() {
    var g = S.guild, lv = guildLevelOf(g.contrib);
    return (g.created ? 420000 : 0) + g.contrib * 26 + lv * 18000 + (g.pvp.wins || 0) * 4200;
  }
  function guildList() {
    var out = [];
    for (var i = 0; i < D.GUILDS.length; i++) {
      var g = D.GUILDS[i];
      out.push({ id: g.id, ko: g.ko, en: g.en, crest: g.crest, col: g.col, power: g.power,
        members: g.members, cap: g.cap, contrib: g.contrib, rating: g.rating,
        lv: guildLevelOf(g.contrib), dko: g.ds.ko, den: g.ds.en,
        joined: S.guild.id === g.id, mine: false });
    }
    if (S.guild.id && S.guild.created) {
      out.push({ id: 'mine', ko: S.guild.name, en: S.guild.name, crest: '🛡️', col: '#ffd670',
        power: myGuildPower(), members: S.guild.members, cap: 30 + guildLevelOf(S.guild.contrib) * 2,
        contrib: S.guild.contrib, rating: S.guild.pvp.rating, lv: guildLevelOf(S.guild.contrib),
        dko: '내가 세운 문파', den: 'The sect you founded', joined: true, mine: true });
    }
    return out;
  }
  function guildJoin(id) {
    var g = D.GUILD_BY_ID[id];
    if (!g) return { ok: false, reason: 'unknown' };
    if (S.guild.id === id) return { ok: false, reason: 'already' };
    S.guild.id = id;
    S.guild.name = isEn() ? g.en : g.ko;
    S.guild.created = false;
    S.guild.members = g.members + 1;
    S.guild.contrib = Math.max(S.guild.contrib, 0) + 250;
    S.guild.coins = (S.guild.coins || 0) + 120;
    save();
    B.invalidate();
    return { ok: true, guild: id, ko: g.ko, en: g.en, coins: S.guild.coins, members: S.guild.members };
  }
  function guildCreate(name) {
    if (S.guild.id && !S.guild.created) return { ok: false, reason: 'joined' };
    var cost = D.GUILD_CREATE_COST;
    if (B.gold() < cost) return { ok: false, reason: 'gold', need: cost, gold: Math.round(B.gold()) };
    B.addGold(-cost);
    S.guild.id = 'mine';
    S.guild.name = (name || '').trim().slice(0, 16) || Sx('무명 문파', 'Nameless Sect');
    S.guild.created = true;
    S.guild.members = 1;
    S.guild.contrib = 0;
    S.guild.coins = 100;
    save();
    B.invalidate();
    return { ok: true, id: 'mine', name: S.guild.name, cost: cost, coins: S.guild.coins };
  }
  function guildLeave() {
    if (!S.guild.id) return { ok: false, reason: 'none' };
    var was = S.guild.name;
    S.guild.id = ''; S.guild.created = false; S.guild.members = 1;
    save(); B.invalidate();
    return { ok: true, left: was };
  }
  function guildAddContrib(n, silent) {
    if (!S.guild.id) return { ok: false, reason: 'none' };
    var before = guildLevelOf(S.guild.contrib);
    S.guild.contrib = Math.max(0, (S.guild.contrib || 0) + Math.round(n || 0));
    var after = guildLevelOf(S.guild.contrib);
    S.guild.coins = (S.guild.coins || 0) + Math.round((n || 0) * 0.25);
    if (after > before && !silent) {
      B.banner(Sx('문파 레벨 UP', 'SECT LEVEL UP'), Sx('문파 Lv.' + after + ' 달성!', 'Sect reached Lv.' + after), 'rank', 2.8);
    }
    save();
    return { ok: true, contrib: S.guild.contrib, level: after, up: after > before };
  }
  function guildContribute(gold) {
    if (!S.guild.id) return { ok: false, reason: 'none' };
    gold = Math.max(1000, Math.round(gold || 0));
    if (B.gold() < gold) return { ok: false, reason: 'gold', need: gold };
    B.addGold(-gold);
    var add = Math.round(gold / 100);
    var r = guildAddContrib(add);
    B.invalidate();
    return { ok: true, gold: gold, contrib: add, total: r.contrib, level: r.level, up: r.up };
  }
  function guildShopList() {
    var lv = guildLevelOf(S.guild.contrib), out = [];
    for (var i = 0; i < D.GUILD_SHOP.length; i++) {
      var it = D.GUILD_SHOP[i];
      out.push({ id: it.id, ic: it.ic, col: it.col, ko: it.nm.ko, en: it.nm.en, coins: it.coins,
        kind: it.kind, needLv: it.needLv, locked: lv < it.needLv, bought: (S.guild.shop || {})[it.id] | 0 });
    }
    return out;
  }
  function guildBuy(id) {
    if (!S.guild.id) return { ok: false, reason: 'none' };
    var it = null;
    for (var i = 0; i < D.GUILD_SHOP.length; i++) if (D.GUILD_SHOP[i].id === id) it = D.GUILD_SHOP[i];
    if (!it) return { ok: false, reason: 'unknown' };
    var lv = guildLevelOf(S.guild.contrib);
    if (lv < it.needLv) return { ok: false, reason: 'level', need: it.needLv };
    if ((S.guild.coins || 0) < it.coins) return { ok: false, reason: 'coins', need: it.coins, coins: S.guild.coins };
    S.guild.coins -= it.coins;
    var got = null;
    if (it.kind === 'gem') { B.gemGive(it.gem.t, it.gem.g, 1); got = { kind: 'gem', t: it.gem.t, g: it.gem.g }; }
    else if (it.kind === 'gear') { tierGrant(it.gear, 1, true); got = { kind: 'gear', id: it.gear }; }
    else if (it.kind === 'jade') { B.addJade(it.jade); got = { kind: 'jade', n: it.jade }; }
    else if (it.kind === 'buff') {
      if (root.PalaceV10 && root.PalaceV10.setBuff) root.PalaceV10.setBuff('card', 2 * 3600 * 1000);
      got = { kind: 'buff', hours: 2 };
    }
    S.guild.shop = S.guild.shop || {};
    S.guild.shop[id] = (S.guild.shop[id] | 0) + 1;
    save(); B.invalidate();
    return { ok: true, id: id, coins: S.guild.coins, got: got };
  }
  function guildWarWindow(nowMs) {
    var d = new Date(nowMs || B.now());
    var start = new Date(d.getFullYear(), d.getMonth(), d.getDate(), D.GUILD_WAR.openHour, D.GUILD_WAR.openMinute, 0);
    var end = new Date(start.getTime() + D.GUILD_WAR.minutes * 60000);
    var t = d.getTime();
    return { open: t >= start.getTime() && t <= end.getTime(),
      start: start.getTime(), end: end.getTime(),
      label: pad2(D.GUILD_WAR.openHour) + ':' + pad2(D.GUILD_WAR.openMinute) + ' ~ ' +
        pad2(D.GUILD_WAR.openHour) + ':' + pad2(D.GUILD_WAR.openMinute + D.GUILD_WAR.minutes) };
  }
  function guildRanking() {
    var rows = [], mineSeen = false;
    for (var i = 0; i < D.GUILDS.length; i++) {
      var g = D.GUILDS[i], mine = S.guild.id === g.id;
      if (mine) mineSeen = true;
      rows.push({ id: g.id, ko: g.ko, en: g.en, crest: g.crest, col: mine ? '#ffd670' : g.col,
        rating: mine ? S.guild.pvp.rating : g.rating,
        power: mine ? myGuildPower() : g.power, mine: mine });
    }
    if (S.guild.id && !mineSeen) {
      rows.push({ id: 'mine', ko: S.guild.name, en: S.guild.name,
        crest: '🛡️', col: '#ffd670', rating: S.guild.pvp.rating,
        power: myGuildPower(), mine: true });
    }
    rows.sort(function (a, b) { return b.rating - a.rating; });
    for (var k = 0; k < rows.length; k++) rows[k].rank = k + 1;
    return rows;
  }
  function guildBattle(forceWin) {
    if (!S.guild.id) return { ok: false, reason: 'none' };
    var win = guildWarWindow();
    if (!win.open && forceWin === undefined) return { ok: false, reason: 'closed', window: win.label };
    var rivals = [];
    for (var i = 0; i < D.GUILDS.length; i++) if (D.GUILDS[i].id !== S.guild.id) rivals.push(D.GUILDS[i]);
    if (!rivals.length) return { ok: false, reason: 'rival' };
    var rival = rivals[Math.floor(Math.random() * rivals.length)];
    var myPow = myGuildPower(), rvPow = rival.power * 0.62;
    var chance = clamp(myPow / (myPow + rvPow), 0.12, 0.88);
    var roll = forceWin === undefined ? Math.random() : (forceWin ? 0 : 0.99);
    var won = roll < chance;
    var rounds = [], myHp = 100, rvHp = 100;
    for (var r = 0; r < D.GUILD_WAR.rounds; r++) {
      var myHit = Math.round((8 + Math.random() * 14) * (won ? 1.25 : 0.85));
      var rvHit = Math.round((8 + Math.random() * 14) * (won ? 0.8 : 1.2));
      rvHp = Math.max(0, rvHp - myHit);
      myHp = Math.max(0, myHp - rvHit);
      rounds.push({ n: r + 1, myHit: myHit, rvHit: rvHit, myHp: myHp, rvHp: rvHp });
      if (myHp <= 0 || rvHp <= 0) break;
    }
    var reward = won ? D.GUILD_WAR.reward.win : D.GUILD_WAR.reward.lose;
    S.guild.coins = (S.guild.coins || 0) + reward.coins;
    B.addJade(reward.jade);
    var pv = S.guild.pvp;
    pv.played = (pv.played || 0) + 1;
    if (won) { pv.wins = (pv.wins || 0) + 1; pv.rating += 34; } else { pv.losses = (pv.losses || 0) + 1; pv.rating = Math.max(600, pv.rating - 16); }
    pv.last = { win: won, rival: rival.id, at: B.now(), rounds: rounds.length };
    var beforeRank = guildRanking();
    save(); B.invalidate();
    var afterRank = guildRanking();
    return { ok: true, win: won, rival: { id: rival.id, ko: rival.ko, en: rival.en, power: rvPow },
      chance: Math.round(chance * 1000) / 1000, rounds: rounds, coins: reward.coins, jade: reward.jade,
      rating: pv.rating, wins: pv.wins, losses: pv.losses,
      rank: (function () { for (var q = 0; q < afterRank.length; q++) if (afterRank[q].mine) return afterRank[q].rank; return 0; })(),
      rankBefore: (function () { for (var q2 = 0; q2 < beforeRank.length; q2++) if (beforeRank[q2].mine) return beforeRank[q2].rank; return 0; })() };
  }
  function guildInfo() {
    var g = S.guild, lv = guildLevelOf(g.contrib), need = guildNeedNext(g.contrib);
    var prev = 0;
    for (var i = 0; i < D.GUILD_LEVELS.length; i++) {
      if (D.GUILD_LEVELS[i].lv === lv) prev = D.GUILD_LEVELS[i].need;
    }
    var rank = 0;
    var rk = guildRanking();
    for (var r = 0; r < rk.length; r++) if (rk[r].mine) rank = rk[r].rank;
    return { joined: !!g.id, id: g.id, name: g.name, created: g.created,
      level: lv, contrib: g.contrib, nextNeed: need, prevNeed: prev,
      pct: need > prev ? Math.min(100, Math.round((g.contrib - prev) / (need - prev) * 100)) : 100,
      coins: g.coins || 0, members: g.members, cap: 30 + lv * 2,
      power: myGuildPower(), rating: g.pvp.rating, wins: g.pvp.wins, losses: g.pvp.losses,
      rank: rank, ranking: rk, war: guildWarWindow(),
      createCost: D.GUILD_CREATE_COST, shop: guildShopList(),
      lastWar: g.pvp.last || null };
  }

  /* -------------------------------------------------- Lv.10 단위 장비 */
  function tierGrant(id, n, silent) {
    var def = D.TIER_BY_ID[id];
    if (!def) return { ok: false, reason: 'unknown' };
    var ok = false;
    for (var i = 0; i < (n || 1); i++) {
      if (B.addGear(def, silent)) ok = true;
      S.tiers[id] = (S.tiers[id] | 0) + 1;
      S.drops = (S.drops | 0) + 1;
    }
    save();
    return { ok: true, id: id, count: S.tiers[id] | 0, granted: ok };
  }
  function tierDropId(bonus) {
    var lv = (root.PalaceV10 && root.PalaceV10.state) ? root.PalaceV10.state().lv : 1;
    var idx = clamp(Math.floor((lv - 1) / 10), 0, D.TIERS.length - 1);
    idx = clamp(idx + (Math.random() < 0.45 ? 1 : 0) + (bonus || 0), 0, D.TIERS.length - 1);
    var row = D.TIERS[idx];
    var it = row.items[Math.floor(Math.random() * row.items.length)];
    return it.id;
  }
  function tiers() {
    var lv = (root.PalaceV10 && root.PalaceV10.state) ? root.PalaceV10.state().lv : 1;
    var out = [];
    for (var i = 0; i < D.TIERS.length; i++) {
      var row = D.TIERS[i], items = [];
      for (var k = 0; k < row.items.length; k++) {
        var it = row.items[k];
        items.push({ id: it.id, kind: it.kind, slot: it.slot, ic: it.ic, ko: it.nm.ko, en: it.nm.en,
          st: it.st, rarity: it.rarity, value: it.value, owned: (S.tiers[it.id] | 0) > 0,
          count: S.tiers[it.id] | 0, locked: lv < it.lv, chasu: S.chasu[it.id] | 0 });
      }
      out.push({ lv: row.lv, idx: i, ko: row.ko, en: row.en, rarity: row.rarity,
        unlocked: lv >= row.lv, items: items });
    }
    return out;
  }
  function tierInfo(id) {
    var def = D.TIER_BY_ID[id];
    if (!def) return null;
    return { id: id, ko: def.nm.ko, en: def.nm.en, lv: def.lv, kind: def.kind, slot: def.slot,
      st: def.st, value: def.value, rarity: def.rarity, owned: (S.tiers[id] | 0) > 0,
      count: S.tiers[id] | 0, chasu: S.chasu[id] | 0 };
  }

  /* ------------------------------------------------------------ 차수 강화 */
  function chasuDef(n) { return D.CHASU[clamp(n | 0, 0, D.CHASU_MAX)] || D.CHASU[0]; }
  function gearStars(id) { try { return B.stars(id) | 0; } catch (e) { return 0; } }
  function chasuOf(id) { return clamp(S.chasu[id] | 0, 0, D.CHASU_MAX); }
  function chasuColor(id) { return chasuDef(chasuOf(id)).col; }
  function chasuBonus(id) {
    var d = chasuDef(chasuOf(id));
    return { n: d.n, atkPct: d.atkPct, critAdd: d.critAdd, col: d.col, hex: d.hex, ko: d.nm.ko, en: d.nm.en };
  }
  function chasuCost(id) {
    var next = chasuOf(id) + 1;
    if (next > D.CHASU_MAX) return null;
    return D.CHASU[next].cost;
  }
  function chasuUp(id) {
    var def = D.TIER_BY_ID[id];
    var known = def || (function () {
      var list = B.gearList() || [];
      for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
      return null;
    })();
    if (!known) return { ok: false, reason: 'gear' };
    var cur = chasuOf(id);
    if (cur >= D.CHASU_MAX) return { ok: false, reason: 'max', n: cur };
    var next = D.CHASU[cur + 1];
    var stars = gearStars(id);
    if (stars < next.stars) return { ok: false, reason: 'stars', need: next.stars, stars: stars };
    if (B.gold() < next.cost.gold) return { ok: false, reason: 'gold', need: next.cost.gold, gold: Math.round(B.gold()) };
    if (B.jade() < next.cost.jade) return { ok: false, reason: 'jade', need: next.cost.jade, jade: Math.round(B.jade()) };
    B.addGold(-next.cost.gold);
    B.addJade(-next.cost.jade);
    S.chasu[id] = cur + 1;
    save();
    B.invalidate();
    return { ok: true, id: id, n: cur + 1, col: next.col, atkPct: next.atkPct, critAdd: next.critAdd,
      cost: next.cost, stars: stars };
  }
  function chasuList() {
    var list = B.gearList() || [], out = [];
    for (var i = 0; i < list.length; i++) {
      var g = list[i];
      if (!g.owned) continue;
      var n = chasuOf(g.id), nx = n < D.CHASU_MAX ? D.CHASU[n + 1] : null;
      out.push({ id: g.id, name: g.name, ic: g.ic || '⚔️', slot: g.slot, rarity: g.rarity, col: g.col,
        equipped: !!g.equipped, stars: gearStars(g.id), chasu: n, color: chasuDef(n).col,
        atkPct: chasuDef(n).atkPct, critAdd: chasuDef(n).critAdd,
        next: nx ? { n: nx.n, col: nx.col, atkPct: nx.atkPct, critAdd: nx.critAdd, stars: nx.stars,
          gold: nx.cost.gold, jade: nx.cost.jade } : null });
    }
    out.sort(function (a, b) { return (b.equipped ? 1 : 0) - (a.equipped ? 1 : 0) || b.chasu - a.chasu; });
    return out;
  }
  /* 장착 장비 중 가장 높은 차수 → 3D 잔상·오라·스킬 색 */
  function topChasu() {
    var list = B.gearList() || [], best = 0, atk = 0, crit = 0, color = D.CHASU[0].col, hex = D.CHASU[0].hex;
    for (var i = 0; i < list.length; i++) {
      if (!list[i].equipped) continue;
      var n = chasuOf(list[i].id);
      if (n > best) { best = n; color = chasuDef(n).col; hex = chasuDef(n).hex; }
      atk += chasuDef(n).atkPct;
      crit += chasuDef(n).critAdd;
    }
    return { n: best, atkPct: atk, critAdd: crit, col: color, hex: hex, ko: chasuDef(best).nm.ko, en: chasuDef(best).nm.en };
  }
  function mods() {
    var t = topChasu();
    return { chasu: t.n, chasuAtkPct: t.atkPct, chasuCrit: t.critAdd, col: t.col, hex: t.hex };
  }

  /* ------------------------------------------------------------ 개인 상점 */
  function itemValue(kind, ref) {
    if (kind === 'gem') {
      var p = String(ref).split(':');
      var arr = D.GEM_VALUE[p[0]] || D.GEM_VALUE.ruby;
      return arr[clamp(parseInt(p[1], 10) || 1, 1, 5) - 1] || 800;
    }
    var def = D.TIER_BY_ID[ref];
    if (def) return def.value;
    var list = B.gearList() || [];
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === ref) {
        var rar = { common: 900, rare: 2400, epic: 6500, legendary: 16000, mythic: 40000 }[list[i].rarityKey] || 900;
        return rar;
      }
    }
    return 3000;
  }
  function itemLabel(kind, ref) {
    if (kind === 'gem') {
      var p = String(ref).split(':');
      var gm = root.PALACE_V10_DATA && root.PALACE_V10_DATA.GEM_TYPE_BY_ID[p[0]];
      return { ko: (gm ? gm.nm.ko : p[0]) + ' ' + p[1] + '등급', en: (gm ? gm.nm.en : p[0]) + ' Grade ' + p[1],
        ic: gm ? gm.ic : '💎', col: gm ? gm.col : '#7cc0ff' };
    }
    var def = D.TIER_BY_ID[ref];
    if (def) return { ko: def.nm.ko, en: def.nm.en, ic: def.ic, col: '#ffd670' };
    var list = B.gearList() || [];
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === ref) return { ko: list[i].name, en: list[i].name, ic: list[i].ic, col: list[i].col };
    }
    return { ko: ref, en: ref, ic: '⚔️', col: '#c3cbdc' };
  }
  /* kind: 'gear' | 'gem' — ref: 장비 id | 'ruby:3' */
  function stallList(kind, ref, price) {
    price = Math.max(1, Math.round(price || 0));
    if (S.stall.listings.length >= 8) return { ok: false, reason: 'full', max: 8 };
    if (kind === 'gear') {
      if (!(S.tiers[ref] | 0)) return { ok: false, reason: 'own' };
    } else if (kind === 'gem') {
      var p = String(ref).split(':');
      var have = 0;
      if (root.PalaceV10 && root.PalaceV10.gemCount) have = root.PalaceV10.gemCount(p[0], parseInt(p[1], 10) || 1);
      if (have < 1) return { ok: false, reason: 'own' };
      B.gemGive(p[0], parseInt(p[1], 10) || 1, -1);
    } else return { ok: false, reason: 'kind' };
    if (kind === 'gear') {
      var g = B.gearList() || [];
      for (var i = 0; i < g.length; i++) if (g[i].id === ref && g[i].equipped) return { ok: false, reason: 'equipped' };
      S.tiers[ref] = Math.max(0, (S.tiers[ref] | 0) - 1);
    }
    var lab = itemLabel(kind, ref);
    var row = { id: S.stall.nextId++, kind: kind, ref: ref, price: price, cur: 'gold',
      ko: lab.ko, en: lab.en, ic: lab.ic, col: lab.col, value: itemValue(kind, ref), at: B.now() };
    S.stall.listings.push(row);
    save();
    B.invalidate();
    return { ok: true, listing: row, listings: S.stall.listings.length };
  }
  function stallUnlist(id) {
    for (var i = 0; i < S.stall.listings.length; i++) {
      var l = S.stall.listings[i];
      if (l.id !== id) continue;
      S.stall.listings.splice(i, 1);
      if (l.kind === 'gear') S.tiers[l.ref] = (S.tiers[l.ref] | 0) + 1;
      else {
        var p = String(l.ref).split(':');
        B.gemGive(p[0], parseInt(p[1], 10) || 1, 1);
      }
      save(); B.invalidate();
      return { ok: true, id: id };
    }
    return { ok: false, reason: 'none' };
  }
  function stallServe(force) {
    var sold = [], gold = 0, customers = force ? 3 : 1 + Math.floor(Math.random() * 3);
    var left = [];
    for (var i = 0; i < S.stall.listings.length; i++) {
      var l = S.stall.listings[i];
      var ratio = l.price / Math.max(1, l.value);
      var chance = clamp(0.92 - (ratio - 0.7) * 0.8, 0.03, 0.95);
      var best = 0;
      for (var c = 0; c < customers; c++) if (Math.random() < chance) best = 1;
      if (force) best = 1;
      if (best) {
        var fee = Math.round(l.price * D.STALL_FEE_PCT / 100);
        var net = l.price - fee;
        B.addGold(net);
        gold += net;
        sold.push({ id: l.id, ko: l.ko, en: l.en, price: l.price, fee: fee, net: net, ic: l.ic });
        S.stall.sold.unshift({ id: l.id, ko: l.ko, en: l.en, price: l.price, net: net, at: B.now(), ic: l.ic });
      } else left.push(l);
    }
    S.stall.listings = left;
    S.stall.sold = S.stall.sold.slice(0, 12);
    save(); B.invalidate();
    return { ok: sold.length > 0, sold: sold, gold: gold, left: left.length, customers: customers };
  }
  function rivalStall() {
    /* 새로고침마다 이웃 노점 진열을 조금씩 바꾼다 */
    var out = [];
    for (var i = 0; i < D.STALL_RIVALS.length; i++) {
      var r = D.STALL_RIVALS[i];
      var key = r.id;
      var items = [];
      for (var k = 0; k < r.items.length; k++) {
        var it = r.items[k];
        var ref = it.gear || (it.gem.t + ':' + it.gem.g);
        var lab = itemLabel(it.gear ? 'gear' : 'gem', ref);
        items.push({ idx: k, kind: it.gear ? 'gear' : 'gem', ref: ref, price: it.price, cur: it.cur,
          ko: lab.ko, en: lab.en, ic: lab.ic, col: lab.col, value: itemValue(it.gear ? 'gear' : 'gem', ref),
          sold: !!((S.stall.bought || {})[key + '#' + k]) });
      }
      out.push({ id: r.id, ko: r.ko, en: r.en, col: r.col, rep: r.rep, items: items });
    }
    return out;
  }
  function stallBuy(rivalId, idx) {
    var r = null;
    for (var i = 0; i < D.STALL_RIVALS.length; i++) if (D.STALL_RIVALS[i].id === rivalId) r = D.STALL_RIVALS[i];
    if (!r) return { ok: false, reason: 'unknown' };
    var it = r.items[idx];
    if (!it) return { ok: false, reason: 'unknown' };
    var key = rivalId + '#' + idx;
    if ((S.stall.bought || {})[key]) return { ok: false, reason: 'sold' };
    if (it.cur === 'jade') {
      if (B.jade() < it.price) return { ok: false, reason: 'jade', need: it.price, jade: Math.round(B.jade()) };
      B.addJade(-it.price);
    } else {
      if (B.gold() < it.price) return { ok: false, reason: 'gold', need: it.price, gold: Math.round(B.gold()) };
      B.addGold(-it.price);
    }
    if (it.gear) tierGrant(it.gear, 1, true);
    else B.gemGive(it.gem.t, it.gem.g, 1);
    S.stall.bought = S.stall.bought || {};
    S.stall.bought[key] = 1;
    save(); B.invalidate();
    var lab = itemLabel(it.gear ? 'gear' : 'gem', it.gear || (it.gem.t + ':' + it.gem.g));
    return { ok: true, ko: lab.ko, en: lab.en, price: it.price, cur: it.cur };
  }
  function stallRefresh() {
    if (B.jade() < D.STALL_REFRESH_JADE) return { ok: false, reason: 'jade', need: D.STALL_REFRESH_JADE };
    B.addJade(-D.STALL_REFRESH_JADE);
    S.stall.bought = {};
    S.stall.refreshAt = B.now();
    var rv = D.STALL_RIVALS[Math.floor(Math.random() * D.STALL_RIVALS.length)];
    var g = D.TIER_GEAR[Math.floor(Math.random() * D.TIER_GEAR.length)];
    rv.items[0] = { gear: g.id, price: Math.round(g.value * (1.1 + Math.random() * 0.5)), cur: 'gold' };
    save(); B.invalidate();
    return { ok: true, cost: D.STALL_REFRESH_JADE, stalls: rivalStall() };
  }
  function stallView() {
    var total = 0;
    for (var i = 0; i < S.stall.listings.length; i++) total += S.stall.listings[i].price;
    return { listings: S.stall.listings.slice(), sold: S.stall.sold.slice(0, 8),
      stalls: rivalStall(), refreshJade: D.STALL_REFRESH_JADE,
      total: total, count: S.stall.listings.length, feePct: D.STALL_FEE_PCT };
  }

  /* ------------------------------------------------------------ 필드 드랍 */
  function logLoot(row) {
    S.loot.unshift(row);
    S.loot = S.loot.slice(0, 10);
    S.lastDrop = row;
    S.drops = (S.drops | 0) + 1;
  }
  function fieldDrop(e) {
    var boss = e && (e.kind === 'boss' || e.v11boss);
    var zoneMul = 1;
    if (root.PalaceV10) {
      var z = root.PALACE_V10_DATA.ZONE_BY_ID[root.PalaceV10.state().zone];
      if (z) zoneMul = z.dropMul;
    }
    var out = [];
    var gemRoll = Math.random();
    if (boss || gemRoll < D.DROP.gemChance * zoneMul) {
      var grades = D.DROP.gemGrades, roll = Math.random(), acc = 0, grade = 1;
      for (var gi = 0; gi < grades.length; gi++) { acc += grades[gi]; if (roll <= acc) { grade = gi + 1; break; } }
      var types = ['ruby', 'sapphire', 'emerald', 'diamond'];
      var t = types[Math.floor(Math.random() * types.length)];
      B.gemGive(t, grade, 1);
      var lab = itemLabel('gem', t + ':' + grade);
      out.push({ kind: 'gem', t: t, g: grade, ko: lab.ko, en: lab.en, ic: lab.ic, col: lab.col });
    }
    if (boss || Math.random() < D.DROP.gearChance * zoneMul) {
      var gid = tierDropId(boss ? 1 : 0);
      tierGrant(gid, 1, true);
      var def = D.TIER_BY_ID[gid];
      out.push({ kind: 'gear', id: gid, ko: def.nm.ko, en: def.nm.en, ic: def.ic, col: '#ffd670' });
    }
    if (!out.length) return null;
    for (var i = 0; i < out.length; i++) {
      out[i].boss = !!boss;
      logLoot({ kind: out[i].kind, ko: out[i].ko, en: out[i].en, ic: out[i].ic, col: out[i].col, at: B.now(), boss: !!boss });
    }
    save();
    return out;
  }

  /* --------------------------------------------------------------- 요약 */
  function hud() {
    daily();
    var g = S.guild, b = bossLeft(), t = topChasu();
    return { expLeft: S.tickets.exp, rushLeft: S.tickets.rush,
      bossLeft: b, bossLabel: clock(b), bossReady: b <= 0,
      guild: g.id ? g.name : '', guildLv: g.id ? guildLevelOf(g.contrib) : 0,
      guildCoins: g.coins || 0, stall: S.stall.listings.length,
      chasu: t.n, chasuCol: t.col, loot: S.drops || 0 };
  }
  function version() { return D.VERSION; }

  function init(bridge) {
    if (bridge) for (var k in bridge) if (typeof bridge[k] === 'function') B[k] = bridge[k];
    load();
    daily();
    if (!S.boss.nextAt) { S.boss.nextAt = B.now() + D.DUNGEONS.boss.respawn * 1000; save(); }
    return S;
  }
  function shared() { return S; }
  function reset() { S = fresh(); S.day = today(); S.boss.nextAt = B.now() + D.DUNGEONS.boss.respawn * 1000; save(); B.invalidate(); return S; }

  root.PalaceV11 = {
    VERSION: D.VERSION,
    init: init, state: shared, save: save, load: load, reset: reset, version: version,
    dungeons: dungeons, dungeonStart: dungeonStart, dungeonReward: dungeonReward, rushFinish: rushFinish,
    bossInfo: bossInfo, bossSpawned: bossSpawned, bossPick: bossPick,
    guildList: guildList, guildJoin: guildJoin, guildCreate: guildCreate, guildLeave: guildLeave,
    guildInfo: guildInfo, guildContribute: guildContribute, guildAddContrib: guildAddContrib,
    guildShop: guildShopList, guildBuy: guildBuy, guildBattle: guildBattle, guildRanking: guildRanking,
    tiers: tiers, tierInfo: tierInfo, tierGrant: tierGrant, tierDropId: tierDropId,
    chasu: chasuOf, chasuOf: chasuOf, chasuDef: chasuDef, chasuBonus: chasuBonus, chasuCost: chasuCost,
    chasuUp: chasuUp, chasuList: chasuList, chasuColor: chasuColor, topChasu: topChasu, mods: mods,
    stallList: stallList, stallUnlist: stallUnlist, stallServe: stallServe, stallBuy: stallBuy,
    stallRefresh: stallRefresh, stallView: stallView, itemValue: itemValue, itemLabel: itemLabel,
    fieldDrop: fieldDrop, lootLog: function () { return S.loot.slice(); }, hud: hud,
    clock: clock, num: num
  };
})(typeof window !== 'undefined' ? window : this);

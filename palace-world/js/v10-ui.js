/* =========================================================================
   궁궐 디펜스 V10 — 화면 (직업 · 스킬트리 · 사냥터 · 50성 강화 · 보석 · 사방신 ·
   30일 출석 · 퀘스트 · Lv.50 패스 · 옥패 패키지 · 경험치 버프 · AI · 오프라인)
   -------------------------------------------------------------------------
   모든 패널은 HTML 문자열을 돌려주고, 버튼은 data-a="v10" data-v="명령|인자" 로
   index.html 의 handleAction → PalaceV10UI.action 으로 돌아온다.
   ========================================================================= */
(function (root) {
  'use strict';

  var D = root.PALACE_V10_DATA;
  var V = null;          /* PalaceV10 */
  var B = {
    S: function (ko, en) { return (root.PALACE_LANG === 'en') ? en : ko; },
    openModal: function () {}, closeModal: function () {},
    refresh: function () {}, toast: function () {}, banner: function () {},
    hoverCard: function () {}, flash: function () {}
  };
  var TABS = ['jobs', 'skills', 'zones', 'strong', 'pets', 'attend', 'quest', 'pass', 'shop10'];
  var TAB_NAMES = {
    jobs: { ko: '직업', en: 'Jobs' }, skills: { ko: '스킬', en: 'Skills' },
    zones: { ko: '사냥터', en: 'Zones' }, strong: { ko: '강화·보석', en: 'Gear' },
    pets: { ko: '사방신', en: 'Pets' }, attend: { ko: '출석', en: 'Daily' },
    quest: { ko: '퀘스트', en: 'Quests' }, pass: { ko: 'Lv.50패스', en: 'Lv.50 Pass' },
    shop10: { ko: '옥패·버프', en: 'Jade' }
  };
  var queueRefresh = false;

  function S(ko, en) { return (root.PALACE_LANG === 'en') ? en : ko; }
  function num(n) { return (Math.round(n) + '').replace(/\B(?=(\d{3})+(?!\d))/g, ','); }
  function nm(o) { return o ? S(o.ko, o.en) : ''; }
  function pct(n) { return (Math.round(n * 10) / 10) + '%'; }

  /* ------------------------------------------------------------------ CSS */
  function ensureCss() {
    if (document.getElementById('v10css')) return;
    var st = document.createElement('style');
    st.id = 'v10css';
    st.textContent = [
      /* 칩 · 배지 */
      '#v10hud{position:fixed;left:8px;top:38px;z-index:22;display:flex;flex-direction:column;gap:4px;pointer-events:none;font-family:inherit}',
      '#v10hud .v10chip{pointer-events:auto;display:flex;align-items:center;gap:5px;padding:4px 8px 4px 6px;border-radius:11px;',
      'background:linear-gradient(180deg,rgba(16,24,44,.92),rgba(8,12,24,.92));border:1px solid rgba(255,209,110,.38);',
      'box-shadow:0 4px 14px rgba(0,0,0,.45),inset 0 0 12px rgba(90,140,255,.10);color:#e8eefc;font-size:9.5px;',
      'backdrop-filter:blur(6px);cursor:pointer;max-width:min(58vw,230px)}',
      '#v10hud .v10chip b{color:#ffd670;font-size:10px}',
      '#v10hud .v10chip .ic{font-size:13px;filter:drop-shadow(0 0 4px rgba(255,200,90,.5))}',
      '#v10hud .v10xp{flex:1;height:4px;min-width:34px;border-radius:99px;background:rgba(6,10,20,.9);overflow:hidden;display:block;margin-top:2px}',
      '#v10hud .v10xp i{display:block;height:100%;background:linear-gradient(90deg,#4fb6ff,#9be8ff)}',
      '#v10hud .v10zone{font-size:8px;color:#9fb4d6;letter-spacing:.02em}',
      '#v10hud .v10badges{display:flex;gap:4px;flex-wrap:wrap}',
      '#v10hud .v10bdg{pointer-events:auto;font-size:8.5px;padding:2px 6px;border-radius:99px;border:1px solid rgba(255,200,90,.45);',
      'background:rgba(10,16,30,.88);color:#ffe2a0;display:flex;gap:3px;align-items:center}',
      '#v10hud .v10bdg.ai{border-color:rgba(90,220,255,.55);color:#a8ecff}',
      '#v10hud .v10bdg.hot{border-color:rgba(255,120,90,.6);color:#ffb099;animation:v10pulse 1.6s infinite}',
      '@keyframes v10pulse{0%,100%{box-shadow:0 0 0 0 rgba(255,140,90,.0)}50%{box-shadow:0 0 10px 1px rgba(255,140,90,.45)}}',
      /* 탭 */
      '.stab10{cursor:pointer;font-family:inherit;font-weight:800;-webkit-tap-highlight-color:transparent;',
      'border:1px solid rgba(255,209,110,.35);background:linear-gradient(180deg,rgba(28,38,64,.9),rgba(12,18,34,.9));',
      'color:#ffe3a8;font-size:8.5px;padding:5px 7px;border-radius:8px;flex:0 0 auto;white-space:nowrap;min-width:0}',
      '.stab10.on{background:linear-gradient(180deg,#3a2c12,#22160a);border-color:#ffd670;color:#fff3cf;box-shadow:0 0 10px rgba(255,200,90,.35)}',
      '#modal .stabs{flex-wrap:nowrap;overflow-x:auto;scrollbar-width:none}',
      '#modal .stabs::-webkit-scrollbar{display:none}',
      /* 공용 카드 */
      '.v10wrap{display:flex;flex-direction:column;gap:8px}',
      '.v10sub{font-size:9px;color:#9fb4d6;margin:2px 0 0;line-height:1.5}',
      '.v10card{position:relative;border:1px solid rgba(120,160,255,.25);border-radius:12px;padding:9px 10px;',
      'background:linear-gradient(160deg,rgba(22,32,58,.95),rgba(9,14,26,.95));box-shadow:inset 0 1px 0 rgba(255,255,255,.05);color:#e9eefb}',
      '.v10card.on{border-color:#ffd670;box-shadow:0 0 16px rgba(255,200,90,.28),inset 0 0 18px rgba(255,200,90,.1)}',
      '.v10card .hd{display:flex;align-items:center;gap:7px}',
      '.v10card .big{font-size:15px;font-weight:800;letter-spacing:.02em}',
      '.v10card .ttl{font-size:10.5px;font-weight:700}',
      '.v10card .ds{font-size:8.5px;color:#9fb4d6;line-height:1.45;margin-top:3px}',
      '.v10row{display:flex;gap:6px;align-items:center;flex-wrap:wrap;margin-top:6px}',
      '.v10btn{border:1px solid rgba(255,209,110,.45);background:linear-gradient(180deg,#3a2c12,#1d1508);color:#ffe6ab;',
      'font-size:9px;padding:5px 9px;border-radius:8px;cursor:pointer;font-weight:700}',
      '.v10btn.alt{border-color:rgba(110,190,255,.45);background:linear-gradient(180deg,#132a44,#0a1726);color:#bfe6ff}',
      '.v10btn.dim{opacity:.45;pointer-events:none}',
      '.v10btn.gem{border-color:rgba(190,130,255,.5);background:linear-gradient(180deg,#2a1740,#150a22);color:#e3c6ff}',
      '.v10stat{display:flex;gap:6px;flex-wrap:wrap;margin-top:5px}',
      '.v10stat span{font-size:8.5px;padding:2px 6px;border-radius:6px;background:rgba(90,140,255,.12);border:1px solid rgba(110,170,255,.25);color:#cfe2ff}',
      '.v10stars{font-size:11px;letter-spacing:1px;color:#ffd670;text-shadow:0 0 8px rgba(255,200,90,.5)}',
      '.v10bar{height:5px;border-radius:99px;background:rgba(6,10,20,.9);overflow:hidden;margin-top:5px}',
      '.v10bar i{display:block;height:100%;background:linear-gradient(90deg,#3fb6e8,#8fe6ff)}',
      '.v10bar.gold i{background:linear-gradient(90deg,#c98b2a,#ffd670)}',
      '.v10grid2{display:grid;grid-template-columns:1fr 1fr;gap:7px}',
      '.v10grid4{display:grid;grid-template-columns:repeat(4,1fr);gap:6px}',
      '.v10sock{display:inline-flex;align-items:center;justify-content:center;width:20px;height:20px;border-radius:6px;',
      'border:1px dashed rgba(150,180,255,.4);font-size:9px;background:rgba(10,16,30,.8);cursor:pointer}',
      '.v10sock.on{border-style:solid;border-color:#8fd8ff;box-shadow:0 0 8px rgba(110,200,255,.5)}',
      /* 스킬 트리 */
      '.v10tree{display:flex;flex-direction:column;gap:6px}',
      '.v10node{display:flex;gap:8px;align-items:flex-start;border-radius:10px;padding:7px 8px;border:1px solid rgba(110,160,255,.22);',
      'background:linear-gradient(160deg,rgba(20,30,54,.95),rgba(8,13,24,.95))}',
      '.v10node.act{border-color:rgba(255,190,90,.4)}',
      '.v10node.lock{opacity:.5}',
      '.v10node .ic{width:30px;height:30px;border-radius:9px;display:flex;align-items:center;justify-content:center;font-size:15px;',
      'background:radial-gradient(circle at 50% 35%,rgba(90,150,255,.35),rgba(10,16,30,.9));border:1px solid rgba(120,180,255,.4)}',
      '.v10node.act .ic{background:radial-gradient(circle at 50% 35%,rgba(255,190,90,.4),rgba(24,16,8,.9));border-color:rgba(255,200,90,.55)}',
      /* 출석 그리드 */
      '.v10att{display:grid;grid-template-columns:repeat(6,1fr);gap:5px}',
      '.v10att .cell{border-radius:8px;border:1px solid rgba(120,160,255,.22);background:rgba(10,16,30,.9);padding:5px 3px;text-align:center;font-size:7.5px;color:#c9d8f2;position:relative}',
      '.v10att .cell.done{background:linear-gradient(180deg,rgba(40,70,50,.9),rgba(12,26,16,.9));border-color:rgba(90,220,150,.45);color:#a8f0c4}',
      '.v10att .cell.today{border-color:#ffd670;box-shadow:0 0 12px rgba(255,200,90,.45);color:#ffe9b8}',
      '.v10att .cell.mile{border-color:rgba(255,160,220,.5)}',
      '.v10att .cell b{display:block;font-size:9px;color:#ffd670}',
      /* 펫 */
      '.v10pet{border-radius:12px;padding:8px;border:1px solid rgba(120,160,255,.25);background:linear-gradient(170deg,rgba(20,32,58,.96),rgba(8,12,24,.96));text-align:center;color:#e9eefb}',
      '.v10pet.on{border-color:#ffd670;box-shadow:0 0 16px rgba(255,200,90,.3)}',
      '.v10pet .bird{font-size:22px;line-height:1.1;filter:drop-shadow(0 0 10px currentColor)}',
      /* 오프라인 모달 */
      '.v10off{text-align:center}',
      '.v10off .big{font-size:26px;font-weight:900;color:#ffd670;text-shadow:0 0 16px rgba(255,200,90,.5)}',
      '.v10off .row{display:flex;justify-content:space-between;font-size:10px;padding:5px 2px;border-bottom:1px dashed rgba(120,160,255,.2)}',
      /* 직업 선택 */
      '.v10job{display:grid;grid-template-columns:1fr;gap:7px}',
      '.v10job .v10card{cursor:pointer}'
    ].join('\n');
    document.head.appendChild(st);
  }

  /* ------------------------------------------------------------- 공용 조각 */
  function tabBar(active) {
    ensureCss();
    var html = '<button class="stab10" data-a="shoptab" data-v="lobby">↩ ' + S('로비', 'Lobby') + '</button>';
    for (var i = 0; i < TABS.length; i++) {
      var id = TABS[i], t = TAB_NAMES[id];
      html += '<button class="stab10' + (active === id ? ' on' : '') + '" data-a="shoptab" data-v="' + id + '">' +
        S(t.ko, t.en) + '</button>';
    }
    return html;
  }
  function head(icon, title, sub) {
    return '<h3>' + icon + ' ' + title + '</h3>' + '<p class="sub">' + (sub || '') + '</p>';
  }
  function act(cmd, args, ko, en, cls) {
    var v = cmd + (args && args.length ? '|' + args.join('|') : '');
    return '<button class="v10btn' + (cls ? ' ' + cls : '') + '" data-a="v10" data-v="' + v + '">' + S(ko, en) + '</button>';
  }

  /* --------------------------------------------------------------- 1) 직업 */
  function jobsPanel() {
    var li = V.levelInfo(), mods = V.mods(), list = V.jobs(), cur = V.jobDef(li.job);
    var html = head('🥋', S('5직업 · 거상식 하이브리드', 'Five Jobs · Hybrid Classes'),
      S('직업마다 기본 능력치·무기·스킬 트리가 다릅니다. 언제든 바꿀 수 있고, 배운 스킬은 직업별로 남습니다.',
        'Each job has its own stats, weapon and skill tree. Switch any time; learned skills stay with each job.'));
    html += '<div class="v10card on"><div class="hd"><span class="big" style="color:' + cur.col + '">' + cur.ic + ' ' + nm(cur.nm) + '</span>' +
      '<span class="v10stat" style="margin-left:auto;margin-top:0"><span>Lv.' + li.lv + ' / ' + li.cap + '</span><span>SP ' + li.sp + '</span></span></div>' +
      '<div class="v10bar gold"><i style="width:' + li.pct + '%"></i></div>' +
      '<div class="v10stat"><span>⚔️ ' + S('공격', 'ATK') + ' x' + mods.atkMul + '</span><span>❤️ ' + S('체력', 'HP') + ' x' + mods.hpMul + '</span>' +
      '<span>💨 ' + S('속도', 'SPD') + ' x' + mods.spdMul + '</span><span>🎯 ' + S('사거리', 'RNG') + ' ' + mods.rng + 'm</span>' +
      '<span>🍀 ' + S('치명타', 'CRIT') + ' ' + pct(mods.crit * 100) + '</span><span>⭐ ' + S('무기', 'Weapon') + ' +' + mods.weaponStars + S('성', '★') + '</span></div>' +
      '<p class="v10sub">' + S(cur.ds.ko, cur.ds.en) + '</p></div>';
    html += '<div class="v10job">';
    for (var i = 0; i < list.length; i++) {
      var j = list[i];
      var jart = (typeof jobArt === 'function') ? jobArt(j.id) : '';
      html += '<div class="v10card' + (j.current ? ' on' : '') + (jart ? ' jobart' : '') + '"' +
        (jart ? ' style="--art:url(' + jart + ')"' : '') +
        ' data-a="v10" data-v="job|' + j.id + '">' +
        (jart ? '<span class="v10jobArt"></span>' : '') +
        '<div class="hd"><span style="font-size:17px">' + j.ic + '</span><span class="ttl" style="color:' + j.col + '">' + nm({ ko: j.ko, en: j.en }) + '</span>' +
        (j.current ? '<span class="v10stat" style="margin:0 0 0 auto;margin-top:0"><span>' + S('사용 중', 'ACTIVE') + '</span></span>' : '') + '</div>' +
        '<div class="ds">' + S(j.dko, j.den) + '</div>' +
        '<div class="v10stat"><span>' + S(j.tags.ko, j.tags.en) + '</span><span>ATK ' + j.base.atk + '</span>' +
        '<span>HP ' + j.base.hp + '</span><span>SPD ' + j.base.spd + '</span><span>CRIT ' + Math.round(j.base.crit * 100) + '%</span>' +
        '<span>RNG ' + j.base.rng + 'm</span></div></div>';
    }
    html += '</div>';
    return html;
  }

  /* --------------------------------------------------------- 2) 스킬 트리 */
  function skillsPanel() {
    var li = V.levelInfo(), list = V.skills(), cur = V.jobDef(li.job);
    var html = head('🌳', S('직업별 스킬 트리', 'Job Skill Tree'),
      S('레벨이 오르면 스킬 포인트 +2. 노드를 눌러 액티브·패시브를 해금하세요.',
        '+2 skill points per level. Tap a node to unlock actives and passives.'));
    html += '<div class="v10card on"><div class="hd"><span class="big" style="color:' + cur.col + '">' + cur.ic + ' ' + nm(cur.nm) + ' Lv.' + li.lv + '</span>' +
      '<span class="v10stat" style="margin-left:auto"><span>SP <b>' + li.sp + '</b></span></span></div>' +
      '<div class="v10row">' + act('skillreset', [], '스킬 초기화 (옥패 100)', 'Reset skills (100 jade)', 'alt') +
      act('shoptab', ['jobs'], '직업 바꾸기', 'Switch job', 'alt') + '</div></div>';
    html += '<div class="v10tree">';
    for (var i = 0; i < list.length; i++) {
      var nd = list[i], locked = !nd.unlocked, cls = (nd.kind === 'active' ? 'act' : '') + (locked ? ' lock' : '');
      var btn;
      if (nd.maxed) btn = '<span class="v10stat"><span>MAX</span></span>';
      else if (locked) btn = '<span class="v10stat"><span>🔒 Lv.' + nd.reqLv + '</span></span>';
      else btn = act('learn', [nd.id], '배우기 · SP 1', 'Learn · 1 SP', nd.canLearn ? '' : 'dim');
      html += '<div class="v10node ' + cls + '"><div class="ic">' + (nd.kind === 'active' ? '⚡' : '🛡') + '</div>' +
        '<div style="flex:1;min-width:0"><div class="ttl">' + nm({ ko: nd.ko, en: nd.en }) +
        ' <span style="color:#8fd8ff;font-size:8.5px">Lv.' + nd.lv + '/' + nd.max + '</span>' +
        (nd.kind === 'active' ? ' <span style="color:#ffd670;font-size:8px">ACTIVE</span>' : ' <span style="color:#9fe8b8;font-size:8px">PASSIVE</span>') +
        '</div><div class="ds">' + S(nd.dko, nd.den) + '</div>' +
        '<div class="v10stat"><span>' + S('요구 Lv.', 'Req Lv.') + nd.reqLv + '</span>' + (nd.lv ? '<span>' + S('현재 효과 ', 'Now ') + (nd.lv * (nd.max || 1)) + '</span>' : '') + '</div></div>' +
        '<div style="align-self:center">' + btn + '</div></div>';
    }
    html += '</div>';
    return html;
  }

  /* --------------------------------------------------------- 3) 사냥터 */
  function zonesPanel() {
    var list = V.zones(), cur = V.zone(), li = V.levelInfo();
    var html = head('🗺️', S('테마 사냥터 5종 · Lv.1~200', 'Five Hunting Grounds · Lv.1-200'),
      S('사냥터마다 배경·조명·등장 몬스터·보상 배율이 다릅니다. 레벨이 맞아야 입장합니다.',
        'Each ground changes the light, enemy pool and reward rates. Your level must match.'));
    for (var i = 0; i < list.length; i++) {
      var z = list[i], on = z.current;
      html += '<div class="v10card' + (on ? ' on' : '') + '"><div class="hd"><span class="big">' + z.ic + ' ' + nm({ ko: z.ko, en: z.en }) + '</span>' +
        '<span class="v10stat" style="margin-left:auto"><span>Lv.' + z.lvMin + '~' + z.lvMax + '</span></span></div>' +
        '<div class="ds">' + S(z.dko, z.den) + '</div>' +
        '<div class="v10stat"><span>EXP x' + z.xpMul + '</span><span>' + S('골드', 'Gold') + ' x' + z.goldMul + '</span><span>' + S('보석', 'Gems') + ' x' + z.dropMul + '</span>' +
        '<span>' + S('조명 ', 'light ') + z.light + '</span></div>' +
        '<div class="v10row">' + (on ? '<span class="v10stat"><span>' + S('사냥 중', 'HUNTING HERE') + '</span></span>'
          : (z.unlocked ? act('zone', [z.id], '이동', 'Travel') : '<span class="v10stat"><span>🔒 Lv.' + z.need + ' ' + S('더 필요', 'more') + '</span></span>')) +
        '</div></div>';
    }
    return html;
  }

  /* ------------------------------------------------ 4) 50성 강화 · 보석 */
  function strongPanel() {
    ensureCss();
    var list = V.gems(), li = V.levelInfo();
    var gears = (B.gearList && B.gearList()) || [];
    var html = head('⚒️', S('강화 1~50성 · 4색 보석', 'Enhance 1-50★ · Four Gems'),
      S('별을 올려 장비를 극대화하고, 홈에 보석을 박아 능력치를 더하세요. 실패해도 별은 떨어지지 않습니다.',
        'Raise stars to max your gear and socket gems into the slots. A failed attempt never drops a star.'));
    var owned = [], i;
    for (i = 0; i < gears.length; i++) if (gears[i].owned) owned.push(gears[i]);
    if (!owned.length) {
      html += '<div class="v10card"><div class="ds">' + S('보유한 장비가 없습니다 — 결투장·보스·거래소에서 장비를 먼저 얻으세요.',
        'No gear yet — earn gear from the arena, bosses and exchange.') + '</div></div>';
    }
    for (i = 0; i < owned.length; i++) {
      var g = owned[i], st = V.stars(g.id), bonus = V.starBonus(st), cost = V.enhanceCost(g.id);
      var chance = Math.min(0.98, V.chanceFor(st) + 0.25), ch0 = V.chanceFor(st);
      var socks = V.socketsOf(g.id);
      var slotNm = { weapon: { ko: '무기', en: 'Weapon' }, hat: { ko: '모자', en: 'Hat' },
        cape: { ko: '망토', en: 'Cape' }, aura: { ko: '오라', en: 'Aura' } }[g.slot] || { ko: '장비', en: 'Gear' };
      html += '<div class="v10card' + (st >= 40 ? ' on' : '') + '">' +
        '<div class="hd"><span style="font-size:16px">' + (g.ic || '⚔️') + '</span>' +
        '<div style="flex:1;min-width:0"><div class="ttl">' + g.name + ' <span style="font-size:8px;color:' + (g.col || '#c3cbdc') + '">' + (g.rarity || '') + '</span></div>' +
        '<div class="v10sub">' + S(slotNm.ko, slotNm.en) + ' · ' + S('별당 공격력 +2.5%', '+2.5% ATK per star') + '</div></div>' +
        '<div style="text-align:right"><div class="big v10stars">+' + st + '★</div>' +
        '<div class="v10sub">' + (st >= 50 ? S('최대', 'MAX') : S('성공 ', 'odds ') + Math.round(ch0 * 100) + '%') + '</div></div></div>' +
        '<div class="v10stat"><span>' + S('공격력 ', 'ATK ') + '+' + pct(bonus.atkPct) + '</span>' +
        (bonus.critAdd ? '<span>CRIT +' + bonus.critAdd + '%</span>' : '') +
        '<span>' + S('강화 비용 ', 'cost ') + num(cost.gold) + S('냥', 'g') + '</span>' +
        (st >= 50 ? '<span>' + S('★ 최대', 'MAX ★') + '</span>'
          : '<span>' + S('보호 강화 ', 'safe ') + Math.round(chance * 100) + '%</span>') + '</div>' +
        '<div class="v10row">' + act('enh', [g.id], '강화', 'Enhance', '') +
        act('enhp', [g.id], '보호 강화 · 💠20', 'Safe · 20 jade', 'alt') +
        '<span style="margin-left:auto;display:flex;gap:4px;align-items:center">' +
        socketsHtml(g.id, socks) + '</span></div></div>';
    }
    /* 보석 인벤토리 + 합성 */
    html += '<p class="sub" style="margin-top:6px"><b>💎 ' + S('보석 가방 · 3개 합성 → 상위 등급', 'Gem bag · fuse 3 into the next grade') + '</b></p>';
    for (i = 0; i < list.length; i++) {
      var t = list[i];
      var vals = D.GEM_TYPE_BY_ID[t.id].per.join('/');
      html += '<div class="v10card"><div class="hd"><span class="big" style="color:' + t.col + '">' + t.ic + ' ' + nm({ ko: t.ko, en: t.en }) + '</span>' +
        '<span class="v10stat" style="margin-left:auto"><span>' + S(t.statKo, t.statEn) + ' +' + vals + '%</span></span></div>' +
        '<div class="v10row" style="gap:4px">';
      for (var r = 0; r < t.rows.length; r++) {
        var row = t.rows[r], can = row.n >= 3 && row.grade < 5;
        html += '<button class="v10btn' + (can ? ' gem' : ' dim') + '" style="padding:4px 6px;font-size:8px" data-a="v10" data-v="synth|' + t.id + '|' + row.grade + '">' +
          'G' + row.grade + ' · ' + row.n + (can ? ' 🔄' : '') + '</button>';
      }
      html += '</div></div>';
    }
    html += '<p class="v10sub">' + S('보석 홈을 누르면 그 자리의 보석을 뺍니다 · 보석은 등급이 높을수록 효과가 커집니다',
      'Tap a socket to remove its gem · higher grades give bigger bonuses') + '</p>';
    return html;
  }
  function socketsHtml(gearId, socks) {
    var out = '';
    for (var i = 0; i < D.SOCKETS_PER_GEAR; i++) {
      var g = socks[i];
      if (g) {
        var tt = D.GEM_TYPE_BY_ID[g.t];
        out += '<span class="v10sock on" title="' + nm({ ko: tt.nm.ko, en: tt.nm.en }) + '" style="color:' + tt.col + ';border-color:' + tt.col + '" data-a="v10" data-v="unsocket|' + gearId + '|' + i + '">' + tt.ic + '</span>';
      } else {
        out += '<span class="v10sock" data-a="v10" data-v="socketmenu|' + gearId + '|' + i + '">＋</span>';
      }
    }
    return out;
  }
  /* 보석 선택 모달 (홈 클릭 시) */
  function socketMenu(gearId, idx) {
    ensureCss();
    var list = V.gems(), html = '';
    html += '<h3>💎 ' + S('보석 장착', 'Socket a Gem') + '</h3><p class="sub">' +
      S('장비의 빈 홈에 보석을 넣습니다. 3개를 합성하면 상위 등급이 됩니다.', 'Pick a gem for the empty slot. Fuse 3 to reach the next grade.') + '</p>';
    for (var i = 0; i < list.length; i++) {
      var t = list[i];
      if (!t.total) continue;
      html += '<div class="v10card"><div class="hd"><span class="ttl" style="color:' + t.col + '">' + t.ic + ' ' + nm({ ko: t.ko, en: t.en }) + '</span></div><div class="v10row">';
      for (var r = 0; r < t.rows.length; r++) {
        var row = t.rows[r];
        if (!row.n) continue;
        var eff = D.GEM_TYPE_BY_ID[t.id];
        html += act('socket', [gearId, t.id, row.grade], S('G' + row.grade + ' (' + row.n + ')', 'G' + row.grade + ' (' + row.n + ')'), '', 'alt');
      }
      html += '</div></div>';
    }
    html += '<div class="v10row">' + act('shoptab', ['strong'], S('닫기', 'Close'), '', 'alt') + '</div>';
    B.openModal(html);
    return html;
  }

  /* ------------------------------------------------------- 5) 사방신 펫 */
  function petsPanel() {
    var list = V.pets(), cp = V.cape();
    var html = head('🐲', S('사방신 펫 · 망토', 'Four Guardian Pets · Cape'),
      S('청룡·백호·주작·현무가 따라다니며 오라를 주고, 전투 중 고유 스킬을 씁니다. 망토도 함께 강화됩니다.',
        'Azure Dragon, White Tiger, Vermilion Bird and Black Tortoise follow you, grant auras and cast skills. The cape levels up too.'));
    html += '<div class="v10grid2">';
    for (var i = 0; i < list.length; i++) {
      var p = list[i];
      html += '<div class="v10pet' + (p.active ? ' on' : '') + '">' +
        '<div class="bird" style="color:' + p.col + '">' + p.ic + '</div>' +
        '<div class="ttl" style="color:' + p.col + ';font-size:10px">' + nm({ ko: p.ko, en: p.en }) + '</div>' +
        '<div class="v10sub">' + S(p.tierKo, p.tierEn) + ' · Lv.' + p.lv + '</div>' +
        '<div class="v10sub" style="color:#cfe2ff">' + S(p.auraKo, p.auraEn) + '</div>' +
        '<div class="v10sub">' + S(p.skill.ds.ko, p.skill.ds.en) + '</div>' +
        (p.unlocked
          ? '<div class="v10row" style="justify-content:center">' +
            (p.active ? '<span class="v10stat"><span>' + S('함께 있음', 'ACTIVE') + '</span></span>' : act('pet', [p.id], '선택', 'Select', 'alt')) +
            act('petup', [p.id], '강화 · 💠' + p.upCost.jade, 'Up · ' + p.upCost.jade + ' jade', 'gem') + '</div>'
          : '<div class="v10sub" style="color:#ffb099">🔒 Lv.' + p.lvReq + ' ' + S('해금', 'to unlock') + '</div>') +
        '</div>';
    }
    html += '</div>';
    html += '<div class="v10card on"><div class="hd"><span class="big">🧣 ' + nm({ ko: cp.ko, en: cp.en }) + '</span>' +
      '<span class="v10stat" style="margin-left:auto"><span>Lv.' + cp.lv + '/10</span></span></div>' +
      '<div class="v10stat"><span>' + S('공격력 +', 'ATK +') + cp.atkPct + '%</span><span>' + S('체력 +', 'HP +') + cp.hpPct + '%</span>' +
      '<span>' + S('비용 ', 'Cost ') + num(cp.upCost.gold) + S('냥 · 💠', 'g · ') + cp.upCost.jade + '</span></div>' +
      '<div class="v10row">' + act('capeup', [], '망토 강화', 'Upgrade cape', cp.lv >= 10 ? 'dim' : '') + '</div></div>';
    return html;
  }

  /* --------------------------------------------------------- 6) 30일 출석 */
  function attendPanel() {
    var a = V.attendance();
    var html = head('📅', S('30일 출석부', '30-Day Attendance'),
      S('하루 한 번 출석 보상을 받습니다. 7·14·21·28·30일에는 큰 보상이 기다립니다.',
        'Claim once a day. Days 7, 14, 21, 28 and 30 hold the big rewards.'));
    html += '<div class="v10card on"><div class="hd"><span class="big">' + S('연속 ', 'Streak ') + a.streak + S('일', ' days') + '</span>' +
      '<span class="v10stat" style="margin-left:auto"><span>' + S('다음 ', 'Next ') + a.day + S('일차', ' day') + '</span></span></div>' +
      '<div class="v10row">' + (a.claimedToday
        ? '<span class="v10stat"><span>' + S('오늘 출석 완료 · 내일 다시', 'Claimed today · come back tomorrow') + '</span></span>'
        : act('attend', [], '오늘 출석 받기', "Claim today's reward", 'gem')) + '</div></div>';
    html += '<div class="v10att">';
    for (var i = 0; i < a.grid.length; i++) {
      var g = a.grid[i], cls = (g.claimed ? 'done' : '') + (g.today ? ' today' : '') + (g.milestone ? ' mile' : '');
      var icon = g.kind === 'gold' ? '🪙' : g.kind === 'jade' ? '💠' : g.kind === 'xp' ? '✨' : '💎';
      html += '<div class="cell ' + cls + '"><b>D' + g.d + '</b>' + icon + '<div>' + num(g.n) + '</div></div>';
    }
    html += '</div>';
    return html;
  }

  /* ------------------------------------------------ 7) 자동 일일 퀘스트 */
  function questPanel() {
    var q = V.quests();
    var html = head('📜', S('자동 일일 퀘스트', 'Auto Daily Quests'),
      S('사냥·강화·웨이브가 자동으로 기록됩니다. 완료하면 보상을 받으세요. (AI 자동사냥과 함께면 저절로 채워집니다)',
        'Hunts, enhances and waves are tracked automatically. Claim when complete (auto-hunt fills them for you).'));
    for (var i = 0; i < q.list.length; i++) {
      var r = q.list[i];
      html += '<div class="v10card' + (r.done ? ' on' : '') + '"><div class="hd"><span class="ttl">' + nm({ ko: r.ko, en: r.en }) + '</span>' +
        '<span class="v10stat" style="margin-left:auto"><span>' + r.cur + ' / ' + r.need + '</span></span></div>' +
        '<div class="v10bar gold"><i style="width:' + r.pct + '%"></i></div>' +
        '<div class="v10row">' + (r.claimed ? '<span class="v10stat"><span>' + S('받음', 'Claimed') + '</span></span>'
          : act('qclaim', [r.id], S('보상 🪙', 'Claim 🪙') + num(r.gold) + ' · 💠' + r.jade, 'Claim', r.done ? '' : 'dim')) + '</div></div>';
    }
    return html;
  }

  /* --------------------------------------------------------- 8) Lv.50 패스 */
  function passPanel() {
    var p = V.lv50pass(), li = V.levelInfo();
    var html = head('🎖️', S('Lv.50 신규 패스', 'Level 50 New Pass'),
      S('Lv.10/20/30/40/50 마다 보상. 50을 찍으면 신화급 5등급 보석까지.',
        'Rewards at Lv.10/20/30/40/50. Reaching 50 grants a mythic grade-5 gem.'));
    html += '<div class="v10card on"><div class="hd"><span class="big">Lv.' + li.lv + ' / ' + li.cap + '</span>' +
      '<span class="v10stat" style="margin-left:auto"><span>' + S('다음 보상 Lv.', 'Next at Lv.') + (p.nextLv || '-') + '</span></span></div>' +
      '<div class="v10bar gold"><i style="width:' + li.pct + '%"></i></div></div>';
    for (var i = 0; i < p.rows.length; i++) {
      var r = p.rows[i];
      html += '<div class="v10card' + (r.unlocked && !r.claimed ? ' on' : '') + '"><div class="hd">' +
        '<span class="ttl">Lv.' + r.lv + (r.big ? ' 👑' : '') + '</span>' +
        '<span class="v10stat" style="margin-left:auto"><span>💠' + r.jade + '</span><span>🪙' + num(r.gold) + '</span>' +
        (r.gem ? '<span>💎 ' + r.gem.g + S('등급 ', 'grade ') + (D.GEM_TYPE_BY_ID[r.gem.t] ? nm(D.GEM_TYPE_BY_ID[r.gem.t].nm) : '') + '</span>' : '') + '</span></div>' +
        '<div class="v10row">' + (r.claimed ? '<span class="v10stat"><span>' + S('수령 완료', 'Claimed') + '</span></span>'
          : act('passclaim', [r.lv], r.unlocked ? '보상 받기' : 'Lv.' + r.lv + ' 필요', r.unlocked ? 'Claim' : 'Need Lv.' + r.lv, r.unlocked ? 'gem' : 'dim')) + '</div></div>';
    }
    return html;
  }

  /* ------------------------------------- 9) 옥패 5종 · 경험치 버프 · AI */
  function shop10Panel() {
    var pk = V.packages(), bf = V.buffs(), ai = V.ai(), off = V.offline();
    var html = head('💠', S('옥패 5종 패키지 · 경험치 버프 · AI', 'Jade Packages · EXP Buffs · AI'),
      S('웹은 테스트 상점입니다 (실제 청구 없음). 로블록스에서는 개발자 상품 ID 로 연결됩니다.',
        'This is the test shop on web (no charge). In Roblox it maps to developer product IDs.'));
    html += '<div class="v10grid2">';
    for (var i = 0; i < pk.length; i++) {
      var p = pk[i];
      html += '<div class="v10card' + (p.best ? ' on' : '') + '"><div class="hd"><span class="big">' + p.ic + ' ' + nm({ ko: p.ko, en: p.en }) + '</span></div>' +
        '<div class="v10sub">' + S('보너스 +', 'Bonus +') + p.bonus + S(' · 합계 ', ' · total ') + p.total + '</div>' +
        '<div class="v10sub">₩' + num(p.krw) + (p.best ? ' · ' + S('가장 인기', 'BEST') : '') + '</div>' +
        '<div class="v10row">' + act('buyjade', [p.id], '테스트 구매', 'Test buy', 'gem') + '</div></div>';
    }
    html += '</div>';
    /* 경험치 버프 */
    html += '<p class="sub" style="margin-top:6px"><b>🔥 ' + S('경험치 버프 · 중첩', 'EXP buffs · stackable') + '</b> · ' +
      S('현재 +' + bf.total + '% / 최대 +' + bf.cap + '%', 'now +' + bf.total + '% / max +' + bf.cap + '%') + '</p>';
    html += '<div class="v10card"><div class="v10stat"><span>🎴 ' + S('카드', 'Card') + ' ' + (bf.card.on ? '+' + 20 + '% · ' + bf.card.leftLabel : S('없음', 'none')) + '</span>' +
      '<span>🔥 ' + S('열혈권', 'Hot-blood') + ' ' + (bf.hot.on ? '+30% · ' + bf.hot.leftLabel : S('없음', 'none')) + '</span>' +
      '<span>' + S('합계 +', 'Total +') + bf.total + '%</span></div></div>';
    for (var b = 0; b < bf.list.length; b++) {
      var it = bf.list[b];
      html += '<div class="v10card' + (it.active ? ' on' : '') + '"><div class="hd"><span class="ttl">' + it.ic + ' ' + nm({ ko: it.ko, en: it.en }) + '</span>' +
        '<span class="v10stat" style="margin-left:auto"><span>+' + it.pct + '% XP</span>' +
        (it.active ? '<span>' + it.leftLabel + '</span>' : '') + '</span></div>' +
        '<div class="v10row">' + act('buybuff', [it.id], '💠' + it.jade + ' ' + S('구매', 'Buy'), 'Buy', it.active ? 'alt' : '') + '</div></div>';
    }
    /* AI */
    html += '<p class="sub" style="margin-top:6px"><b>🤖 ' + S('AI 자동사냥 · 무한패스', 'AI auto-hunt & infinite pass') + '</b></p>';
    for (var k = 0; k < D.AI_ITEMS.length; k++) {
      var a = D.AI_ITEMS[k], owned = !!V.state().own[a.id];
      html += '<div class="v10card' + (owned ? ' on' : '') + '"><div class="hd"><span class="ttl">' + a.ic + ' ' + nm(a.nm) + '</span>' +
        '<span class="v10stat" style="margin-left:auto">' + (owned ? '<span>' + S('보유', 'OWNED') + '</span>' : '<span>💠' + a.jade + '</span>') + '</span></div>' +
        '<div class="ds">' + nm(a.ds) + '</div>' +
        '<div class="v10row">' + (owned ? '<span class="v10stat"><span>' + S('활성', 'ACTIVE') + '</span></span>'
          : act('buyai', [a.id], '구매 · 💠' + a.jade, 'Buy · ' + a.jade + ' jade', 'gem')) +
        (a.id === 'aihunt' && owned ? act('aihunt', [!ai.autoHunt], ai.autoHunt ? '자동사냥 끄기' : '자동사냥 켜기', ai.autoHunt ? 'Turn auto-hunt off' : 'Turn auto-hunt on', 'alt') : '') +
        '</div></div>';
    }
    html += '<div class="v10card"><div class="hd"><span class="ttl">🌙 ' + S('오프라인 사냥', 'Offline hunting') + '</span>' +
      '<span class="v10stat" style="margin-left:auto"><span>' + (ai.pass ? S('패스 보유', 'Pass owned') : S('패스 없음', 'No pass')) + '</span></span></div>' +
      '<div class="ds">' + (off.ok
        ? S(off.hours + '시간치 보상이 쌓였습니다 · XP ' + num(off.xp) + ' · 🪙' + num(off.gold), off.hours + 'h banked · XP ' + num(off.xp) + ' · ' + num(off.gold) + 'g')
        : S('무한패스권이 있으면 접속을 꺼도 최대 12시간 사냥 보상이 쌓입니다.', 'With the infinite pass, up to 12h of hunting banks while you are away.')) + '</div>' +
      '<div class="v10row">' + (off.ok ? act('offline', [], '오프라인 보상 받기', 'Collect offline rewards', 'gem') : '') + '</div></div>';
    return html;
  }

  /* ------------------------------------------------------------- 패널 라우터 */
  function panel(tab) {
    if (!V) return '';
    ensureCss();
    var body;
    if (tab === 'jobs') body = jobsPanel();
    else if (tab === 'skills') body = skillsPanel();
    else if (tab === 'zones') body = zonesPanel();
    else if (tab === 'strong') body = strongPanel();
    else if (tab === 'pets') body = petsPanel();
    else if (tab === 'attend') body = attendPanel();
    else if (tab === 'quest') body = questPanel();
    else if (tab === 'pass') body = passPanel();
    else if (tab === 'shop10') body = shop10Panel();
    else body = jobsPanel();
    /* 제목 바로 아래에 V10 탭 줄을 끼워 넣는다 (로비 탭으로 돌아가는 칩 포함 준비는 tabBar 쪽) */
    var row = '<div class="stabs">' + tabBar(tab) + '</div>';
    var idx = body.indexOf('</h3>');
    if (idx >= 0) return body.slice(0, idx + 5) + row + body.slice(idx + 5);
    return row + body;
  }
  function isTab(t) { return TABS.indexOf(t) >= 0; }

  /* ------------------------------------------------------------- 오프라인 모달 */
  function offlineModal() {
    var off = V.offline();
    if (!off.ok) return null;
    ensureCss();
    var html = '<h3>🌙 ' + S('오프라인 사냥 보상', 'Offline Hunting Rewards') + '</h3>' +
      '<div class="v10off"><div class="big">' + off.hours + S('시간', 'h') + '</div>' +
      '<p class="sub">' + S('AI 무한패스권이 ' + nm({ ko: off.zone, en: off.zoneEn }) + '에서 사냥했습니다',
        'Your AI pass hunted in ' + off.zoneEn) + '</p>' +
      '<div class="row"><span>✨ EXP</span><b>+' + num(off.xp) + '</b></div>' +
      '<div class="row"><span>🪙 ' + S('금전', 'Gold') + '</span><b>+' + num(off.gold) + '</b></div>' +
      '<div class="row"><span>💎 ' + S('보석', 'Gems') + '</span><b>+' + off.gems + '</b></div>' +
      '<div class="v10row" style="justify-content:center;margin-top:10px">' +
      act('offline', [], '모두 받기', 'Collect all', 'gem') +
      act('offclose', [], '나중에', 'Later', 'alt') + '</div></div>';
    B.openModal(html);
    return off;
  }

  /* ------------------------------------------------------------- 직업 선택 모달 */
  function jobPickModal() {
    ensureCss();
    var list = V.jobs(), cur = V.state().job;
    var html = '<h3>🥋 ' + S('직업을 고르세요', 'Choose your job') + '</h3>' +
      '<p class="sub">' + S('5직업 · 언제든 바꿀 수 있습니다. 지금 고른 직업의 무기와 스킬 트리가 열립니다.',
        'Five jobs · switch any time. Your pick sets your weapon and skill tree.') + '</p><div class="v10job">';
    for (var i = 0; i < list.length; i++) {
      var j = list[i];
      var jart = (typeof jobArt === 'function') ? jobArt(j.id) : '';
      html += '<div class="v10card' + (j.id === cur ? ' on' : '') + (jart ? ' jobart' : '') + '"' +
        (jart ? ' style="--art:url(' + jart + ')"' : '') +
        ' data-a="v10" data-v="jobpick|' + j.id + '">' +
        (jart ? '<span class="v10jobArt"></span>' : '') +
        '<div class="hd"><span style="font-size:18px">' + j.ic + '</span><span class="ttl" style="color:' + j.col + '">' +
        nm({ ko: j.ko, en: j.en }) + '</span><span class="v10stat" style="margin-left:auto"><span>' + S(j.tags.ko, j.tags.en) + '</span></span></div>' +
        '<div class="ds">' + S(j.dko, j.den) + '</div></div>';
    }
    html += '</div>';
    B.openModal(html);
    return html;
  }

  /* ------------------------------------------------------------------ HUD */
  function buildHud() {
    if (document.getElementById('v10hud')) return;
    ensureCss();
    var d = document.createElement('div');
    d.id = 'v10hud';
    d.innerHTML = '<div class="v10chip" data-a="shoptab" data-v="jobs">' +
      '<span class="ic" id="v10jobIc">⚔️</span><div style="flex:1;min-width:0">' +
      '<div id="v10jobName"><b>Lv.1</b></div>' +
      '<span class="v10xp"><i id="v10xpFill" style="width:0%"></i></span>' +
      '<div class="v10zone" id="v10zone"></div></div></div>' +
      '<div class="v10badges" id="v10badges"></div>';
    document.body.appendChild(d);
    hudSync();
  }
  function hudSync() {
    if (!V || !document.getElementById('v10hud')) return null;
    var h = V.hud();
    var ic = document.getElementById('v10jobIc');
    var nmEl = document.getElementById('v10jobName');
    var lv = document.getElementById('v10lv');
    var fill = document.getElementById('v10xpFill');
    var zone = document.getElementById('v10zone');
    var badge = document.getElementById('v10badges');
    if (ic) ic.textContent = h.ic;
    if (nmEl) nmEl.innerHTML = '<b style="color:' + h.col + '">' + (S(h.ko, h.en)) + '</b> <span id="v10lv" style="color:#9fb4d6">Lv.' + h.lv + '</span>';
    if (fill) fill.style.width = h.xpPct + '%';
    if (zone) zone.textContent = S(h.zoneKo, h.zoneEn) + ' · ' + h.xpPct + '%';
    if (badge) {
      var b = '';
      if (h.buffPct > 0) b += '<span class="v10bdg ' + (h.buffPct >= 50 ? 'hot' : '') + '">🔥 +' + h.buffPct + '% XP</span>';
      if (h.autoHunt) b += '<span class="v10bdg ai">🤖 ' + S('AI 사냥', 'AI') + '</span>';
      if (h.sp > 0) b += '<span class="v10bdg">✨ SP ' + h.sp + '</span>';
      badge.innerHTML = b;
    }
    return h;
  }

  /* --------------------------------------------------------------- 액션 처리 */
  function action(a, v) {
    if (a !== 'v10') return false;
    var parts = String(v || '').split('|');
    var cmd = parts[0], p1 = parts[1], p2 = parts[2];
    var r = null, msgKo = '', msgEn = '', cls = 'gold';
    if (cmd === 'job') {
      r = V.setJob(p1);
      if (!r.ok) { msgKo = '직업을 바꿀 수 없습니다'; msgEn = 'Cannot switch job'; cls = 'red'; }
    } else if (cmd === 'jobpick') {
      r = V.setJob(p1);
      if (r.ok) {
        B.closeModal();
        msgKo = '직업 확정 · ' + (r.ko || '');
        msgEn = 'Job set · ' + (r.en || '');
      }
    } else if (cmd === 'learn') {
      r = V.learn(p1);
      if (!r.ok) {
        cls = 'red';
        if (r.reason === 'level') { msgKo = 'Lv.' + r.need + ' 부터 배울 수 있습니다'; msgEn = 'Unlocks at Lv.' + r.need; }
        else if (r.reason === 'sp') { msgKo = '스킬 포인트가 부족합니다'; msgEn = 'Not enough skill points'; }
        else { msgKo = '더 배울 수 없습니다'; msgEn = 'Cannot learn more'; }
      } else { msgKo = '스킬 Lv.' + r.lv + ' → ' + r.lv + '/' + r.max; msgEn = 'Skill Lv.' + r.lv + '/' + r.max; }
    } else if (cmd === 'skillreset') {
      r = V.resetSkills();
      if (!r.ok) { cls = 'red'; msgKo = '옥패 100이 필요합니다'; msgEn = 'Needs 100 jade'; }
      else { msgKo = '스킬 초기화 · SP +' + r.refund; msgEn = 'Skills reset · +' + r.refund + ' SP'; }
    } else if (cmd === 'zone') {
      r = V.setZone(p1);
      if (!r.ok) { cls = 'red'; msgKo = 'Lv.' + r.need + ' 부터 입장'; msgEn = 'Unlocks at Lv.' + r.need; }
      else { msgKo = '사냥터 이동 완료'; msgEn = 'Moved to the hunting ground'; }
    } else if (cmd === 'enh' || cmd === 'enhp') {
      r = V.enhance(p1, { protect: cmd === 'enhp' });
      if (!r.ok) {
        cls = 'red';
        if (r.reason === 'max') { msgKo = '이미 +50성입니다'; msgEn = 'Already +50 stars'; }
        else if (r.reason === 'gold') { msgKo = (r.need || 0) + '냥이 필요합니다'; msgEn = 'Need ' + (r.need || 0) + ' gold'; }
        else { msgKo = '강화할 수 없습니다'; msgEn = 'Cannot enhance'; }
      } else if (r.success) {
        msgKo = '⭐ 강화 성공! +' + r.stars + '성'; msgEn = '⭐ Success! +' + r.stars + ' stars';
        B.banner && B.banner('+' + r.stars + '★', S0('강화 성공', 'ENHANCE SUCCESS'), 'jackpot', 1.8);
        B.flash && B.flash(r.tier);
      } else {
        msgKo = '아쉽게 실패 · 별은 그대로 +' + r.stars + '성'; msgEn = 'Failed · stars kept at +' + r.stars; cls = 'red';
      }
    } else if (cmd === 'socketmenu') {
      return socketMenu(p1, parseInt(p2, 10) || 0), true;
    } else if (cmd === 'socket') {
      r = V.socketGem(p1, p2, parseInt(parts[3], 10) || 1);
      if (!r.ok) { cls = 'red'; msgKo = '장착할 수 없습니다'; msgEn = 'Cannot socket'; }
      else { msgKo = '보석 장착'; msgEn = 'Gem socketed'; }
    } else if (cmd === 'unsocket') {
      r = V.unsocket(p1, parseInt(p2, 10) || 0);
      if (r.ok) { msgKo = '보석 회수'; msgEn = 'Gem removed'; }
    } else if (cmd === 'synth') {
      r = V.synthGem(p1, parseInt(p2, 10) || 1);
      if (!r.ok) { cls = 'red'; msgKo = '같은 등급 3개가 필요합니다'; msgEn = 'Need 3 of the same grade'; }
      else { msgKo = '합성 성공 · ' + r.to + '등급'; msgEn = 'Fused into grade ' + r.to; }
    } else if (cmd === 'pet') {
      r = V.setPet(p1);
      if (!r.ok) { cls = 'red'; msgKo = 'Lv.' + r.need + ' 부터'; msgEn = 'Unlocks at Lv.' + r.need; }
      else { msgKo = '사방신 선택'; msgEn = 'Pet selected'; }
    } else if (cmd === 'petup') {
      r = V.upgradePet(p1);
      if (!r.ok) {
        cls = 'red';
        msgKo = r.reason === 'max' ? '최대 레벨' : (r.reason === 'jade' ? '옥패가 부족합니다' : '금전이 부족합니다');
        msgEn = r.reason === 'max' ? 'Max level' : (r.reason === 'jade' ? 'Not enough jade' : 'Not enough gold');
      } else { msgKo = '펫 Lv.' + r.lv + ' 강화!'; msgEn = 'Pet Lv.' + r.lv; }
    } else if (cmd === 'capeup') {
      r = V.upgradeCape();
      if (!r.ok) { cls = 'red'; msgKo = '강화할 수 없습니다'; msgEn = 'Cannot upgrade'; }
      else { msgKo = '망토 Lv.' + r.lv + '!'; msgEn = 'Cape Lv.' + r.lv; }
    } else if (cmd === 'attend') {
      r = V.claimAttendance();
      if (!r.ok) { cls = 'red'; msgKo = '오늘은 이미 받았습니다'; msgEn = 'Already claimed today'; }
      else {
        msgKo = r.day + '일차 보상 획득'; msgEn = 'Day ' + r.day + ' reward claimed';
        if (r.milestone) B.banner && B.banner(S0('출석 마일스톤', 'ATTENDANCE MILESTONE'), S0(r.day + '일차 보상!', 'Day ' + r.day + ' reward!'), 'rank', 2.4);
      }
    } else if (cmd === 'qclaim') {
      r = V.claimQuest(p1);
      if (!r.ok) { cls = 'red'; msgKo = '아직 완료되지 않았습니다'; msgEn = 'Not complete yet'; }
      else { msgKo = '퀘스트 보상 🪙' + r.gold + ' · 💠' + r.jade; msgEn = 'Quest reward'; }
    } else if (cmd === 'passclaim') {
      r = V.claimPass(parseInt(p1, 10));
      if (!r.ok) { cls = 'red'; msgKo = '받을 수 없습니다'; msgEn = 'Cannot claim'; }
      else { msgKo = 'Lv.' + r.lv + ' 패스 보상!'; msgEn = 'Lv.' + r.lv + ' pass reward!'; }
    } else if (cmd === 'buyjade') {
      r = V.buyPackage(p1);
      if (!r.ok) { cls = 'red'; msgKo = '구매 실패'; msgEn = 'Purchase failed'; }
      else { msgKo = '💠 +' + r.added + ' 옥패 (테스트)'; msgEn = '+' + r.added + ' jade (test)'; }
    } else if (cmd === 'buybuff') {
      r = V.buyBuff(p1);
      if (!r.ok) { cls = 'red'; msgKo = '옥패가 부족합니다 (' + (r.need || 0) + ')'; msgEn = 'Not enough jade'; }
      else { msgKo = '경험치 버프 +' + r.total + '%'; msgEn = 'EXP buff +' + r.total + '%'; }
    } else if (cmd === 'buyai') {
      r = V.buyAi(p1);
      if (!r.ok) { cls = 'red'; msgKo = '옥패가 부족합니다 (' + (r.need || 0) + ')'; msgEn = 'Not enough jade'; }
      else { msgKo = 'AI 이용권 활성화'; msgEn = 'AI license activated'; }
    } else if (cmd === 'aihunt') {
      r = V.autoHunt(p1 === 'true');
      if (r.ok === false) { cls = 'red'; msgKo = 'AI 자동사냥권이 필요합니다'; msgEn = 'AI auto-hunt license required'; }
      else { msgKo = r.on ? 'AI 자동사냥 켜짐' : 'AI 자동사냥 꺼짐'; msgEn = r.on ? 'AI auto-hunt on' : 'AI auto-hunt off'; }
    } else if (cmd === 'offline') {
      r = V.collectOffline();
      if (!r.ok) { cls = 'red'; msgKo = '받을 보상이 없습니다'; msgEn = 'Nothing to collect'; }
      else {
        msgKo = '오프라인 보상 · XP ' + num(r.xp) + ' · 🪙' + num(r.gold);
        msgEn = 'Offline rewards collected';
        B.banner && B.banner(S0('오프라인 사냥 완료', 'OFFLINE HUNT COMPLETE'), S0('XP +' + num(r.xp) + ' · 🪙 +' + num(r.gold), 'XP +' + num(r.xp) + ' · +' + num(r.gold) + 'g'), 'jackpot', 2.6);
        B.closeModal();
      }
    } else if (cmd === 'offclose') {
      B.closeModal();
    }
    if (msgKo) B.toast(S0(msgKo, msgEn), cls);
    hudSync();
    B.refresh && B.refresh();
    return true;
  }
  /* 액션 메시지: 한국어/영어 한 쌍을 미리 만들어 두기 위한 도우미 */
  var _ko = '', _en = '';
  function S0(ko, en) { return S(ko, en); }

  /* ---------------------------------------------------------------- 초기화 */
  function init(core, bridge) {
    V = core || root.PalaceV10;
    if (bridge) for (var k in bridge) if (bridge[k] !== undefined) B[k] = bridge[k];
    ensureCss();
    buildHud();
    return { tabs: TABS.slice(), built: !!document.getElementById('v10hud') };
  }

  root.PalaceV10UI = {
    init: init, panel: panel, isTab: isTab, tabBar: tabBar, action: action,
    hud: buildHud, hudSync: hudSync,
    offlineModal: offlineModal, jobPickModal: jobPickModal, socketMenu: socketMenu,
    TABS: TABS, version: function () { return D.VERSION; }
  };
})(typeof window !== 'undefined' ? window : this);

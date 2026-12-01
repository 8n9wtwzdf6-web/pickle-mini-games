/* =========================================================================
   궁궐 디펜스 V11 — 화면
   이벤트 던전 · 문파(문파전·문파 상점) · 개인 상점(노점) · Lv.10 단위 장비 · 차수 강화
   -------------------------------------------------------------------------
   패널은 HTML 문자열을 돌려주고, 버튼은 data-a="v11" data-v="명령|인자" 로
   index.html 의 handleAction → PalaceV11UI.action 으로 돌아온다.
   ========================================================================= */
(function (root) {
  'use strict';

  var D = root.PALACE_V11_DATA;
  var V = null;
  var B = {
    openModal: function () {}, closeModal: function () {}, refresh: function () {},
    toast: function () {}, banner: function () {}, enterDungeon: function () { return null; }
  };
  var TABS = ['dungeon', 'guild', 'stall', 'tier', 'chasu'];
  var TAB_NAMES = {
    dungeon: { ko: '이벤트 던전', en: 'Dungeons' },
    guild: { ko: '문파', en: 'Sect' },
    stall: { ko: '개인 상점', en: 'Stall' },
    tier: { ko: 'Lv.10 장비', en: 'Tier Gear' },
    chasu: { ko: '차수 강화', en: 'Awakening' }
  };

  function S(ko, en) { return (root.PALACE_LANG === 'en') ? en : ko; }
  function num(n) { return String(Math.round(n || 0)).replace(/\B(?=(\d{3})+(?!\d))/g, ','); }
  function nm(o) { return o ? S(o.ko, o.en) : ''; }
  function pct(n) { return (Math.round(n * 10) / 10) + '%'; }

  /* ------------------------------------------------------------------ CSS */
  function ensureCss() {
    if (document.getElementById('v11css')) return;
    var st = document.createElement('style');
    st.id = 'v11css';
    st.textContent = [
      '.stab11{cursor:pointer;font-family:inherit;font-weight:800;-webkit-tap-highlight-color:transparent;',
      'border:1px solid rgba(120,170,255,.4);background:linear-gradient(180deg,rgba(26,34,60,.94),rgba(10,16,30,.94));',
      'color:#cfe2ff;font-size:8.5px;padding:5px 7px;border-radius:8px;flex:0 0 auto;white-space:nowrap}',
      '.stab11.on{background:linear-gradient(180deg,#12294a,#0a1526);border-color:#5ac8ff;color:#bff0ff;box-shadow:0 0 10px rgba(80,190,255,.4)}',
      /* 이벤트 던전 3카드 */
      '.v11dg{display:grid;grid-template-columns:1fr;gap:9px}',
      '.v11dg .dg{position:relative;border-radius:14px;padding:0;overflow:hidden;color:#eef4ff;cursor:default;',
      'border:1px solid rgba(120,160,255,.3);background:#0a1020}',
      '.v11dg .dg .art{position:relative;height:96px;display:flex;align-items:center;justify-content:center;font-size:46px;',
      'letter-spacing:.02em;text-shadow:0 0 22px currentColor}',
      '.v11dg .dg .art i{position:absolute;inset:0;background:radial-gradient(ellipse at 50% 120%,rgba(120,190,255,.45),transparent 62%)}',
      '.v11dg .dg .art .spark{position:absolute;width:5px;height:5px;border-radius:50%;background:#fff;opacity:.7;',
      'box-shadow:0 0 10px 2px currentColor;animation:v11sp 3.2s linear infinite}',
      '@keyframes v11sp{0%{transform:translateY(16px) scale(.6);opacity:0}40%{opacity:.9}100%{transform:translateY(-40px) scale(1.1);opacity:0}}',
      '.v11dg .dg .tag{font-size:7.5px;letter-spacing:.16em;font-weight:900;color:#8fd8ff;text-align:center;margin-top:4px}',
      '.v11dg .dg .h{font-size:17px;font-weight:900;text-align:center;letter-spacing:.02em;margin:1px 0 3px}',
      '.v11dg .dg .body{padding:0 11px 11px}',
      '.v11dg .dg .d{font-size:9px;color:#a9bcdc;text-align:center;line-height:1.5;min-height:27px}',
      '.v11dg .dg .meta{display:flex;justify-content:center;gap:8px;font-size:8.5px;color:#cfe2ff;margin:4px 0 7px;flex-wrap:wrap}',
      '.v11dg .dg .meta b{color:#ffd670}',
      '.v11dg .dg .go{display:block;width:100%;padding:9px;border-radius:9px;font-size:11px;font-weight:900;',
      'border:1px solid rgba(255,210,120,.6);background:linear-gradient(180deg,#e8b93c,#a3760f);color:#1a1206;cursor:pointer}',
      '.v11dg .dg.blue .go{border-color:rgba(110,200,255,.65);background:linear-gradient(180deg,#3fa8ff,#155a92);color:#02121f}',
      '.v11dg .dg.red .go{border-color:rgba(255,130,100,.65);background:linear-gradient(180deg,#ff6a48,#8c2a12);color:#2a0a02}',
      '.v11dg .dg .cd{font-family:ui-monospace,monospace;font-size:22px;font-weight:900;letter-spacing:.06em;color:#ff8a6a;',
      'text-align:center;text-shadow:0 0 16px rgba(255,110,70,.6)}',
      '.v11dg .dg .cd.ready{color:#7dffc0;text-shadow:0 0 16px rgba(90,255,170,.6)}',
      /* 공용 */
      '.v11card{position:relative;border:1px solid rgba(120,160,255,.26);border-radius:12px;padding:9px 10px;',
      'background:linear-gradient(160deg,rgba(22,32,58,.95),rgba(9,14,26,.95));color:#e9eefb;margin-top:7px}',
      '.v11card.gold{border-color:rgba(255,205,110,.55);box-shadow:0 0 16px rgba(255,200,90,.22),inset 0 0 18px rgba(255,200,90,.07)}',
      '.v11hd{display:flex;align-items:center;gap:7px}',
      '.v11t{font-size:9px;color:#9fb4d6;line-height:1.5}',
      '.v11t b{color:#ffd670}',
      '.v11row{display:flex;gap:5px;align-items:center;flex-wrap:wrap;margin-top:6px}',
      '.v11btn{border:1px solid rgba(255,209,110,.5);background:linear-gradient(180deg,#3a2c12,#1d1508);color:#ffe6ab;',
      'font-size:9px;padding:5px 9px;border-radius:8px;cursor:pointer;font-weight:800}',
      '.v11btn.blue{border-color:rgba(110,190,255,.55);background:linear-gradient(180deg,#132a44,#0a1726);color:#bfe6ff}',
      '.v11btn.red{border-color:rgba(255,120,90,.55);background:linear-gradient(180deg,#3a1410,#1d0906);color:#ffc2b0}',
      '.v11btn.dim{opacity:.4;pointer-events:none}',
      '.v11bar{height:6px;border-radius:99px;background:rgba(6,10,20,.92);overflow:hidden;margin-top:6px}',
      '.v11bar i{display:block;height:100%;background:linear-gradient(90deg,#c98b2a,#ffd670)}',
      '.v11bar.blue i{background:linear-gradient(90deg,#2f7fd8,#7fdcff)}',
      '.v11stat{display:flex;gap:5px;flex-wrap:wrap;margin-top:5px}',
      '.v11stat span{font-size:8.5px;padding:2px 6px;border-radius:6px;background:rgba(90,140,255,.12);',
      'border:1px solid rgba(110,170,255,.24);color:#cfe2ff}',
      /* 문파 */
      '.v11crest{display:flex;flex-direction:column;align-items:center;gap:2px;padding:12px 8px;border-radius:14px;',
      'border:1px solid rgba(255,205,110,.35);background:radial-gradient(ellipse at 50% 0%,rgba(60,80,140,.55),rgba(8,12,24,.96))}',
      '.v11crest .c{font-size:44px;filter:drop-shadow(0 0 16px rgba(255,200,90,.5))}',
      '.v11crest .n{font-size:16px;font-weight:900;color:#ffe9b8;letter-spacing:.03em}',
      '.v11grid{display:grid;grid-template-columns:1fr 1fr;gap:6px}',
      '.v11item{border-radius:10px;padding:7px;border:1px solid rgba(120,160,255,.25);background:rgba(12,18,32,.94);text-align:center;color:#e9eefb}',
      '.v11item.rare{border-color:rgba(124,192,255,.5)}',
      '.v11item.epic{border-color:rgba(208,162,255,.55)}',
      '.v11item.legendary{border-color:rgba(255,214,106,.55)}',
      '.v11item.mythic{border-color:rgba(255,134,214,.6);box-shadow:0 0 12px rgba(255,134,214,.25)}',
      '.v11item .ic{font-size:20px;line-height:1.2}',
      '.v11item .nm{font-size:8.5px;font-weight:700;margin-top:1px;line-height:1.25}',
      '.v11item .pr{font-size:8.5px;color:#7dffc0;margin-top:2px;font-weight:800}',
      '.v11item .lb{font-size:7.5px;color:#9fb4d6}',
      '.v11rank{display:flex;gap:6px;align-items:center;font-size:9px;padding:4px 2px;border-bottom:1px dashed rgba(120,160,255,.16)}',
      '.v11rank b{color:#ffd670;width:16px;display:inline-block}',
      '.v11rank.mine{background:rgba(255,200,90,.1);border-radius:6px}',
      /* 차수 */
      '.v11chasu{display:grid;grid-template-columns:1fr 1fr 1fr;gap:6px;margin-top:6px}',
      '.v11chasu .sw{border-radius:10px;padding:8px 4px;text-align:center;border:1px solid currentColor;background:rgba(8,12,22,.9)}',
      '.v11chasu .sw .ring{width:26px;height:26px;border-radius:50%;margin:0 auto 4px;border:2px solid currentColor;',
      'box-shadow:0 0 14px currentColor,inset 0 0 10px currentColor;opacity:.9}',
      '.v11chasu .sw .l{font-size:9px;font-weight:900}',
      '.v11chasu .sw .s{font-size:7.5px;color:#c8d6ee}',
      '.v11gear{display:flex;gap:7px;align-items:center;border-radius:11px;padding:7px 8px;margin-top:6px;',
      'border:1px solid rgba(120,160,255,.24);background:rgba(12,18,32,.94)}',
      '.v11gear .ic{font-size:18px;filter:drop-shadow(0 0 8px currentColor)}',
      '.v11gear .cs{font-size:9px;font-weight:900;padding:2px 7px;border-radius:99px;border:1px solid currentColor}',
      /* 던전 진행 표시 */
      '.v11live{border-radius:12px;padding:9px;border:1px solid rgba(255,120,90,.5);background:linear-gradient(160deg,rgba(40,16,14,.95),rgba(10,8,10,.96));color:#ffd9cc}',
      '.v11live .big{font-size:22px;font-weight:900;color:#ff8a6a;text-align:center;font-family:ui-monospace,monospace}',
      '.v11loot{display:flex;gap:5px;flex-wrap:wrap;margin-top:5px}',
      '.v11loot span{font-size:8px;padding:3px 6px;border-radius:6px;background:rgba(20,30,50,.95);border:1px solid rgba(120,170,255,.3)}'
    ].join('\n');
    document.head.appendChild(st);
  }

  /* ------------------------------------------------------------- 공용 조각 */
  function tabBar(active) {
    ensureCss();
    var html = '';
    for (var i = 0; i < TABS.length; i++) {
      var id = TABS[i], t = TAB_NAMES[id];
      html += '<button class="stab11' + (active === id ? ' on' : '') + '" data-a="shoptab" data-v="' + id + '">' +
        S(t.ko, t.en) + '</button>';
    }
    return html;
  }
  function head(icon, title, sub) {
    return '<h3>' + icon + ' ' + title + '</h3><p class="sub">' + (sub || '') + '</p>';
  }
  function act(cmd, args, ko, en, cls) {
    var v = cmd + (args && args.length ? '|' + args.join('|') : '');
    return '<button class="v11btn' + (cls ? ' ' + cls : '') + '" data-a="v11" data-v="' + v + '">' + S(ko, en) + '</button>';
  }
  function rarityKey(it) { return it.rarity || 'common'; }

  /* ------------------------------------------------------- 1) 이벤트 던전 */
  function dungeonPanel() {
    var list = V.dungeons();
    var html = head('🌀', S('이벤트 던전', 'Event Dungeons'),
      S('경험치 던전 · 3분 무한 웨이브 · 필드 월드 보스 — 하루 한도가 정해져 있고, 로비에서 바로 입장합니다.',
        'EXP Dungeon · 3-Minute Rush · Field World Boss — each has a daily limit; enter right from the lobby.'));
    html += '<div class="v11dg">';
    for (var i = 0; i < list.length; i++) {
      var d = list[i];
      var cls = d.id === 'exp' ? 'blue' : d.id === 'rush' ? '' : 'red';
      html += '<div class="dg ' + cls + '" style="color:' + d.col + '">' +
        '<div class="art" style="background:radial-gradient(ellipse at 50% 120%,' + d.col + '55,rgba(6,10,20,.95) 62%)">' +
        '<i></i>' + d.ic +
        '<span class="spark" style="left:22%;top:52%;color:' + d.col + '"></span>' +
        '<span class="spark" style="left:74%;top:46%;color:' + d.col + ';animation-delay:1.1s"></span>' +
        '<span class="spark" style="left:52%;top:60%;color:' + d.col + ';animation-delay:2.1s"></span></div>' +
        '<div class="body"><div class="tag" style="color:' + d.col + '">' + S(d.tagKo, d.tagEn) + '</div>' +
        '<div class="h" style="color:' + d.col + '">' + nm({ ko: d.ko, en: d.en }) + '</div>' +
        '<div class="d">' + S(d.dko, d.den) + '</div>';
      if (d.id === 'boss') {
        html += '<div class="cd' + (d.ready ? ' ready' : '') + '">' + (d.ready ? S('입장 가능', 'READY') : d.countdown) + '</div>' +
          '<div class="meta"><span>' + S('처치 ', 'Felled ') + '<b>' + d.kills + '</b></span>' +
          '<span>' + S('리젠 ', 'Respawn ') + d.respawn + S('초', 's') + '</span></div>' +
          (d.ready ? '<button class="go" data-a="v11" data-v="dg|boss">' + S('입장', 'Enter') + '</button>'
            : '<button class="go" style="opacity:.45;pointer-events:none">' + S('대기 중', 'Cooldown') + '</button>');
      } else {
        html += '<div class="meta"><span>' + S('남은 입장 ', 'Entries ') + '<b>' + d.left + '/' + d.tickets + '</b></span>' +
          (d.id === 'exp' ? '<span>' + S('보너스 XP ', 'Bonus XP ') + '<b>' + num(d.bonus) + '</b></span>'
            : '<span>' + S('최고 점수 ', 'Best ') + '<b>' + num(d.best) + '</b></span>') + '</div>' +
          (d.left > 0 ? '<button class="go" data-a="v11" data-v="dg|' + d.id + '">' + S('입장', 'Enter') + '</button>'
            : '<button class="go" style="opacity:.45;pointer-events:none">' + S('오늘 입장 완료', 'Daily limit') + '</button>');
      }
      html += '<div class="v11t" style="text-align:center;margin-top:5px">' + S(d.howKo, d.howEn) + '</div></div></div>';
    }
    html += '</div>';
    /* 진행 중 안내 */
    var live = B.live ? B.live() : null;
    if (live) {
      html += '<div class="v11live"><div class="big">' + live.time + '</div>' +
        '<div class="v11t" style="text-align:center">' + S(live.ko, live.en) + '</div>' +
        '<div class="v11stat" style="justify-content:center"><span>' + S('처치 ', 'Kills ') + live.kills + '</span>' +
        '<span>' + S('점수 ', 'Score ') + num(live.score) + '</span></div></div>';
    }
    /* 최근 전리품 */
    var loot = V.lootLog();
    html += '<div class="v11card gold"><div class="v11hd"><b style="font-size:10px">🎁 ' + S('최근 전리품', 'Recent Loot') + '</b>' +
      '<span class="v11stat" style="margin:0 0 0 auto"><span>' + S('총 ', 'Total ') + (V.hud().loot || 0) + '</span></span></div>';
    if (!loot.length) html += '<div class="v11t">' + S('필드 몬스터를 처치하면 보석·Lv.10 장비가 빛나는 전리품으로 떨어집니다.',
      'Defeat field monsters and gems or tier gear drop as glowing loot.') + '</div>';
    else {
      html += '<div class="v11loot">';
      for (var l = 0; l < loot.length; l++) {
        html += '<span style="color:' + loot[l].col + '">' + loot[l].ic + ' ' + nm({ ko: loot[l].ko, en: loot[l].en }) + '</span>';
      }
      html += '</div>';
    }
    html += '</div>';
    return html;
  }

  /* ------------------------------------------------------------ 2) 문파 */
  function guildPanel() {
    var g = V.guildInfo(), html = '';
    html += head('🏯', S('문파', 'Sect (Guild)'),
      S('문파에 가입하거나 직접 세우세요. 공헌도로 문파 레벨을 올리고, 문파전에서 랭킹을 올려 문파 코인을 법니다.',
        'Join a sect or found your own. Contribution raises the sect level; guild war pays sect coins.'));
    if (!g.joined) {
      html += '<div class="v11card"><div class="v11hd"><b style="font-size:11px">🛡️ ' + S('문파 창설', 'Found a Sect') + '</b>' +
        '<span class="v11stat" style="margin:0 0 0 auto"><span>🪙 ' + num(g.createCost) + '</span></span></div>' +
        '<div class="v11t">' + S('나만의 문파를 세우면 문파전 랭킹에 바로 오릅니다. (게임 금전 소모 · 실제 결제 아님)',
          'Founding puts you straight on the war ranking. (In-game gold only, no real charge.)') + '</div>' +
        '<div class="v11row">' + act('gcreate', [], '문파 창설 · 🪙' + num(g.createCost), 'Found · ' + num(g.createCost) + 'g') + '</div></div>';
      var list = V.guildList();
      for (var i = 0; i < list.length; i++) {
        var it = list[i];
        html += '<div class="v11card"><div class="v11hd"><span style="font-size:20px">' + it.crest + '</span>' +
          '<div style="flex:1;min-width:0"><div style="font-size:12px;font-weight:800;color:' + it.col + '">' + it.ko + '</div>' +
          '<div class="v11t">' + S(it.dko, it.den) + '</div></div>' +
          '<div style="text-align:right"><div style="font-size:9px;color:#ffd670;font-weight:800">Lv.' + it.lv + '</div>' +
          '<div class="v11t">' + S('전력 ', 'Power ') + num(it.power) + '</div></div></div>' +
          '<div class="v11stat"><span>' + S('문파 인원 ', 'Members ') + it.members + '/' + it.cap + '</span>' +
          '<span>' + S('문파 랭킹 ', 'War rank ') + it.rating + '</span></div>' +
          '<div class="v11row">' + act('gjoin', [it.id], '가입', 'Join', 'blue') + '</div></div>';
      }
    } else {
      var lv = g.level;
      html += '<div class="v11crest"><div class="c">' + (g.created ? '🛡️' : (D.GUILD_BY_ID[g.id] ? D.GUILD_BY_ID[g.id].crest : '⭐')) + '</div>' +
        '<div class="n">' + g.name + '</div>' +
        '<div class="v11t">Lv.' + lv + ' · ' + S('문파 랭킹 ', 'War rank ') + g.rank + S('위', '') + '</div>' +
        '<div class="v11bar" style="width:78%"><i style="width:' + g.pct + '%"></i></div>' +
        '<div class="v11t">' + num(g.contrib) + ' / ' + num(g.nextNeed) + ' ' + S('공헌', 'contrib') + '</div></div>';
      html += '<div class="v11card"><div class="v11hd"><b style="font-size:10px">' + S('문파 정보', 'Sect Info') + '</b>' +
        '<span class="v11stat" style="margin:0 0 0 auto"><span>🪙 ' + S('문파 코인 ', 'Sect coins ') + num(g.coins) + '</span></span></div>' +
        '<div class="v11stat"><span>' + S('문파 인원 ', 'Members ') + g.members + '/' + g.cap + '</span>' +
        '<span>' + S('문파 전력 ', 'Power ') + num(g.power) + '</span>' +
        '<span>' + S('전적 ', 'Record ') + g.wins + S('승 ', 'W ') + g.losses + S('패', 'L') + '</span></div>' +
        '<div class="v11row">' + act('gcontrib', [1000], '공헌 🪙1,000', 'Contribute 1,000g', 'blue') +
        act('gcontrib', [10000], '🪙10,000', '10,000g', 'blue') +
        act('gcontrib', [100000], '🪙100,000', '100,000g', 'blue') +
        (g.created ? act('gleave', [], '문파 해체', 'Disband', 'red') : act('gleave', [], '탈퇴', 'Leave', 'red')) + '</div></div>';
      /* 문파전 */
      var war = g.war;
      html += '<div class="v11card gold"><div class="v11hd"><b style="font-size:11px">⚔️ ' + S('문파 PvP (문파전)', 'Sect PvP War') + '</b>' +
        '<span class="v11stat" style="margin:0 0 0 auto"><span>' + S('전쟁 시간 ', 'Window ') + war.label + '</span></span></div>' +
        '<div class="v11t">' + S('상대 문파와 5라운드 전투. 이기면 문파 코인 +320 · 옥패 +60, 지면 코인 +110 · 옥패 +20.',
          'Five rounds against a rival sect. Win: 320 coins + 60 jade. Lose: 110 coins + 20 jade.') + '</div>' +
        '<div class="v11row">' + (war.open ? act('gwar', [], '문파전 입장', 'Enter war', '') :
          '<button class="v11btn dim">' + S('전쟁 시간 아님', 'Outside war hours') + '</button>') +
        (war.open ? '' : act('gwar', ['now'], '연습 대전', 'Practice war', 'blue')) + '</div>';
      if (g.lastWar) html += '<div class="v11t">' + S('최근 ', 'Last: ') + (g.lastWar.win ? S('승리', 'Win') : S('패배', 'Loss')) + '</div>';
      html += '</div>';
      /* 문파 상점 */
      html += '<div class="v11card"><div class="v11hd"><b style="font-size:11px">🏪 ' + S('문파 상점', 'Sect Shop') + '</b>' +
        '<span class="v11stat" style="margin:0 0 0 auto"><span>🪙 ' + num(g.coins) + '</span></span></div>' +
        '<div class="v11t">' + S('문파 코인으로 희귀 보석 · 비급 · Lv.10 장비를 삽니다. (문파 Lv. 제한)', 'Spend sect coins on rare gems, scrolls and tier gear. (Sect level gates)') + '</div>';
      html += '<div class="v11grid">';
      for (var s = 0; s < g.shop.length; s++) {
        var it2 = g.shop[s];
        html += '<div class="v11item' + (it2.locked ? '' : ' epic') + '" style="' + (it2.locked ? 'opacity:.45' : '') + '">' +
          '<div class="ic" style="color:' + it2.col + '">' + it2.ic + '</div>' +
          '<div class="nm">' + nm({ ko: it2.ko, en: it2.en }) + '</div>' +
          '<div class="pr">🪙 ' + num(it2.coins) + '</div>' +
          '<div class="lb">' + (it2.locked ? S('문파 Lv.' + it2.needLv, 'Sect Lv.' + it2.needLv) : S('구매 가능', 'Available')) + '</div>' +
          '<div class="v11row" style="justify-content:center">' +
          (it2.locked ? '<button class="v11btn dim">🔒</button>' : act('gbuy', [it2.id], '구매', 'Buy', 'blue')) + '</div></div>';
      }
      html += '</div></div>';
      html += '<div class="v11row" style="justify-content:center">' + act('grank', [], '문파 랭킹 보기', 'Show war ranking', 'blue') + '</div>';
    }
    /* 랭킹 */
    var rk = V.guildRanking();
    html += '<div class="v11card"><div class="v11hd"><b style="font-size:10px">🏆 ' + S('문파 랭킹', 'Sect War Ranking') + '</b></div>';
    for (var r = 0; r < rk.length; r++) {
      html += '<div class="v11rank' + (rk[r].mine ? ' mine' : '') + '"><b>' + rk[r].rank + '</b><span>' + rk[r].crest + ' ' +
        (isEnName() ? rk[r].en : rk[r].ko) + '</span>' +
        '<span style="margin-left:auto;color:#9fb4d6">' + num(rk[r].rating) + '</span></div>';
    }
    html += '</div>';
    return html;
  }
  function isEnName() { return root.PALACE_LANG === 'en'; }

  /* --------------------------------------------------------- 3) 개인 상점 */
  function stallPanel() {
    var v = V.stallView();
    var html = head('🧺', S('개인 상점 · 노점', 'Personal Stall'),
      S('남는 장비·보석을 내 노점에 올리고, 이웃 노점의 물건을 삽니다. 팔리면 수수료 3%를 뺀 금전이 들어옵니다.',
        'List surplus gear and gems on your stall and shop the neighbours. Sold items pay out minus a 3% fee.'));
    /* 내 노점 */
    html += '<div class="v11card gold"><div class="v11hd"><b style="font-size:11px">🪧 ' + S('내 노점', 'My Stall') + '</b>' +
      '<span class="v11stat" style="margin:0 0 0 auto"><span>' + v.count + '/8</span><span>🪙 ' + num(v.total) + '</span></span></div>';
    if (!v.listings.length) {
      html += '<div class="v11t">' + S('아직 올린 물건이 없습니다. 아래 장비·보석에 가격을 붙여 노점에 올려 보세요.',
        'Nothing listed yet. Price a piece of gear or a gem below to put it on your stall.') + '</div>';
    } else {
      for (var i = 0; i < v.listings.length; i++) {
        var l = v.listings[i], ratio = l.price / Math.max(1, l.value);
        var chance = Math.max(3, Math.min(95, Math.round((0.92 - (ratio - 0.7) * 0.8) * 100)));
        html += '<div class="v11gear"><span class="ic" style="color:' + l.col + '">' + l.ic + '</span>' +
          '<div style="flex:1;min-width:0"><div style="font-size:9.5px;font-weight:700">' + nm({ ko: l.ko, en: l.en }) + '</div>' +
          '<div class="v11t">' + S('시세 ', 'Market ') + num(l.value) + ' · ' + S('판매율 ', 'Sell chance ') + chance + '%</div></div>' +
          '<div style="text-align:right"><div style="font-size:10px;color:#7dffc0;font-weight:800">🪙' + num(l.price) + '</div>' +
          '<div class="v11t">' + S('수수료 ', 'Fee ') + num(Math.round(l.price * 0.03)) + '</div></div>' +
          '<button class="v11btn red" data-a="v11" data-v="unlist|' + l.id + '">✕</button></div>';
      }
    }
    html += '<div class="v11row">' + act('serve', [], '손님 부르기', 'Call customers', 'blue') +
      act('sellmenu', [], '물건 올리기', 'List an item', '') + '</div>';
    if (v.sold.length) {
      html += '<div class="v11t" style="margin-top:6px">' + S('판매 기록', 'Sales log') + '</div>';
      for (var s = 0; s < v.sold.length; s++) {
        html += '<div class="v11t">🪙 ' + num(v.sold[s].net) + ' · ' + nm({ ko: v.sold[s].ko, en: v.sold[s].en }) + '</div>';
      }
    }
    html += '</div>';
    /* 이웃 노점 */
    html += '<div class="v11hd" style="margin-top:9px"><b style="font-size:10px">🏘️ ' + S('이웃 노점', 'Neighbour Stalls') + '</b>' +
      '<button class="v11btn blue" style="margin-left:auto" data-a="v11" data-v="refresh">' + S('새로고침', 'Refresh') + ' 💠' + v.refreshJade + '</button></div>';
    for (var r = 0; r < v.stalls.length; r++) {
      var st = v.stalls[r];
      html += '<div class="v11card"><div class="v11hd"><span style="font-size:15px">🧑‍🌾</span>' +
        '<b style="font-size:10px;color:' + st.col + '">' + nm({ ko: st.ko, en: st.en }) + '</b>' +
        '<span class="v11stat" style="margin:0 0 0 auto"><span>★ ' + st.rep + '</span></span></div>' +
        '<div class="v11grid" style="grid-template-columns:1fr 1fr">';
      for (var k = 0; k < st.items.length; k++) {
        var it = st.items[k];
        html += '<div class="v11item ' + (it.kind === 'gear' ? 'legendary' : 'epic') + '" style="' + (it.sold ? 'opacity:.35' : '') + '">' +
          '<div class="ic" style="color:' + it.col + '">' + it.ic + '</div>' +
          '<div class="nm">' + nm({ ko: it.ko, en: it.en }) + '</div>' +
          '<div class="pr">' + (it.cur === 'jade' ? '💠 ' : '🪙 ') + num(it.price) + '</div>' +
          (it.sold ? '<div class="lb">' + S('판매됨', 'Sold') + '</div>' : '<div class="v11row" style="justify-content:center">' +
            act('buy', [rivalIdAt(r), k], '구매', 'Buy', 'blue') + '</div>') + '</div>';
      }
      html += '</div></div>';
    }
    return html;
  }
  function rivalIdAt(i) { return D.STALL_RIVALS[i] ? D.STALL_RIVALS[i].id : ''; }

  /* 물건 올리기 — 보유 장비/보석에 가격 3단계 */
  function sellMenu() {
    ensureCss();
    var tiers = V.tiers(), html = '<h3>🧺 ' + S('노점에 올리기', 'List on your stall') + '</h3>' +
      '<p class="sub">' + S('가격이 낮을수록 빨리 팔립니다. 장착 중인 장비는 먼저 해제하세요.', 'Lower prices sell faster. Unequip gear before listing it.') + '</p>';
    var shown = 0;
    for (var i = tiers.length - 1; i >= 0 && shown < 6; i--) {
      for (var k = 0; k < tiers[i].items.length; k++) {
        var it = tiers[i].items[k];
        if (!it.owned || it.count < 1) continue;
        if (shown >= 6) break;
        shown++;
        var v0 = it.value;
        html += '<div class="v11card"><div class="v11hd"><span style="font-size:16px;color:#ffd670">' + it.ic + '</span>' +
          '<div style="flex:1;min-width:0"><div style="font-size:10px;font-weight:800">' + nm({ ko: it.ko, en: it.en }) + '</div>' +
          '<div class="v11t">Lv.' + it.lv + ' · ' + S('시세 ', 'Market ') + num(v0) + ' · x' + it.count + '</div></div></div>' +
          '<div class="v11row">' +
          act('list', ['gear', it.id, Math.round(v0 * 0.9)], S('싸게 🪙', 'Cheap ') + num(Math.round(v0 * 0.9)), 'Cheap', 'blue') +
          act('list', ['gear', it.id, Math.round(v0 * 1.15)], S('보통 🪙', 'Normal ') + num(Math.round(v0 * 1.15)), 'Normal', '') +
          act('list', ['gear', it.id, Math.round(v0 * 1.7)], S('비싸게 🪙', 'High ') + num(Math.round(v0 * 1.7)), 'High', 'red') +
          '</div></div>';
      }
    }
    if (!shown) html += '<div class="v11card"><div class="v11t">' + S('올릴 장비가 없습니다 — 필드 드랍·던전 보상으로 Lv.10 장비를 모으세요.', 'No gear to list — collect tier gear from field drops and dungeons.') + '</div></div>';
    /* 보석 */
    var gems = (root.PalaceV10 && root.PalaceV10.gems) ? root.PalaceV10.gems() : [];
    for (var g = 0; g < gems.length; g++) {
      for (var gr = 0; gr < gems[g].rows.length; gr++) {
        var row = gems[g].rows[gr];
        if (!row.n) continue;
        var ref = gems[g].id + ':' + row.grade;
        var gv = V.itemValue('gem', ref);
        html += '<div class="v11card"><div class="v11hd"><span style="font-size:15px;color:' + gems[g].col + '">' + gems[g].ic + '</span>' +
          '<div style="flex:1"><div style="font-size:10px;font-weight:800">' + nm({ ko: gems[g].ko, en: gems[g].en }) + ' G' + row.grade + '</div>' +
          '<div class="v11t">' + S('보유 ', 'Owned ') + row.n + ' · ' + S('시세 ', 'Market ') + num(gv) + '</div></div></div>' +
          '<div class="v11row">' + act('list', ['gem', ref, Math.round(gv * 1.1)], S('올리기 🪙', 'List ') + num(Math.round(gv * 1.1)), 'List', 'blue') + '</div></div>';
      }
    }
    html += '<div class="v11row">' + act('closem', [], '닫기', 'Close', 'blue') + '</div>';
    B.openModal(html);
    return html;
  }

  /* ---------------------------------------------------- 4) Lv.10 단위 장비 */
  function tierPanel() {
    var rows = V.tiers();
    var html = head('🗡️', S('Lv.10 단위 장비', 'Lv.10-Step Gear'),
      S('Lv.10~200, 10레벨마다 새 장비 단계가 열립니다. 무기·갑주·옥구슬 3종이며 필드 드랍·던전·문파 상점에서 나옵니다.',
        'A new gear tier opens every 10 levels from 10 to 200: weapon, armor and orb. Drops from fields, dungeons and the sect shop.'));
    html += '<div class="v11stat" style="justify-content:center"><span>' + S('보유 ', 'Owned ') + V.hud().loot +
      '</span><span>' + S('최고 단계 ', 'Top tier ') + (function () {
        var top = 0;
        for (var i = 0; i < rows.length; i++) for (var k = 0; k < rows[i].items.length; k++) if (rows[i].items[k].owned) top = rows[i].lv;
        return 'Lv.' + top;
      })() + '</span></div>';
    /* 보유한 단계를 먼저 (최신 순), 나머지는 높은 단계부터 */
    var order = [];
    for (var oi = 0; oi < rows.length; oi++) {
      var ownedRow = false;
      for (var oj = 0; oj < rows[oi].items.length; oj++) if (rows[oi].items[oj].owned) ownedRow = true;
      order.push({ row: rows[oi], owned: ownedRow });
    }
    order.sort(function (a, b) { return (b.owned ? 1 : 0) - (a.owned ? 1 : 0) || b.row.lv - a.row.lv; });
    for (var i = 0; i < order.length; i++) {
      var r = order[i].row;
      var rn = (D.RARITY_NM && D.RARITY_NM[r.rarity]) || { ko: r.rarity, en: r.rarity, col: '#c3cbdc' };
      html += '<div class="v11card" style="' + (r.unlocked ? '' : 'opacity:.62') + '">' +
        '<div class="v11hd"><b style="font-size:10px;color:#ffd670">Lv.' + r.lv + ' · ' + nm({ ko: r.ko, en: r.en }) + '</b>' +
        '<span class="v11stat" style="margin:0 0 0 auto"><span style="color:' + rn.col + ';border-color:' + rn.col + '55">' + nm({ ko: rn.ko, en: rn.en }) + '</span>' +
        (r.unlocked ? '' : '<span>🔒 Lv.' + r.lv + '</span>') + '</span></div>' +
        '<div class="v11grid" style="grid-template-columns:1fr 1fr 1fr">';
      for (var k = 0; k < r.items.length; k++) {
        var it = r.items[k];
        var stats = [];
        if (it.st.atk) stats.push('⚔️' + it.st.atk);
        if (it.st.rng) stats.push('🎯' + it.st.rng);
        if (it.st.spd) stats.push('💨' + it.st.spd);
        if (it.st.crit) stats.push('🍀' + it.st.crit);
        html += '<div class="v11item ' + it.rarity + '">' +
          '<div class="ic">' + it.ic + '</div>' +
          '<div class="nm">' + (function () {
            for (var kk = 0; kk < D.TIER_KINDS.length; kk++) if (D.TIER_KINDS[kk].id === it.kind) return nm(D.TIER_KINDS[kk].slotNm);
            return nm({ ko: it.ko, en: it.en });
          })() + '</div>' +
          '<div class="lb">' + stats.join(' ') + '</div>' +
          '<div class="pr">' + (it.owned ? '✔ x' + it.count : S('미보유', 'Not owned')) + '</div></div>';
      }
      html += '</div></div>';
    }
    return html;
  }

  /* ------------------------------------------------------- 5) 차수 강화 */
  function chasuPanel() {
    var list = V.chasuList();
    var top = V.topChasu();
    var html = head('🔥', S('1~3차 차수 강화', 'Tier 1-3 Awakening'),
      S('1차 파랑 → 2차 빨강 → 3차 보라. 차수를 올리면 전투 능력치가 오르고 3D 검광·잔상·오라 링·스킬 색이 함께 바뀝니다.',
        'Tier 1 azure, 2 crimson, 3 violet. Each step raises combat stats and recolours the 3D slash trail, afterimages, aura ring and skills.'));
    /* 색 미리보기 */
    html += '<div class="v11chasu">';
    for (var c = 1; c <= 3; c++) {
      var cd = D.CHASU[c];
      html += '<div class="sw" style="color:' + cd.col + '"><div class="ring"></div>' +
        '<div class="l">' + S(cd.nm.ko, cd.nm.en) + '</div>' +
        '<div class="s">' + S('공격 +' + cd.atkPct + '%', 'ATK +' + cd.atkPct + '%') + '</div>' +
        '<div class="s">' + S('치명 +' + cd.critAdd, 'CRIT +' + cd.critAdd) + '</div></div>';
    }
    html += '</div>';
    html += '<div class="v11card"><div class="v11hd"><b style="font-size:10px">' + S('현재 연출', 'Current VFX') + '</b>' +
      '<span class="cs" style="margin-left:auto;color:' + top.col + '">' + S(top.ko, top.en) + '</span></div>' +
      '<div class="v11stat"><span>' + S('차수 공격력 ', 'Chasu ATK ') + '+' + top.atkPct + '%</span>' +
      '<span>' + S('치명타 ', 'CRIT ') + '+' + top.critAdd + '</span>' +
      '<span>' + S('검광·오라 ', 'Trail/Aura ') + top.col + '</span></div>' +
      '<div class="v11t">' + S('장착한 장비 중 가장 높은 차수의 색으로 3D 검광·잔상·오라·스킬이 물듭니다.', 'Your highest equipped tier sets the colour of the 3D slash trail, afterimages, aura and skills.') + '</div></div>';
    if (!list.length) {
      html += '<div class="v11card"><div class="v11t">' + S('차수 강화할 장비가 없습니다 — Lv.10 장비를 먼저 획득하세요.', 'No gear to awaken — earn tier gear first.') + '</div></div>';
    }
    for (var i = 0; i < list.length; i++) {
      var g = list[i];
      html += '<div class="v11gear"><span class="ic" style="color:' + g.color + '">' + g.ic + '</span>' +
        '<div style="flex:1;min-width:0"><div style="font-size:9.5px;font-weight:800">' + g.name +
        (g.equipped ? ' <span style="color:#7dffc0;font-size:7.5px">' + S('장착', 'EQUIPPED') + '</span>' : '') + '</div>' +
        '<div class="v11t">+' + g.stars + S('성 · ', '★ · ') + S('공격 +' + g.atkPct + '%', 'ATK +' + g.atkPct + '%') + '</div>' +
        (g.next ? '<div class="v11t">' + S('다음 ', 'Next ') + S('공격 +' + g.next.atkPct + '%', 'ATK +' + g.next.atkPct + '%') +
          ' · +' + g.next.stars + S('성 필요', '★ required') + ' · 🪙' + num(g.next.gold) + ' 💠' + g.next.jade + '</div>'
          : '<div class="v11t">' + S('3차 최대', 'Tier 3 max') + '</div>') + '</div>' +
        '<span class="cs" style="color:' + g.color + '">' + (g.chasu ? g.chasu + S('차', 'T') : S('0차', 'Base')) + '</span>' +
        (g.next ? act('chasu', [g.id], '강화', 'Awaken', '') : '<button class="v11btn dim">MAX</button>') + '</div>';
    }
    return html;
  }

  /* ------------------------------------------------------------- 라우터 */
  function panel(tab) {
    if (!V) return '';
    ensureCss();
    var body;
    if (tab === 'dungeon') body = dungeonPanel();
    else if (tab === 'guild') body = guildPanel();
    else if (tab === 'stall') body = stallPanel();
    else if (tab === 'tier') body = tierPanel();
    else if (tab === 'chasu') body = chasuPanel();
    else body = dungeonPanel();
    var row = '<div class="stabs">' + tabBar(tab) + '</div>';
    var idx = body.indexOf('</h3>');
    if (idx >= 0) return body.slice(0, idx + 5) + row + body.slice(idx + 5);
    return row + body;
  }
  function isTab(t) { return TABS.indexOf(t) >= 0; }

  /* ------------------------------------------------------------- 액션 */
  function action(a, v) {
    if (a !== 'v11') return false;
    var p = String(v || '').split('|');
    var cmd = p[0], p1 = p[1], p2 = p[2];
    var r = null, ko = '', en = '', cls = 'gold';
    if (cmd === 'dg') {
      var res = B.enterDungeon ? B.enterDungeon(p1) : null;
      if (!res || res.ok === false) {
        cls = 'red';
        if (res && res.reason === 'tickets') { ko = '오늘 입장 횟수를 모두 썼습니다'; en = 'No entries left today'; }
        else if (res && res.reason === 'cooldown') { ko = '보스 리젠 대기 · ' + (res.leftLabel || ''); en = 'Boss respawning · ' + (res.leftLabel || ''); }
        else { ko = '입장할 수 없습니다'; en = 'Cannot enter'; }
      } else {
        ko = p1 === 'exp' ? '경험치 던전 입장!' : p1 === 'rush' ? '3분 무한 웨이브 시작!' : '필드 보스 강림!';
        en = p1 === 'exp' ? 'EXP dungeon entered' : p1 === 'rush' ? '3-minute rush started' : 'Field boss has arrived';
        B.closeModal();
      }
    } else if (cmd === 'gjoin') {
      r = V.guildJoin(p1);
      if (!r.ok) { cls = 'red'; ko = '가입할 수 없습니다'; en = 'Cannot join'; }
      else { ko = '문파 가입 · ' + (r.ko || ''); en = 'Joined the sect'; }
    } else if (cmd === 'gcreate') {
      r = V.guildCreate(B.promptName ? B.promptName() : '');
      if (!r.ok) {
        cls = 'red';
        ko = r.reason === 'gold' ? '금전이 부족합니다 (' + num(r.need) + ')' : '문파를 세울 수 없습니다';
        en = r.reason === 'gold' ? 'Not enough gold (' + num(r.need) + ')' : 'Cannot found a sect';
      } else { ko = '문파 창설 · ' + r.name; en = 'Sect founded · ' + r.name; }
    } else if (cmd === 'gleave') {
      r = V.guildLeave();
      if (r.ok) { ko = '문파를 떠났습니다'; en = 'Left the sect'; }
    } else if (cmd === 'gcontrib') {
      r = V.guildContribute(parseInt(p1, 10) || 0);
      if (!r.ok) { cls = 'red'; ko = '금전이 부족합니다'; en = 'Not enough gold'; }
      else { ko = '공헌 +' + r.contrib + ' · Lv.' + r.level; en = 'Contrib +' + r.contrib + ' · Lv.' + r.level; }
    } else if (cmd === 'gbuy') {
      r = V.guildBuy(p1);
      if (!r.ok) {
        cls = 'red';
        ko = r.reason === 'coins' ? '문파 코인이 부족합니다 (' + num(r.need) + ')' : r.reason === 'level' ? '문파 Lv.' + r.need + ' 필요' : '구매할 수 없습니다';
        en = r.reason === 'coins' ? 'Not enough sect coins' : r.reason === 'level' ? 'Sect Lv.' + r.need + ' needed' : 'Cannot buy';
      } else { ko = '문파 상점 구매 완료'; en = 'Purchased from the sect shop'; }
    } else if (cmd === 'gwar') {
      r = V.guildBattle(p1 === 'now' ? true : undefined);
      if (!r.ok) {
        cls = 'red';
        ko = r.reason === 'closed' ? '문파전 시간이 아닙니다 (' + (r.window || '') + ')' : '문파전을 할 수 없습니다';
        en = r.reason === 'closed' ? 'Outside guild war hours (' + (r.window || '') + ')' : 'Cannot start the war';
      } else {
        ko = r.win ? '문파전 승리! 코인 +' + r.coins : '문파전 패배 · 코인 +' + r.coins;
        en = r.win ? 'War won! +' + r.coins + ' coins' : 'War lost · +' + r.coins + ' coins';
        if (B.banner) B.banner(r.win ? S('문파전 승리', 'GUILD WAR WON') : S('문파전 패배', 'GUILD WAR LOST'),
          S('랭킹 ' + r.rank + '위 · 코인 +' + r.coins, 'Rank ' + r.rank + ' · +' + r.coins + ' coins'), r.win ? 'rank' : 'wave', 2.6);
      }
    } else if (cmd === 'grank') {
      ko = '문파 랭킹은 아래에 표시됩니다'; en = 'War ranking is shown below';
    } else if (cmd === 'serve') {
      r = V.stallServe(false);
      if (!r.sold.length) { cls = ''; ko = '오늘은 손님이 지나쳤습니다 · 가격을 낮춰 보세요'; en = 'No buyers yet — try a lower price'; }
      else { ko = '판매 ' + r.sold.length + '건 · 🪙 +' + num(r.gold); en = r.sold.length + ' sold · +' + num(r.gold) + 'g'; }
    } else if (cmd === 'sellmenu') {
      return sellMenu(), true;
    } else if (cmd === 'list') {
      r = V.stallList(p1, p2, parseInt(p[3], 10) || 0);
      if (!r.ok) {
        cls = 'red';
        ko = r.reason === 'equipped' ? '장착 중인 장비는 먼저 해제하세요' : r.reason === 'full' ? '노점이 가득 찼습니다' : r.reason === 'own' ? '보유하지 않은 물건입니다' : '올릴 수 없습니다';
        en = r.reason === 'equipped' ? 'Unequip this gear first' : r.reason === 'full' ? 'Your stall is full' : r.reason === 'own' ? 'You do not own it' : 'Cannot list';
      } else { ko = '노점에 올렸습니다 · 🪙' + num(r.listing.price); en = 'Listed · ' + num(r.listing.price) + 'g'; }
    } else if (cmd === 'unlist') {
      r = V.stallUnlist(parseInt(p1, 10) || 0);
      if (r.ok) { ko = '노점에서 내렸습니다'; en = 'Removed from stall'; }
    } else if (cmd === 'buy') {
      r = V.stallBuy(p1, parseInt(p2, 10) || 0);
      if (!r.ok) {
        cls = 'red';
        ko = r.reason === 'gold' ? '금전이 부족합니다' : r.reason === 'jade' ? '옥패가 부족합니다' : r.reason === 'sold' ? '이미 팔렸습니다' : '구매할 수 없습니다';
        en = r.reason === 'gold' ? 'Not enough gold' : r.reason === 'jade' ? 'Not enough jade' : r.reason === 'sold' ? 'Already sold' : 'Cannot buy';
      } else { ko = '구매 완료 · ' + r.ko; en = 'Purchased · ' + r.en; }
    } else if (cmd === 'refresh') {
      r = V.stallRefresh();
      if (!r.ok) { cls = 'red'; ko = '옥패가 부족합니다 (' + r.need + ')'; en = 'Not enough jade (' + r.need + ')'; }
      else { ko = '이웃 노점 새로고침 · 💠' + r.cost; en = 'Neighbour stalls refreshed'; }
    } else if (cmd === 'chasu') {
      r = V.chasuUp(p1);
      if (!r.ok) {
        cls = 'red';
        if (r.reason === 'stars') { ko = '+' + r.need + '성 강화가 먼저 필요합니다 (현재 +' + r.stars + ')'; en = 'Needs +' + r.need + '★ first (now +' + r.stars + ')'; }
        else if (r.reason === 'gold') { ko = '금전이 부족합니다 (' + num(r.need) + ')'; en = 'Not enough gold'; }
        else if (r.reason === 'jade') { ko = '옥패가 부족합니다 (' + r.need + ')'; en = 'Not enough jade'; }
        else if (r.reason === 'max') { ko = '이미 3차입니다'; en = 'Already tier 3'; }
        else { ko = '강화할 수 없습니다'; en = 'Cannot awaken'; }
      } else {
        ko = r.n + '차 강화! ' + S('검광·오라 색이 바뀝니다', 'trail and aura recoloured');
        en = 'Tier ' + r.n + ' awakened! Trail and aura recoloured';
        if (B.banner) B.banner(S(r.n + '차 강화', 'TIER ' + r.n + ' AWAKENED'),
          S('공격 +' + r.atkPct + '% · 색 ' + r.col, 'ATK +' + r.atkPct + '% · ' + r.col), 'jackpot', 2.4);
        if (B.flash) B.flash(r.n);
      }
    } else if (cmd === 'closem') {
      B.closeModal();
      return true;
    }
    if (ko) B.toast(S(ko, en), cls);
    if (B.refresh) B.refresh();
    return true;
  }

  function init(core, bridge) {
    V = core || root.PalaceV11;
    if (bridge) for (var k in bridge) if (bridge[k] !== undefined) B[k] = bridge[k];
    ensureCss();
    return { tabs: TABS.slice(), built: !!document.getElementById('v11css') };
  }

  root.PalaceV11UI = {
    init: init, panel: panel, isTab: isTab, tabBar: tabBar, action: action,
    sellMenu: sellMenu, TABS: TABS, version: function () { return D.VERSION; }
  };
})(typeof window !== 'undefined' ? window : this);

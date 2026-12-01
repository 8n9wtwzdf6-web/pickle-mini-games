/* =========================================================================
   궁궐 디펜스 V11 — 데이터 테이블 (이벤트 던전 · 문파 · 개인 상점 · Lv.10 장비 · 차수 강화)
   -------------------------------------------------------------------------
   · 이벤트 던전 3종 : 경험치 던전 · 3분 무한 웨이브 러시 · 시간 리젠 필드 월드 보스
   · 문파(길드)      : 창설/가입 · 문파 레벨/공헌도 · 문파 PvP · 문파 상점
   · 개인 상점(노점) : 내 노점 등록/판매 · 이웃 노점 구매
   · Lv.10 단위 장비 : Lv.10~200 20단계 × 3종(무기·갑주·옥구슬)
   · 차수 강화       : 1차 파랑 → 2차 빨강 → 3차 보라 (능력치 + 3D 잔상/오라/스킬 색)
   -------------------------------------------------------------------------
   수치·이름만 담는다 (로직 v11-core.js · 화면 v11-ui.js · 색/궤적 v11-fx.js).
   모든 이름은 { ko, en } 쌍 — EN 모드에 한글이 새지 않게 한다.
   ========================================================================= */
(function (root) {
  'use strict';

  var VERSION = '11.0';

  /* ------------------------------------------------------------ 이벤트 던전 */
  var DUNGEONS = {
    exp: {
      id: 'exp', ic: '🌀', col: '#5aa8ff',
      nm: { ko: '경험치 던전', en: 'EXP Dungeon' },
      tag: { ko: 'EXP DUNGEON', en: 'EXP DUNGEON' },
      ds: { ko: '대량의 경험치를 획득할 수 있는 던전!', en: 'Bank a huge amount of EXP in one run!' },
      how: { ko: '3웨이브 · 제한 시간 60초 · 하루 3회 입장', en: '3 waves · 60s limit · 3 entries a day' },
      tickets: 3, dur: 60, waves: 3, per: 6, xpMul: 6, goldMul: 2,
      bonus: { xp: 4200, gold: 6000, jade: 20, gem: { t: 'ruby', g: 2 } }
    },
    rush: {
      id: 'rush', ic: '⏱️', col: '#ffcf5e',
      nm: { ko: '3분 무한 웨이브', en: '3-Minute Endless Rush' },
      tag: { ko: 'ENDLESS RUSH', en: 'ENDLESS RUSH' },
      ds: { ko: '180초 동안 끝없이 몰려오는 웨이브를 버텨라!', en: 'Survive endless waves for 180 seconds!' },
      how: { ko: '180초 · 처치 수가 점수 · 하루 5회', en: '180 seconds · kills are score · 5 runs a day' },
      tickets: 5, dur: 180, xpMul: 3, goldMul: 1.6, interval: 0.9, pack: 3,
      bestGem: { t: 'diamond', g: 3 }
    },
    boss: {
      id: 'boss', ic: '🐲', col: '#ff6a4a',
      nm: { ko: '필드 월드 보스', en: 'Field World Boss' },
      tag: { ko: 'WORLD BOSS RAID', en: 'WORLD BOSS RAID' },
      ds: { ko: '강력한 월드 보스를 처치하고 희귀 보상을 획득하세요!', en: 'Fell the world boss and take rare rewards!' },
      how: { ko: '3분마다 필드에 리젠 · 알림 후 30초 내 도전', en: 'Respawns on the field every 3 min · 30s alert' },
      respawn: 180, warn: 30, hpMul: 26, expMul: 9,
      reward: { jade: 80, gold: 90000, gems: 4, gear: 1 }
    }
  };
  var DUNGEON_ORDER = ['exp', 'rush', 'boss'];

  /* ---------------------------------------------------- 필드 월드 보스 정의 */
  var FIELD_BOSSES = [
    { id: 'gwangya', ic: '👹', nm: { ko: '들판의 창귀', en: 'Field Warden' }, col: '#ff7a48', tier: 1 },
    { id: 'hwangryong', ic: '🐉', nm: { ko: '황룡 수호자', en: 'Gold Dragon Warden' }, col: '#ffd05e', tier: 2 },
    { id: 'mawang', ic: '👺', nm: { ko: '마계 대장군', en: 'Demon Warlord' }, col: '#c98bff', tier: 3 }
  ];

  /* -------------------------------------------------------------- 문파(길드) */
  var GUILD_LEVELS = [
    { lv: 1, need: 0 }, { lv: 2, need: 500 }, { lv: 3, need: 1500 }, { lv: 4, need: 3500 },
    { lv: 5, need: 7000 }, { lv: 6, need: 12000 }, { lv: 7, need: 20000 }, { lv: 8, need: 32000 },
    { lv: 9, need: 50000 }, { lv: 10, need: 75000 }, { lv: 11, need: 110000 }, { lv: 12, need: 160000 }
  ];
  var GUILD_CREATE_COST = 50000;      /* 금전(게임 머니) — 실제 결제 아님 */

  var GUILDS = [
    { id: 'cheonha', ko: '천하제일', en: 'Cheonha Jeil', crest: '🦁', col: '#ffd05e',
      power: 2345678, members: 48, cap: 50, contrib: 7850, rating: 1180,
      ds: { ko: '천하를 호령하는 명문 문파 · 문파전 최강', en: 'The storied sect that commands the realm' } },
    { id: 'baiho', ko: '백호무문', en: 'White Tiger Sect', crest: '🐯', col: '#dfeaff',
      power: 3120450, members: 50, cap: 50, contrib: 14200, rating: 1310,
      ds: { ko: '맹호의 기세 · 문파전 랭킹 1위', en: 'Tiger might · rank 1 in guild war' } },
    { id: 'cheongryong', ko: '청룡회', en: 'Azure Dragon Guild', crest: '🐉', col: '#4fd8ff',
      power: 1980220, members: 42, cap: 50, contrib: 6100, rating: 1040,
      ds: { ko: '청룡의 인맥 · 신규 가입 환영', en: 'Azure network · new members welcome' } }
  ];

  /* 문파 상점 — 문파 코인(문파전·공헌으로 획득)을 쓴다 */
  var GUILD_SHOP = [
    { id: 'g_ruby4', ic: '♦️', col: '#ff5a6e', coins: 900, kind: 'gem', gem: { t: 'ruby', g: 4 },
      nm: { ko: '루비 4등급', en: 'Ruby Grade 4' }, needLv: 3 },
    { id: 'g_sapp4', ic: '♦', col: '#5aa8ff', coins: 900, kind: 'gem', gem: { t: 'sapphire', g: 4 },
      nm: { ko: '사파이어 4등급', en: 'Sapphire Grade 4' }, needLv: 3 },
    { id: 'g_dia4', ic: '♦', col: '#d9e6ff', coins: 900, kind: 'gem', gem: { t: 'diamond', g: 4 },
      nm: { ko: '다이아 4등급', en: 'Diamond Grade 4' }, needLv: 3 },
    { id: 'g_scroll', ic: '📜', col: '#ffd670', coins: 500, kind: 'buff',
      nm: { ko: '문파 비급 · 경험치 카드', en: 'Sect Scroll · EXP Card' }, needLv: 1 },
    { id: 'g_gear60', ic: '⚔️', col: '#d0a2ff', coins: 1400, kind: 'gear', gear: 't60_weapon',
      nm: { ko: '금군의 검 (Lv.60)', en: 'Royal Guard Sword (Lv.60)' }, needLv: 5 },
    { id: 'g_gear100', ic: '🗡️', col: '#ffd66a', coins: 2600, kind: 'gear', gear: 't100_weapon',
      nm: { ko: '장수의 검 (Lv.100)', en: 'General Sword (Lv.100)' }, needLv: 8 },
    { id: 'g_jade', ic: '💠', col: '#7cc0ff', coins: 1200, kind: 'jade', jade: 120,
      nm: { ko: '옥패 120', en: 'Jade 120' }, needLv: 4 }
  ];

  /* 문파전(길드전) — 20:00~20:30 창구, 문파 전력 + 기세로 판정 */
  var GUILD_WAR = {
    openHour: 20, openMinute: 0, minutes: 30,
    reward: { win: { coins: 320, jade: 60 }, lose: { coins: 110, jade: 20 } },
    rounds: 5
  };

  /* --------------------------------------------------- Lv.10 단위 장비 20단계 */
  var TIER_ROOTS = [
    { lv: 10, ko: '무명', en: 'Nameless' },
    { lv: 20, ko: '의병', en: 'Militia' },
    { lv: 30, ko: '별초', en: 'Night Raid' },
    { lv: 40, ko: '정예', en: 'Elite' },
    { lv: 50, ko: '절도', en: 'Command' },
    { lv: 60, ko: '금군', en: 'Royal Guard' },
    { lv: 70, ko: '선봉', en: 'Vanguard' },
    { lv: 80, ko: '맹호', en: 'Fierce Tiger' },
    { lv: 90, ko: '백전', en: 'Veteran' },
    { lv: 100, ko: '장수', en: 'General' },
    { lv: 110, ko: '설원', en: 'Snowfield' },
    { lv: 120, ko: '용문', en: 'Dragon Gate' },
    { lv: 130, ko: '천검', en: 'Heaven Sword' },
    { lv: 140, ko: '귀신', en: 'Revenant' },
    { lv: 150, ko: '마계', en: 'Demon Realm' },
    { lv: 160, ko: '뇌제', en: 'Thunder Lord' },
    { lv: 170, ko: '성왕', en: 'Holy King' },
    { lv: 180, ko: '천존', en: 'Heavenly Lord' },
    { lv: 190, ko: '신룡', en: 'Divine Dragon' },
    { lv: 200, ko: '천상', en: 'Celestial' }
  ];
  var TIER_KINDS = [
    { id: 'weapon', slot: 'weapon', ic: '⚔️', model: 'sword',
      nm: { ko: '검', en: 'Sword' }, slotNm: { ko: '무기', en: 'Weapon' } },
    { id: 'armor', slot: 'hat', ic: '🛡️', model: 'helm',
      nm: { ko: '갑주', en: 'Armor' }, slotNm: { ko: '방어구', en: 'Armor' } },
    { id: 'accessory', slot: 'aura', ic: '🔮', model: 'charm',
      nm: { ko: '옥구슬', en: 'Jade Orb' }, slotNm: { ko: '장신구', en: 'Accessory' } }
  ];

  var RARITY_NM = {
    common: { ko: '일반', en: 'Common', col: '#c3cbdc' },
    rare: { ko: '희귀', en: 'Rare', col: '#7cc0ff' },
    epic: { ko: '영웅', en: 'Epic', col: '#d0a2ff' },
    legendary: { ko: '전설', en: 'Legendary', col: '#ffd66a' },
    mythic: { ko: '신화', en: 'Mythic', col: '#ff86d6' }
  };

  function tierRarity(idx) {
    return idx < 5 ? 'rare' : idx < 11 ? 'epic' : idx < 17 ? 'legendary' : 'mythic';
  }
  function tierStats(kind, idx) {
    if (kind === 'weapon') return { atk: 12 + idx * 9, crit: idx >= 10 ? Math.round((idx - 9) * 0.8) : 0 };
    if (kind === 'armor') return { atk: 4 + idx * 4, rng: 2 + idx * 2 };
    return { crit: 4 + idx, spd: Math.round(4 + idx * 1.5) };
  }
  function tierValue(idx) { return 3000 + idx * 2600; }

  var TIERS = [];
  (function buildTiers() {
    for (var i = 0; i < TIER_ROOTS.length; i++) {
      var r = TIER_ROOTS[i];
      var row = { lv: r.lv, idx: i, ko: r.ko, en: r.en, rarity: tierRarity(i), items: [] };
      for (var k = 0; k < TIER_KINDS.length; k++) {
        var kind = TIER_KINDS[k];
        row.items.push({
          id: 't' + r.lv + '_' + kind.id,
          lv: r.lv, idx: i, kind: kind.id, slot: kind.slot, rarity: tierRarity(i),
          ic: kind.ic, model: kind.model, value: tierValue(i),
          st: tierStats(kind.id, i),
          nm: { ko: r.ko + '의 ' + kind.nm.ko, en: r.en + ' ' + kind.nm.en }
        });
      }
      TIERS.push(row);
    }
  })();
  var TIER_GEAR = [];
  var TIER_BY_ID = {};
  for (var ti = 0; ti < TIERS.length; ti++) {
    for (var tk = 0; tk < TIERS[ti].items.length; tk++) {
      TIER_GEAR.push(TIERS[ti].items[tk]);
      TIER_BY_ID[TIERS[ti].items[tk].id] = TIERS[ti].items[tk];
    }
  }

  /* ------------------------------------------------------------ 차수 강화 */
  /* 1차 파랑 → 2차 빨강 → 3차 보라 : 전투 능력치 + 3D 잔상/오라/스킬 색 */
  var CHASU = [
    { n: 0, col: '#9fb4d6', hex: 0x9fb4d6, nm: { ko: '미강화', en: 'Base' }, atkPct: 0, critAdd: 0, stars: 0, cost: null },
    { n: 1, col: '#3b82f6', hex: 0x3b82f6, nm: { ko: '1차 · 청람', en: 'Tier 1 · Azure' }, atkPct: 10, critAdd: 3, stars: 10,
      cost: { gold: 24000, jade: 60 } },
    { n: 2, col: '#ef4444', hex: 0xef4444, nm: { ko: '2차 · 적염', en: 'Tier 2 · Crimson' }, atkPct: 22, critAdd: 7, stars: 25,
      cost: { gold: 72000, jade: 150 } },
    { n: 3, col: '#a855f7', hex: 0xa855f7, nm: { ko: '3차 · 자휘', en: 'Tier 3 · Violet' }, atkPct: 38, critAdd: 12, stars: 40,
      cost: { gold: 180000, jade: 320 } }
  ];
  var CHASU_MAX = 3;

  /* ------------------------------------------------------------ 개인 상점 */
  /* 이웃 노점 — 다른 유저가 내놓은 물건 (웹에서는 서버 대신 미리 짠 진열) */
  var STALL_RIVALS = [
    { id: 'wang', ko: '장터 상인 왕씨', en: 'Merchant Wang', col: '#ffd05e', rep: 4.8,
      items: [
        { gear: 't120_weapon', price: 168000, cur: 'gold' },
        { gear: 't100_armor', price: 96000, cur: 'gold' },
        { gem: { t: 'ruby', g: 4 }, price: 120, cur: 'jade' },
        { gem: { t: 'diamond', g: 3 }, price: 26000, cur: 'gold' }
      ] },
    { id: 'seolhwa', ko: '설화 낭자', en: 'Lady Seolhwa', col: '#c8a2ff', rep: 4.6,
      items: [
        { gear: 't140_accessory', price: 210000, cur: 'gold' },
        { gear: 't90_weapon', price: 74000, cur: 'gold' },
        { gem: { t: 'sapphire', g: 5 }, price: 380, cur: 'jade' },
        { gem: { t: 'emerald', g: 4 }, price: 34000, cur: 'gold' }
      ] },
    { id: 'hobak', ko: '호박 장수', en: 'Pumpkin Peddler', col: '#8fe8a8', rep: 4.2,
      items: [
        { gear: 't60_armor', price: 26000, cur: 'gold' },
        { gear: 't80_accessory', price: 44000, cur: 'gold' },
        { gem: { t: 'ruby', g: 3 }, price: 18000, cur: 'gold' },
        { gem: { t: 'sapphire', g: 2 }, price: 60, cur: 'jade' }
      ] }
  ];
  var STALL_REFRESH_JADE = 50;
  var STALL_FEE_PCT = 3;            /* 판매 수수료 % */
  var GEM_VALUE = { ruby: [800, 2400, 6500, 16000, 40000], sapphire: [800, 2400, 6500, 16000, 40000],
    emerald: [800, 2400, 6500, 16000, 40000], diamond: [900, 2600, 7000, 17000, 42000] };

  /* ------------------------------------------------------------ 필드 드랍 */
  /* 몬스터를 잡으면 보석·Lv.10 단위 장비가 빛나는 전리품으로 떨어져 자동 획득 */
  var DROP = {
    gemChance: 0.12, gearChance: 0.045, gearChanceBoss: 0.55,
    gemGrades: [0.62, 0.26, 0.09, 0.025, 0.005],
    maxLoot: 26, pickupDelay: 0.75, pickupRange: 2.4
  };

  root.PALACE_V11_DATA = {
    VERSION: VERSION,
    DUNGEONS: DUNGEONS, DUNGEON_ORDER: DUNGEON_ORDER,
    FIELD_BOSSES: FIELD_BOSSES,
    GUILD_LEVELS: GUILD_LEVELS, GUILD_CREATE_COST: GUILD_CREATE_COST,
    GUILDS: GUILDS,
    GUILD_BY_ID: (function () { var m = {}; for (var i = 0; i < GUILDS.length; i++) m[GUILDS[i].id] = GUILDS[i]; return m; })(),
    GUILD_SHOP: GUILD_SHOP, GUILD_WAR: GUILD_WAR,
    TIERS: TIERS, TIER_GEAR: TIER_GEAR, TIER_BY_ID: TIER_BY_ID,
    TIER_KINDS: TIER_KINDS, TIER_ROOTS: TIER_ROOTS, RARITY_NM: RARITY_NM,
    tierRarity: tierRarity, tierStats: tierStats, tierValue: tierValue,
    CHASU: CHASU, CHASU_MAX: CHASU_MAX,
    STALL_RIVALS: STALL_RIVALS, STALL_REFRESH_JADE: STALL_REFRESH_JADE, STALL_FEE_PCT: STALL_FEE_PCT,
    GEM_VALUE: GEM_VALUE,
    DROP: DROP
  };
})(typeof window !== 'undefined' ? window : this);

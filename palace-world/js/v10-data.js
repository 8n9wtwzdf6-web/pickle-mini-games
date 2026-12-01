/* =========================================================================
   궁궐 디펜스 V10 — 데이터 테이블 (거상 RPG 확장)
   5직업 · Lv.1~200 · 테마 사냥터 5종 · 1~50성 강화 · 4색 보석 · 사방신 펫 ·
   30일 출석부 · 옥패 5종 패키지 · 경험치 버프(중첩) · AI 자동사냥/무한패스
   -------------------------------------------------------------------------
   이 파일은 수치와 이름만 담는다 (로직은 v10-core.js, 화면은 v10-ui.js).
   모든 이름은 { ko, en } 쌍으로 두어 EN 모드에서 한글이 새지 않게 한다.
   ========================================================================= */
(function (root) {
  'use strict';

  var VERSION = '10.0';
  var LEVEL_CAP = 200;

  /* ---------------------------------------------------------------- 직업 5종 */
  /* base : 배율 (무사=1.0 기준) · rng = 기본 사거리(미터) · wpn = 3D 무기 */
  var JOBS = [
    {
      id: 'warrior', ic: '⚔️', nm: { ko: '무사', en: 'Warrior' },
      ds: { ko: '정면 돌파 · 높은 체력과 안정적인 근접 화력', en: 'Front-line bruiser · high HP, steady melee damage' },
      col: '#ff7a5c', glow: 0xff6a45, base: { atk: 1.18, hp: 1.28, spd: 1.00, crit: 0.10, rng: 6.5 },
      wpn: { kind: 'sword', col: 0xdfe6f2, glow: 0xff8a5c },
      tags: { ko: '근접 · 탱커', en: 'Melee · Tank' }
    },
    {
      id: 'archer', ic: '🏹', nm: { ko: '신궁', en: 'Archer' },
      ds: { ko: '초장거리 저격 · 치명타와 사거리 특화', en: 'Long-range sniper · crit and reach' },
      col: '#7ce0a8', glow: 0x53ffa0, base: { atk: 1.02, hp: 0.90, spd: 1.10, crit: 0.16, rng: 22 },
      wpn: { kind: 'bow', col: 0xc9a06a, glow: 0x8bffc0 },
      tags: { ko: '원거리 · 치명', en: 'Ranged · Crit' }
    },
    {
      id: 'mage', ic: '🔮', nm: { ko: '도사', en: 'Mage' },
      ds: { ko: '광역 술법 · 마나가 많고 범위 피해에 강하다', en: 'Area spells · big mana pool and splash damage' },
      col: '#a98bff', glow: 0x9a6bff, base: { atk: 1.24, hp: 0.86, spd: 0.96, crit: 0.12, rng: 16 },
      wpn: { kind: 'staff', col: 0x8f7ad8, glow: 0xc9a6ff },
      tags: { ko: '광역 · 마법', en: 'AoE · Magic' }
    },
    {
      id: 'assassin', ic: '🗡️', nm: { ko: '암살자', en: 'Assassin' },
      ds: { ko: '초고속 연격 · 최고의 치명타 확률', en: 'Blazing combos · highest crit rate' },
      col: '#ff6ad5', glow: 0xff3fb0, base: { atk: 1.06, hp: 0.84, spd: 1.28, crit: 0.26, rng: 7 },
      wpn: { kind: 'dagger', col: 0xb9c4d8, glow: 0xff6ad5 },
      tags: { ko: '근접 · 폭딜', en: 'Melee · Burst' }
    },
    {
      id: 'lancer', ic: '🔱', nm: { ko: '창기병', en: 'Lancer' },
      ds: { ko: '긴 사거리 관통 · 기동과 방어의 균형', en: 'Long piercing reach · mobile and sturdy' },
      col: '#5cc8ff', glow: 0x3fa8ff, base: { atk: 1.12, hp: 1.16, spd: 1.06, crit: 0.09, rng: 12 },
      wpn: { kind: 'spear', col: 0xd8e0ee, glow: 0x6ad4ff },
      tags: { ko: '관통 · 균형', en: 'Pierce · Balanced' }
    }
  ];

  /* 직업별 스킬 트리 — 노드 8개 (액티브 4 · 패시브 4) */
  function n(id, row, col, kind, lv, max, ko, en, dko, den, eff) {
    return { id: id, row: row, col: col, kind: kind, lv: lv, max: max,
      nm: { ko: ko, en: en }, ds: { ko: dko, en: den }, eff: eff };
  }
  var SKILL_TREES = {
    warrior: [
      n('w_slash', 0, 1, 'active', 5, 5, '일격 필살', 'One Strike', '전방 3기를 강타 · 레벨당 피해 +18%', 'Strike 3 foes ahead · +18% damage per level', { kind: 'cleave', dmg: 180, targets: 3 }),
      n('w_iron', 1, 0, 'passive', 10, 5, '철갑', 'Iron Skin', '체력 +6% · 방어 +4% (레벨당)', 'HP +6% · DEF +4% per level', { hpPct: 6, defPct: 4 }),
      n('w_rage', 1, 2, 'passive', 20, 5, '분노', 'Rage', '공격력 +5% (레벨당)', 'ATK +5% per level', { atkPct: 5 }),
      n('w_whirl', 2, 1, 'active', 35, 5, '회전 베기', 'Whirlwind', '주변 8기를 베어냄 · 레벨당 피해 +20%', 'Cut 8 nearby foes · +20% damage per level', { kind: 'whirl', dmg: 220, targets: 8 }),
      n('w_guard', 3, 0, 'passive', 50, 5, '수호', 'Guardian', '치명타 피해 +10% (레벨당)', 'Crit damage +10% per level', { critDmg: 10 }),
      n('w_rush', 4, 1, 'active', 70, 5, '돌격', 'Charge', '전방을 뚫고 5기 강타 · 레벨당 피해 +22%', 'Charge through 5 foes · +22% damage per level', { kind: 'charge', dmg: 260, targets: 5 }),
      n('w_master', 5, 0, 'passive', 100, 5, '검성', 'Sword Saint', '공격·체력 +4% (레벨당)', 'ATK & HP +4% per level', { atkPct: 4, hpPct: 4 }),
      n('w_dragon', 5, 2, 'active', 140, 5, '용살', 'Dragon Slayer', '전장 전체 강타 · 레벨당 피해 +30%', 'Smash the whole field · +30% damage per level', { kind: 'storm', dmg: 320, targets: 12 })
    ],
    archer: [
      n('a_shot', 0, 1, 'active', 5, 5, '관통 사격', 'Piercing Shot', '일직선 4기 관통 · 레벨당 피해 +18%', 'Pierce 4 foes in a line · +18% per level', { kind: 'pierce', dmg: 170, targets: 4 }),
      n('a_eye', 1, 0, 'passive', 10, 5, '매의 눈', "Hawk's Eye", '치명타 +3% (레벨당)', 'Crit +3% per level', { critAdd: 3 }),
      n('a_step', 1, 2, 'passive', 20, 5, '경보', 'Light Step', '이동 속도 +4% · 사거리 +6% (레벨당)', 'Move +4% · Range +6% per level', { spdPct: 4, rngPct: 6 }),
      n('a_rain', 2, 1, 'active', 35, 5, '화살비', 'Arrow Rain', '지점 광역 6기 · 레벨당 피해 +20%', 'Rain on 6 foes · +20% damage per level', { kind: 'rain', dmg: 200, targets: 6 }),
      n('a_focus', 3, 0, 'passive', 50, 5, '집중', 'Focus', '공격력 +5% (레벨당)', 'ATK +5% per level', { atkPct: 5 }),
      n('a_snipe', 4, 1, 'active', 70, 5, '저격', 'Snipe', '가장 강한 적 처형 · 레벨당 피해 +26%', 'Execute the strongest foe · +26% per level', { kind: 'snipe', dmg: 300, targets: 1 }),
      n('a_master', 5, 0, 'passive', 100, 5, '신궁', 'Divine Bow', '사거리 +8% · 치명타 피해 +8% (레벨당)', 'Range +8% · crit dmg +8% per level', { rngPct: 8, critDmg: 8 }),
      n('a_storm', 5, 2, 'active', 140, 5, '폭풍 궁', 'Storm Bow', '전장에 화살 폭풍 · 레벨당 피해 +28%', 'Arrow storm on the field · +28% per level', { kind: 'storm', dmg: 300, targets: 12 })
    ],
    mage: [
      n('m_orb', 0, 1, 'active', 5, 5, '진언', 'Mantra', '주변 5기 폭발 · 레벨당 피해 +18%', 'Blast 5 foes · +18% damage per level', { kind: 'nova', dmg: 190, targets: 5 }),
      n('m_mana', 1, 0, 'passive', 10, 5, '기운', 'Inner Qi', '마나 최대치 +8% (레벨당)', 'Max mana +8% per level', { manaPct: 8 }),
      n('m_ward', 1, 2, 'passive', 20, 5, '결계', 'Ward', '방어 +5% · 체력 +4% (레벨당)', 'DEF +5% · HP +4% per level', { defPct: 5, hpPct: 4 }),
      n('m_thunder', 2, 1, 'active', 35, 5, '뇌법', 'Thunder Rite', '번개 7기 연쇄 · 레벨당 피해 +20%', 'Chain lightning on 7 foes · +20% per level', { kind: 'chain', dmg: 210, targets: 7 }),
      n('m_meditate', 3, 0, 'passive', 50, 5, '좌선', 'Meditation', '스킬 쿨타임 -4% (레벨당)', 'Skill cooldown -4% per level', { cdPct: 4 }),
      n('m_fire', 4, 1, 'active', 70, 5, '화령', 'Fire Spirit', '불기둥 광역 · 레벨당 피해 +24%', 'Pillar of flame · +24% damage per level', { kind: 'pillar', dmg: 280, targets: 8 }),
      n('m_master', 5, 0, 'passive', 100, 5, '도통', 'Enlightenment', '공격력 +6% (레벨당)', 'ATK +6% per level', { atkPct: 6 }),
      n('m_heaven', 5, 2, 'active', 140, 5, '천뢰', 'Heavenly Thunder', '천둥 폭풍 · 레벨당 피해 +30%', 'Thunder storm · +30% damage per level', { kind: 'storm', dmg: 330, targets: 12 })
    ],
    assassin: [
      n('s_shadow', 0, 1, 'active', 5, 5, '그림자 찌르기', 'Shadow Stab', '후방 3기 급습 · 레벨당 피해 +20%', 'Strike 3 foes from shadow · +20% per level', { kind: 'stab', dmg: 200, targets: 3 }),
      n('s_quiet', 1, 0, 'passive', 10, 5, '은신', 'Stealth', '이동 속도 +5% (레벨당)', 'Move +5% per level', { spdPct: 5 }),
      n('s_venom', 1, 2, 'passive', 20, 5, '독침', 'Venom', '치명타 +4% (레벨당)', 'Crit +4% per level', { critAdd: 4 }),
      n('s_dance', 2, 1, 'active', 35, 5, '연격', 'Blade Dance', '6기 연속 타격 · 레벨당 피해 +18%', 'Strike 6 foes in a row · +18% per level', { kind: 'flurry', dmg: 190, targets: 6 }),
      n('s_exec', 3, 0, 'passive', 50, 5, '급소', 'Vital Point', '치명타 피해 +12% (레벨당)', 'Crit damage +12% per level', { critDmg: 12 }),
      n('s_throw', 4, 1, 'active', 70, 5, '표창', 'Shuriken', '관통 표창 · 레벨당 피해 +22%', 'Piercing shuriken · +22% per level', { kind: 'pierce', dmg: 250, targets: 6 }),
      n('s_master', 5, 0, 'passive', 100, 5, '암왕', 'Shadow King', '공격력 +5% · 치명타 +2% (레벨당)', 'ATK +5% · crit +2% per level', { atkPct: 5, critAdd: 2 }),
      n('s_reap', 5, 2, 'active', 140, 5, '야습', 'Night Raid', '전장 암습 · 레벨당 피해 +32%', 'Raid the field · +32% damage per level', { kind: 'storm', dmg: 340, targets: 12 })
    ],
    lancer: [
      n('l_thrust', 0, 1, 'active', 5, 5, '찌르기', 'Thrust', '전방 관통 4기 · 레벨당 피해 +18%', 'Pierce 4 foes · +18% damage per level', { kind: 'pierce', dmg: 185, targets: 4 }),
      n('l_reach', 1, 0, 'passive', 10, 5, '장창', 'Long Reach', '사거리 +7% (레벨당)', 'Range +7% per level', { rngPct: 7 }),
      n('l_mount', 1, 2, 'passive', 20, 5, '기마', 'Cavalry', '이동 속도 +4% · 체력 +4% (레벨당)', 'Move +4% · HP +4% per level', { spdPct: 4, hpPct: 4 }),
      n('l_sweep', 2, 1, 'active', 35, 5, '휩쓸기', 'Sweep', '넓은 부채꼴 7기 · 레벨당 피해 +20%', 'Wide arc on 7 foes · +20% per level', { kind: 'whirl', dmg: 205, targets: 7 }),
      n('l_wall', 3, 0, 'passive', 50, 5, '방진', 'Shield Wall', '방어 +5% (레벨당)', 'DEF +5% per level', { defPct: 5 }),
      n('l_charge', 4, 1, 'active', 70, 5, '돌진', 'Lance Charge', '관통 돌진 · 레벨당 피해 +24%', 'Piercing charge · +24% per level', { kind: 'charge', dmg: 270, targets: 6 }),
      n('l_master', 5, 0, 'passive', 100, 5, '창신', 'Spear God', '공격력 +5% · 사거리 +4% (레벨당)', 'ATK +5% · range +4% per level', { atkPct: 5, rngPct: 4 }),
      n('l_heaven', 5, 2, 'active', 140, 5, '천룡창', 'Dragon Spear', '하늘에서 창 폭풍 · 레벨당 피해 +30%', 'Spear storm from the sky · +30% per level', { kind: 'storm', dmg: 325, targets: 12 })
    ]
  };

  /* ------------------------------------------------------- 테마 사냥터 5종 */
  /* light = PRESETS 이름 · tint = 안개/바닥 색조 · pool = 웨이브 적 가중치 */
  var ZONES = [
    { id: 'z1', order: 1, nm: { ko: '초보 연병장', en: 'Recruit Yard' }, lvMin: 1, lvMax: 30,
      ic: '🏯', light: 'day', tint: '#cfe2ff', fog: 0.00012, xpMul: 1.0, goldMul: 1.0, dropMul: 1.0,
      ds: { ko: '궁궐 앞 연병장 · 좀비와 도깨비가 몰려온다', en: 'Parade ground · zombies and imps' },
      pool: { zombie: 10, runner: 3, armor: 1 } },
    { id: 'z2', order: 2, nm: { ko: '남산 도깨비 숲', en: 'Namsan Imp Forest' }, lvMin: 31, lvMax: 70,
      ic: '🌲', light: 'golden', tint: '#ffd9a0', fog: 0.00016, xpMul: 1.7, goldMul: 1.5, dropMul: 1.3,
      ds: { ko: '안개 낀 숲 · 분열 귀신과 술사가 매복한다', en: 'Foggy woods · splitting ghosts and casters' },
      pool: { zombie: 5, runner: 6, caster: 4, split: 3, armor: 2, goblin: 0.4 } },
    { id: 'z3', order: 3, nm: { ko: '한강 왜구 선착장', en: 'Han River Raider Dock' }, lvMin: 71, lvMax: 110,
      ic: '⚓', light: 'day', tint: '#a8ccff', fog: 0.00020, xpMul: 2.5, goldMul: 2.1, dropMul: 1.6,
      ds: { ko: '왜구 함대의 상륙지 · 공성 우마왕이 밀려온다', en: 'Raider landing · siege bulls charge in' },
      pool: { runner: 6, caster: 5, armor: 4, bull: 3, split: 2 } },
    { id: 'z4', order: 4, nm: { ko: '백두산 설원 요새', en: 'Baekdu Snow Fortress' }, lvMin: 111, lvMax: 150,
      ic: '🏔️', light: 'day', tint: '#e8f4ff', fog: 0.00030, xpMul: 3.6, goldMul: 3.0, dropMul: 2.0,
      ds: { ko: '눈보라 요새 · 요괴 정예와 우마왕 부대', en: 'Blizzard fortress · elite fiends and bulls' },
      pool: { armor: 6, caster: 5, bull: 4, wisp: 4, split: 3 } },
    { id: 'z5', order: 5, nm: { ko: '암흑 마계 궁궐', en: 'Dark Demon Palace' }, lvMin: 151, lvMax: 200,
      ic: '🌑', light: 'night', tint: '#8f6bff', fog: 0.00034, xpMul: 5.4, goldMul: 4.6, dropMul: 2.8,
      ds: { ko: '뒤집힌 궁궐 · 창귀 대장과 상위 마귀의 영역', en: 'The inverted palace · warlords and arch fiends' },
      pool: { wisp: 6, bull: 5, split: 4, boss: 0.6, caster: 3 } }
  ];

  /* ------------------------------------------------------- 4색 보석 (등급 1~5) */
  var GEM_TYPES = [
    { id: 'ruby', ic: '♦️', nm: { ko: '루비', en: 'Ruby' }, stat: 'atk', statNm: { ko: '공격력', en: 'Attack' }, col: '#ff5a6e',
      per: [4, 8, 14, 22, 35], mpName: { ko: '공격 보석', en: 'Attack Gem' } },
    { id: 'sapphire', ic: '♦', nm: { ko: '사파이어', en: 'Sapphire' }, stat: 'crit', statNm: { ko: '치명타·마나', en: 'Crit · Mana' }, col: '#5aa8ff',
      per: [3, 5, 8, 12, 18], perMp: [4, 7, 11, 16, 24], mpName: { ko: '마법 보석', en: 'Magic Gem' } },
    { id: 'emerald', ic: '♦', nm: { ko: '에메랄드', en: 'Emerald' }, stat: 'spd', statNm: { ko: '속도·사거리', en: 'Speed · Range' }, col: '#3fe08f',
      per: [3, 5, 8, 12, 18], perRng: [2, 4, 6, 9, 13], mpName: { ko: '신속 보석', en: 'Swift Gem' } },
    { id: 'diamond', ic: '♦', nm: { ko: '다이아', en: 'Diamond' }, stat: 'hp', statNm: { ko: '체력·방어', en: 'HP · DEF' }, col: '#d9e6ff',
      per: [4, 8, 14, 22, 35], perDef: [3, 6, 10, 16, 25], mpName: { ko: '수호 보석', en: 'Guard Gem' } }
  ];
  var GEM_GRADES = [
    { g: 1, nm: { ko: '1등급', en: 'Grade 1' }, col: '#c9d4e4' },
    { g: 2, nm: { ko: '2등급', en: 'Grade 2' }, col: '#7cc0ff' },
    { g: 3, nm: { ko: '3등급', en: 'Grade 3' }, col: '#b98bff' },
    { g: 4, nm: { ko: '4등급', en: 'Grade 4' }, col: '#ffd05e' },
    { g: 5, nm: { ko: '5등급', en: 'Grade 5' }, col: '#ff6ad5' }
  ];
  var SOCKETS_PER_GEAR = 2;      /* 장비 한 벌당 보석 홈 2칸 */

  /* --------------------------------------------------- 사방신 펫 4종 + 망토 */
  var PETS = [
    { id: 'qinglong', ic: '🐉', nm: { ko: '청룡', en: 'Azure Dragon' }, tier: { ko: '전설', en: 'Legendary' },
      col: '#4fd8ff', glow: 0x3fc8ff, lvReq: 1, cape: { ko: '청룡의 비늘 망토', en: 'Azure Scale Cape' },
      aura: { atkPct: 8, spdPct: 4 }, auraDs: { ko: '공격력 +8% · 이동 +4%', en: 'ATK +8% · Move +4%' },
      skill: { id: 'azure_breath', ko: '창룡 포효', en: 'Azure Roar', cd: 9, dmgPct: 120,
        ds: { ko: '전방에 물줄기 폭발', en: 'Water burst ahead' } } },
    { id: 'baihu', ic: '🐯', nm: { ko: '백호', en: 'White Tiger' }, tier: { ko: '영웅', en: 'Heroic' },
      col: '#e8f2ff', glow: 0xdfeaff, lvReq: 30, cape: { ko: '백호의 포효 망토', en: 'White Tiger Cape' },
      aura: { critAdd: 8, atkPct: 4 }, auraDs: { ko: '치명타 +8% · 공격력 +4%', en: 'Crit +8% · ATK +4%' },
      skill: { id: 'tiger_pounce', ko: '호랑이 도약', en: 'Tiger Pounce', cd: 8, dmgPct: 150,
        ds: { ko: '가장 강한 적에게 도약 강타', en: 'Pounce on the strongest foe' } } },
    { id: 'zhuque', ic: '🔥', nm: { ko: '주작', en: 'Vermilion Bird' }, tier: { ko: '신화', en: 'Mythic' },
      col: '#ff7a48', glow: 0xff5a2a, lvReq: 60, cape: { ko: '주작의 화염 망토', en: 'Vermilion Flame Cape' },
      aura: { atkPct: 12, critDmg: 10 }, auraDs: { ko: '공격력 +12% · 치명타 피해 +10%', en: 'ATK +12% · Crit dmg +10%' },
      skill: { id: 'phoenix_wave', ko: '불사조 화염', en: 'Phoenix Flame', cd: 10, dmgPct: 170,
        ds: { ko: '전장을 불길로 덮는다', en: 'Engulfs the field in flame' } } },
    { id: 'xuanwu', ic: '🐢', nm: { ko: '현무', en: 'Black Tortoise' }, tier: { ko: '희귀', en: 'Rare' },
      col: '#6de0a8', glow: 0x3fd08a, lvReq: 100, cape: { ko: '현무의 대지 망토', en: 'Tortoise Earth Cape' },
      aura: { hpPct: 12, defPct: 10 }, auraDs: { ko: '체력 +12% · 방어 +10%', en: 'HP +12% · DEF +10%' },
      skill: { id: 'turtle_bulwark', ko: '현무 방패', en: 'Tortoise Bulwark', cd: 12, dmgPct: 90,
        ds: { ko: '어좌를 회복하고 적을 밀쳐낸다', en: 'Heals the throne and knocks foes back' } } }
  ];
  var PET_MAX_LV = 20;
  var CAPE_TIERS = [
    { lv: 1, nm: { ko: '낡은 망토', en: 'Worn Cape' }, col: '#8a7f70' },
    { lv: 3, nm: { ko: '비단 망토', en: 'Silk Cape' }, col: '#c86a6a' },
    { lv: 5, nm: { ko: '금실 망토', en: 'Gold-thread Cape' }, col: '#ffcf5e' },
    { lv: 7, nm: { ko: '용문 망토', en: 'Dragon Cape' }, col: '#6ad4ff' },
    { lv: 10, nm: { ko: '사방신 망토', en: 'Four Gods Cape' }, col: '#c98bff' }
  ];

  /* ------------------------------------------------------- 30일 출석부 */
  /* kind: gold | jade | gem | xp */
  var ATTENDANCE = [
    { d: 1, kind: 'gold', n: 800 }, { d: 2, kind: 'jade', n: 10 }, { d: 3, kind: 'xp', n: 300 },
    { d: 4, kind: 'gold', n: 1200 }, { d: 5, kind: 'gem', n: 1, gem: 'ruby' }, { d: 6, kind: 'jade', n: 15 },
    { d: 7, kind: 'jade', n: 60, milestone: true }, { d: 8, kind: 'gold', n: 2000 }, { d: 9, kind: 'xp', n: 600 },
    { d: 10, kind: 'gem', n: 1, gem: 'sapphire' }, { d: 11, kind: 'gold', n: 2400 }, { d: 12, kind: 'jade', n: 20 },
    { d: 13, kind: 'gold', n: 3000 }, { d: 14, kind: 'gem', n: 2, gem: 'emerald', milestone: true },
    { d: 15, kind: 'jade', n: 30 }, { d: 16, kind: 'xp', n: 1200 }, { d: 17, kind: 'gold', n: 4000 },
    { d: 18, kind: 'gem', n: 1, gem: 'diamond' }, { d: 19, kind: 'jade', n: 35 }, { d: 20, kind: 'gold', n: 5000 },
    { d: 21, kind: 'jade', n: 100, milestone: true }, { d: 22, kind: 'gem', n: 2, gem: 'ruby' }, { d: 23, kind: 'xp', n: 2000 },
    { d: 24, kind: 'gold', n: 6500 }, { d: 25, kind: 'jade', n: 45 }, { d: 26, kind: 'gem', n: 2, gem: 'sapphire' },
    { d: 27, kind: 'gold', n: 8000 }, { d: 28, kind: 'jade', n: 150, milestone: true },
    { d: 29, kind: 'gem', n: 3, gem: 'diamond' }, { d: 30, kind: 'jade', n: 300, milestone: true }
  ];

  /* --------------------------------------------- 옥패 5종 패키지 (테스트 상점) */
  /* Roblox 에서는 Developer Product ID 로, 웹에서는 '테스트 구매'로 지급된다 */
  var PACKAGES = [
    { id: 'jade10', jade: 10, krw: 1200, ic: '💠', nm: { ko: '옥패 10', en: 'Jade 10' }, bonus: 0 },
    { id: 'jade100', jade: 100, krw: 6500, ic: '💠', nm: { ko: '옥패 100', en: 'Jade 100' }, bonus: 5, best: false },
    { id: 'jade200', jade: 200, krw: 12000, ic: '🔷', nm: { ko: '옥패 200', en: 'Jade 200' }, bonus: 15 },
    { id: 'jade500', jade: 500, krw: 29000, ic: '🔶', nm: { ko: '옥패 500', en: 'Jade 500' }, bonus: 60, best: true },
    { id: 'jade1000', jade: 1000, krw: 55000, ic: '👑', nm: { ko: '옥패 1000', en: 'Jade 1000' }, bonus: 180 }
  ];

  /* -------------------------------------------- 경험치 버프 (중첩) + AI 이용권 */
  var XP_BUFFS = [
    { id: 'card2h', kind: 'card', hours: 2, pct: 20, jade: 60, ic: '🎴',
      nm: { ko: '경험치 카드 · 2시간', en: 'EXP Card · 2h' } },
    { id: 'card1d', kind: 'card', hours: 24, pct: 20, jade: 180, ic: '🎴',
      nm: { ko: '경험치 카드 · 1일', en: 'EXP Card · 1 day' } },
    { id: 'card30d', kind: 'card', hours: 720, pct: 20, jade: 1200, ic: '🎴',
      nm: { ko: '경험치 카드 · 30일', en: 'EXP Card · 30 days' } },
    { id: 'hotblood', kind: 'hot', hours: 2, pct: 30, jade: 100, ic: '🔥',
      nm: { ko: '열혈권 · 2시간', en: 'Hot-Blood Ticket · 2h' } }
  ];
  var XP_BUFF_CAP = 50;   /* 카드(+20) + 열혈(+30) = +50% 상한 */

  var AI_ITEMS = [
    { id: 'aihunt', jade: 300, ic: '🤖', nm: { ko: 'AI 자동사냥권', en: 'AI Auto-Hunt License' },
      ds: { ko: 'AI가 자동으로 사냥·수집·웨이브를 이어갑니다 (영구)', en: 'AI hunts, gathers and starts waves for you (permanent)' } },
    { id: 'aipass', jade: 800, ic: '♾️', nm: { ko: 'AI 무한패스권', en: 'AI Infinite Pass' },
      ds: { ko: '접속을 꺼도 최대 12시간 오프라인 사냥 보상 (영구)', en: 'Offline hunting rewards for up to 12h while away (permanent)' } }
  ];

  /* ------------------------------------------------------- 자동 일일 퀘스트 */
  var QUESTS = [
    { id: 'q_kill', ko: '적 30기 처치', en: 'Defeat 30 foes', need: 30, gold: 1500, jade: 10 },
    { id: 'q_enh', ko: '장비 강화 1회', en: 'Enhance gear once', need: 1, gold: 900, jade: 8 },
    { id: 'q_wave', ko: '웨이브 3회 완료', en: 'Clear 3 waves', need: 3, gold: 1200, jade: 10 }
  ];

  root.PALACE_V10_DATA = {
    VERSION: VERSION,
    LEVEL_CAP: LEVEL_CAP,
    JOBS: JOBS,
    JOB_BY_ID: (function () { var m = {}; for (var i = 0; i < JOBS.length; i++) m[JOBS[i].id] = JOBS[i]; return m; })(),
    SKILL_TREES: SKILL_TREES,
    ZONES: ZONES,
    ZONE_BY_ID: (function () { var m = {}; for (var i = 0; i < ZONES.length; i++) m[ZONES[i].id] = ZONES[i]; return m; })(),
    GEM_TYPES: GEM_TYPES,
    GEM_TYPE_BY_ID: (function () { var m = {}; for (var i = 0; i < GEM_TYPES.length; i++) m[GEM_TYPES[i].id] = GEM_TYPES[i]; return m; })(),
    GEM_GRADES: GEM_GRADES,
    SOCKETS_PER_GEAR: SOCKETS_PER_GEAR,
    PETS: PETS,
    PET_BY_ID: (function () { var m = {}; for (var i = 0; i < PETS.length; i++) m[PETS[i].id] = PETS[i]; return m; })(),
    PET_MAX_LV: PET_MAX_LV,
    CAPE_TIERS: CAPE_TIERS,
    ATTENDANCE: ATTENDANCE,
    PACKAGES: PACKAGES,
    XP_BUFFS: XP_BUFFS,
    XP_BUFF_CAP: XP_BUFF_CAP,
    AI_ITEMS: AI_ITEMS,
    QUESTS: QUESTS
  };
})(typeof window !== 'undefined' ? window : this);

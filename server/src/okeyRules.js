const COLORS = ['red', 'black', 'blue', 'yellow'];

function createDeck() {
  const deck = [];
  let idx = 0;
  for (let copy = 0; copy < 2; copy++) {
    for (const color of COLORS) {
      for (let number = 1; number <= 13; number++) {
        deck.push({
          id: `t_${idx++}`,
          color,
          number,
          isFakeOkey: false
        });
      }
    }
  }
  for (let f = 0; f < 2; f++) {
    deck.push({
      id: `t_${idx++}`,
      color: 'fake',
      number: 0,
      isFakeOkey: true
    });
  }
  return deck;
}

function shuffleDeck(deck) {
  const arr = [...deck];
  for (let i = arr.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}

function determineOkey(gosterge) {
  return {
    color: gosterge.color,
    number: (gosterge.number % 13) + 1
  };
}

function isOkeyTile(tile, okeyDef) {
  if (!tile || !okeyDef || tile.isFakeOkey) return false;
  return tile.color === okeyDef.color && tile.number === okeyDef.number;
}

function toEffectiveTile(tile, okeyDef) {
  if (isOkeyTile(tile, okeyDef)) {
    return { wildcard: true, color: null, number: 0, tile };
  }
  if (tile.isFakeOkey) {
    return { wildcard: false, color: okeyDef.color, number: okeyDef.number, tile };
  }
  return { wildcard: false, color: tile.color, number: tile.number, tile };
}

function evaluateSetGroup(tiles, okeyDef) {
  if (!Array.isArray(tiles) || tiles.length < 3 || tiles.length > 4) return null;
  const eff = tiles.map((t) => toEffectiveTile(t, okeyDef));
  const concretes = eff.filter((e) => !e.wildcard);
  if (concretes.length === 0) return null;
  const targetNum = concretes[0].number;
  const seenColors = new Set();
  for (const c of concretes) {
    if (c.number !== targetNum) return null;
    if (seenColors.has(c.color)) return null;
    seenColors.add(c.color);
  }
  return {
    type: 'set',
    number: targetNum,
    points: targetNum * tiles.length,
    tiles
  };
}

function buildRunInterval(concretes, wildCount, totalLen) {
  if (totalLen < 3 || totalLen > 13) return null;
  if (concretes.length === 0) return null;
  const color = concretes[0].color;
  if (concretes.some((c) => c.color !== color)) return null;

  // Check duplicate numbers among concretes
  const nums = concretes.map((c) => c.number);
  if (new Set(nums).size !== nums.length) return null;

  // Try all valid starting numbers: 1..14-totalLen, plus wrap ending at 14 (12-13-1)
  const maxStart = 14 - totalLen + 1; // e.g., len=3 -> maxStart=12 (12,13,14 where 14 is 1)
  for (let start = 1; start <= maxStart; start++) {
    const seq = [];
    for (let k = 0; k < totalLen; k++) {
      const val = start + k;
      seq.push(val === 14 ? 1 : val);
    }
    const seqSet = new Set(seq);
    if (nums.every((n) => seqSet.has(n))) {
      // Check that wildCount matches missing slots
      if (seq.length - concretes.length === wildCount) {
        const concreteByNum = new Map(concretes.map((c) => [c.number, c.tile]));
        const orderedTiles = [];
        const wildTiles = [];
        // Keep wildcard references
        return {
          seq,
          color,
          points: seq.reduce((acc, n) => acc + n, 0),
          concreteByNum
        };
      }
    }
  }
  return null;
}

function evaluateRunGroup(tiles, okeyDef) {
  if (!Array.isArray(tiles) || tiles.length < 3 || tiles.length > 13) return null;
  const eff = tiles.map((t) => toEffectiveTile(t, okeyDef));
  const wilds = eff.filter((e) => e.wildcard).map((e) => e.tile);
  const concretes = eff.filter((e) => !e.wildcard);
  const match = buildRunInterval(concretes, wilds.length, tiles.length);
  if (!match) return null;

  const ordered = [];
  let wIdx = 0;
  for (const n of match.seq) {
    if (match.concreteByNum.has(n)) {
      ordered.push(match.concreteByNum.get(n));
    } else {
      ordered.push(wilds[wIdx++]);
    }
  }
  return {
    type: 'run',
    color: match.color,
    seq: match.seq,
    points: match.points,
    tiles: ordered
  };
}

function evaluateMeld(tiles, okeyDef) {
  return evaluateSetGroup(tiles, okeyDef) || evaluateRunGroup(tiles, okeyDef);
}

function evaluatePair(tiles, okeyDef) {
  if (!Array.isArray(tiles) || tiles.length !== 2) return null;
  const a = toEffectiveTile(tiles[0], okeyDef);
  const b = toEffectiveTile(tiles[1], okeyDef);
  if (a.wildcard || b.wildcard) {
    return { type: 'pair', tiles };
  }
  if (a.color === b.color && a.number === b.number) {
    return { type: 'pair', tiles };
  }
  return null;
}

function checkSevenPairs(tiles, okeyDef) {
  if (tiles.length !== 14) return null;
  const eff = tiles.map((t) => toEffectiveTile(t, okeyDef));
  const wilds = eff.filter((e) => e.wildcard).map((e) => e.tile);
  const concretes = eff.filter((e) => !e.wildcard);

  const counts = new Map();
  for (const c of concretes) {
    const key = `${c.color}:${c.number}`;
    if (!counts.has(key)) counts.set(key, []);
    counts.get(key).push(c.tile);
  }

  const pairs = [];
  const singles = [];
  for (const list of counts.values()) {
    while (list.length >= 2) {
      pairs.push([list.pop(), list.pop()]);
    }
    if (list.length === 1) {
      singles.push(list[0]);
    }
  }

  let w = wilds.slice();
  for (const s of singles) {
    if (w.length === 0) return null;
    pairs.push([s, w.pop()]);
  }
  while (w.length >= 2) {
    pairs.push([w.pop(), w.pop()]);
  }
  if (w.length !== 0 || pairs.length !== 7) return null;
  return pairs;
}

function validateClassicWin(hand14, okeyDef) {
  if (!Array.isArray(hand14) || hand14.length !== 14) {
    return { valid: false };
  }

  const pairs = checkSevenPairs(hand14, okeyDef);
  if (pairs) {
    return { valid: true, winType: 'pairs', multiplier: 2, groups: pairs };
  }

  const eff = hand14.map((t) => toEffectiveTile(t, okeyDef));
  const wilds = eff.filter((e) => e.wildcard).map((e) => e.tile);
  const concretes = eff
    .filter((e) => !e.wildcard)
    .sort((a, b) => (a.color === b.color ? a.number - b.number : a.color.localeCompare(b.color)));

  const used = new Array(concretes.length).fill(false);

  function solve(wildLeft) {
    let firstIdx = -1;
    for (let i = 0; i < concretes.length; i++) {
      if (!used[i]) {
        firstIdx = i;
        break;
      }
    }
    if (firstIdx === -1) {
      return wildLeft === 0 ? [] : null;
    }

    const first = concretes[firstIdx];

    // 1. Try SETS containing `first`
    const sameNumByColor = new Map();
    for (let i = firstIdx + 1; i < concretes.length; i++) {
      if (!used[i] && concretes[i].number === first.number && concretes[i].color !== first.color) {
        if (!sameNumByColor.has(concretes[i].color)) {
          sameNumByColor.set(concretes[i].color, i);
        }
      }
    }
    const otherColorIndices = Array.from(sameNumByColor.values());
    const subsets = generateSubsets(otherColorIndices, 0, 3);
    for (const sub of subsets) {
      const concCount = 1 + sub.length;
      for (let addWild = 0; addWild <= wildLeft; addWild++) {
        const totalSize = concCount + addWild;
        if (totalSize < 3 || totalSize > 4) continue;
        used[firstIdx] = true;
        for (const idx of sub) used[idx] = true;
        const rest = solve(wildLeft - addWild);
        if (rest !== null) {
          const groupTiles = [first.tile, ...sub.map((i) => concretes[i].tile)];
          for (let w = 0; w < addWild; w++) {
            groupTiles.push(wilds[wildLeft - 1 - w]);
          }
          return [{ type: 'set', tiles: groupTiles }, ...rest];
        }
        used[firstIdx] = false;
        for (const idx of sub) used[idx] = false;
      }
    }

    // 2. Try RUNS containing `first`
    const sameColorByNum = new Map();
    for (let i = firstIdx + 1; i < concretes.length; i++) {
      if (!used[i] && concretes[i].color === first.color) {
        if (!sameColorByNum.has(concretes[i].number)) {
          sameColorByNum.set(concretes[i].number, i);
        }
      }
    }

    // Enumerate run lengths 3..13 containing first.number
    for (let len = 3; len <= 13; len++) {
      const maxStart = 14 - len + 1;
      for (let start = 1; start <= maxStart; start++) {
        const seq = [];
        for (let k = 0; k < len; k++) {
          const v = start + k;
          seq.push(v === 14 ? 1 : v);
        }
        if (!seq.includes(first.number)) continue;

        let missing = 0;
        const pickedIndices = [];
        for (const num of seq) {
          if (num === first.number) continue;
          if (sameColorByNum.has(num)) {
            pickedIndices.push(sameColorByNum.get(num));
          } else {
            missing++;
          }
        }
        if (missing > wildLeft) continue;

        used[firstIdx] = true;
        for (const idx of pickedIndices) used[idx] = true;
        const rest = solve(wildLeft - missing);
        if (rest !== null) {
          const idxByNum = new Map(pickedIndices.map((idx) => [concretes[idx].number, concretes[idx].tile]));
          idxByNum.set(first.number, first.tile);
          const groupTiles = [];
          let wOffset = 0;
          for (const num of seq) {
            if (idxByNum.has(num)) {
              groupTiles.push(idxByNum.get(num));
            } else {
              groupTiles.push(wilds[wildLeft - 1 - wOffset++]);
            }
          }
          return [{ type: 'run', tiles: groupTiles }, ...rest];
        }
        used[firstIdx] = false;
        for (const idx of pickedIndices) used[idx] = false;
      }
    }

    return null;
  }

  const groups = solve(wilds.length);
  if (groups) {
    return { valid: true, winType: 'standard', multiplier: 1, groups };
  }
  return { valid: false };
}

function generateSubsets(arr, start, maxLen) {
  const result = [[]];
  for (let i = start; i < arr.length; i++) {
    const sub = generateSubsets(arr, i + 1, maxLen - 1);
    for (const s of sub) {
      if (1 + s.length <= maxLen) {
        result.push([arr[i], ...s]);
      }
    }
  }
  return result;
}

function validate101Opening(groupsOfTileArrays, okeyDef, katlamali, currentMaxOpenPoints, currentMaxPairs) {
  if (!Array.isArray(groupsOfTileArrays) || groupsOfTileArrays.length === 0) {
    return { valid: false, error: 'Açmak için en az bir geçerli grup seçmelisiniz.' };
  }

  // Try pairs opening first if every group has length 2
  const allLen2 = groupsOfTileArrays.every((g) => Array.isArray(g) && g.length === 2);
  if (allLen2) {
    for (const g of groupsOfTileArrays) {
      if (!evaluatePair(g, okeyDef)) {
        return { valid: false, error: 'Çift açmada tüm gruplar geçerli çift olmalıdır.' };
      }
    }
    const pairCount = groupsOfTileArrays.length;
    const minPairs = katlamali && currentMaxPairs >= 5 ? currentMaxPairs + 1 : 5;
    if (pairCount < minPairs) {
      return {
        valid: false,
        error: `Çift açmak için en az ${minPairs} çift gerekli (sizde ${pairCount}).`
      };
    }
    return {
      valid: true,
      openType: 'pairs',
      pairCount,
      points: 0,
      melds: groupsOfTileArrays.map((tiles) => ({ type: 'pair', tiles, points: 0 }))
    };
  }

  // Standard sets & runs opening
  const melds = [];
  let totalPoints = 0;
  for (const g of groupsOfTileArrays) {
    const evalRes = evaluateMeld(g, okeyDef);
    if (!evalRes) {
      return { valid: false, error: 'Seçilen gruplardan biri geçerli per veya seri değil.' };
    }
    melds.push(evalRes);
    totalPoints += evalRes.points;
  }

  const minPoints =
    katlamali && currentMaxOpenPoints >= 101 ? currentMaxOpenPoints + 1 : 101;
  if (totalPoints < minPoints) {
    return {
      valid: false,
      error: `El açmak için toplam en az ${minPoints} puan gerekli (mevcut: ${totalPoints}).`
    };
  }

  return {
    valid: true,
    openType: 'melds',
    pairCount: 0,
    points: totalPoints,
    melds
  };
}

function tryLayoffTile101(meld, tile, okeyDef) {
  if (!meld || meld.type === 'pair') return null;
  const candidate = [...meld.tiles, tile];
  if (meld.type === 'set') {
    const res = evaluateSetGroup(candidate, okeyDef);
    return res || null;
  }
  if (meld.type === 'run') {
    const res = evaluateRunGroup(candidate, okeyDef);
    return res || null;
  }
  return null;
}

function score101HandPenalty(hand, opened, okeyDef) {
  if (!hand || hand.length === 0) return 0;
  if (!opened) return 202;
  let penalty = 0;
  for (const t of hand) {
    if (isOkeyTile(t, okeyDef)) {
      penalty += 25;
    } else if (t.isFakeOkey) {
      penalty += okeyDef.number;
    } else {
      penalty += t.number;
    }
  }
  return penalty;
}

module.exports = {
  COLORS,
  createDeck,
  shuffleDeck,
  determineOkey,
  isOkeyTile,
  toEffectiveTile,
  evaluateSetGroup,
  evaluateRunGroup,
  evaluateMeld,
  evaluatePair,
  validateClassicWin,
  validate101Opening,
  tryLayoffTile101,
  score101HandPenalty
};

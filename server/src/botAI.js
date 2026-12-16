const {
  isOkeyTile,
  toEffectiveTile,
  evaluateMeld,
  evaluatePair,
  validateClassicWin,
  validate101Opening,
  tryLayoffTile101
} = require('./okeyRules');

function scoreTileSynergy(tile, hand, okeyDef) {
  if (isOkeyTile(tile, okeyDef)) return 1000;
  const eff = toEffectiveTile(tile, okeyDef);
  let score = 0;

  for (const other of hand) {
    if (other.id === tile.id) continue;
    const oEff = toEffectiveTile(other, okeyDef);
    if (oEff.wildcard) {
      score += 8;
      continue;
    }
    // Same number, different color (potential set)
    if (oEff.number === eff.number && oEff.color !== eff.color) {
      score += 18;
    }
    // Same color, adjacent or gap-1 (potential run)
    if (oEff.color === eff.color) {
      const diff = Math.abs(oEff.number - eff.number);
      if (diff === 1 || (eff.number === 1 && oEff.number === 13) || (eff.number === 13 && oEff.number === 1)) {
        score += 20;
      } else if (diff === 2 || (eff.number === 1 && oEff.number === 12) || (eff.number === 12 && oEff.number === 1)) {
        score += 7;
      } else if (diff === 0) {
        score += 5; // pair
      }
    }
  }
  return score;
}

function chooseClassicDraw(hand, leftDiscard, okeyDef) {
  if (!leftDiscard) return 'deck';
  if (isOkeyTile(leftDiscard, okeyDef)) return 'discard';
  const beforeMax = hand.reduce((acc, t) => acc + scoreTileSynergy(t, hand, okeyDef), 0);
  const testHand = [...hand, leftDiscard];
  // Check if taking leftDiscard yields an immediate win
  for (const cand of testHand) {
    if (cand.id === leftDiscard.id) continue;
    const rem = testHand.filter((t) => t.id !== cand.id);
    if (validateClassicWin(rem, okeyDef).valid) {
      return 'discard';
    }
  }
  const newSynergy = scoreTileSynergy(leftDiscard, hand, okeyDef);
  return newSynergy >= 36 && beforeMax >= 0 ? 'discard' : 'deck';
}

function chooseClassicTurnAction(hand15, okeyDef) {
  // 1. Check if bot can finish this turn
  for (const cand of hand15) {
    const rem = hand15.filter((t) => t.id !== cand.id);
    const check = validateClassicWin(rem, okeyDef);
    if (check.valid) {
      return { action: 'finish', discardTileId: cand.id, groups: check.groups };
    }
  }

  // 2. Otherwise discard the most isolated tile
  let worstTile = hand15[0];
  let worstScore = Infinity;
  for (const t of hand15) {
    const syn = scoreTileSynergy(t, hand15, okeyDef);
    if (syn < worstScore) {
      worstScore = syn;
      worstTile = t;
    }
  }
  return { action: 'discard', discardTileId: worstTile.id };
}

function findDisjointMelds(hand, okeyDef) {
  const eff = hand.map((t) => toEffectiveTile(t, okeyDef));
  const wilds = eff.filter((e) => e.wildcard).map((e) => e.tile);
  const concretes = eff.filter((e) => !e.wildcard);

  // Generate candidate melds (without wildcards first, then with 1 wildcard if helpful)
  const candidates = [];

  // Sets by number
  const byNum = new Map();
  for (const c of concretes) {
    if (!byNum.has(c.number)) byNum.set(c.number, new Map());
    const colMap = byNum.get(c.number);
    if (!colMap.has(c.color)) colMap.set(c.color, c.tile);
  }
  for (const [num, colMap] of byNum.entries()) {
    const tiles = Array.from(colMap.values());
    if (tiles.length >= 3) {
      candidates.push({ type: 'set', tiles: tiles.slice(0, 4), points: num * Math.min(4, tiles.length) });
      if (tiles.length === 4) {
        candidates.push({ type: 'set', tiles: tiles.slice(0, 3), points: num * 3 });
      }
    }
    if (tiles.length === 2 && wilds.length > 0) {
      candidates.push({ type: 'set', tiles: [...tiles, wilds[0]], points: num * 3 });
    }
  }

  // Runs by color
  const byCol = new Map();
  for (const c of concretes) {
    if (!byCol.has(c.color)) byCol.set(c.color, new Map());
    const numMap = byCol.get(c.color);
    if (!numMap.has(c.number)) numMap.set(c.number, c.tile);
  }
  for (const [, numMap] of byCol.entries()) {
    for (let start = 1; start <= 12; start++) {
      const seqTiles = [];
      let pts = 0;
      for (let n = start; n <= 14; n++) {
        const val = n === 14 ? 1 : n;
        if (!numMap.has(val)) break;
        seqTiles.push(numMap.get(val));
        pts += val;
        if (seqTiles.length >= 3) {
          candidates.push({ type: 'run', tiles: [...seqTiles], points: pts });
        }
      }
    }
  }

  // Also try 1-wildcard runs of length 3-5 when wilds exist
  if (wilds.length > 0) {
    for (const [, numMap] of byCol.entries()) {
      for (let len = 3; len <= 5; len++) {
        for (let start = 1; start <= 14 - len + 1; start++) {
          const runTiles = [];
          let missing = 0;
          let pts = 0;
          for (let k = 0; k < len; k++) {
            const v = start + k === 14 ? 1 : start + k;
            pts += v;
            if (numMap.has(v)) {
              runTiles.push(numMap.get(v));
            } else {
              missing++;
              if (missing <= wilds.length) {
                runTiles.push(wilds[missing - 1]);
              }
            }
          }
          if (missing === 1 && runTiles.length === len) {
            candidates.push({ type: 'run', tiles: runTiles, points: pts });
          }
        }
      }
    }
  }

  // Sort candidates descending by points per tile / total points
  candidates.sort((a, b) => b.points - a.points);

  // Greedy + swap pick disjoint melds
  const usedIds = new Set();
  const picked = [];
  for (const cand of candidates) {
    if (cand.tiles.some((t) => usedIds.has(t.id))) continue;
    if (evaluateMeld(cand.tiles, okeyDef)) {
      picked.push(cand);
      cand.tiles.forEach((t) => usedIds.add(t.id));
    }
  }
  return { picked, usedIds };
}

function findPairs101(hand, okeyDef) {
  const eff = hand.map((t) => toEffectiveTile(t, okeyDef));
  const wilds = eff.filter((e) => e.wildcard).map((e) => e.tile);
  const concretes = eff.filter((e) => !e.wildcard);

  const map = new Map();
  for (const c of concretes) {
    const key = `${c.color}:${c.number}`;
    if (!map.has(key)) map.set(key, []);
    map.get(key).push(c.tile);
  }
  const pairs = [];
  const singles = [];
  for (const list of map.values()) {
    while (list.length >= 2) {
      pairs.push([list.pop(), list.pop()]);
    }
    if (list.length === 1) singles.push(list[0]);
  }
  let wIdx = 0;
  for (const s of singles) {
    if (wIdx < wilds.length) {
      pairs.push([s, wilds[wIdx++]]);
    }
  }
  return pairs;
}

function choose101Draw(hand, leftDiscard, opened, okeyDef) {
  if (!leftDiscard) return 'deck';
  if (isOkeyTile(leftDiscard, okeyDef)) return 'discard';
  if (!opened) return 'deck';
  const syn = scoreTileSynergy(leftDiscard, hand, okeyDef);
  return syn >= 36 ? 'discard' : 'deck';
}

function choose101TurnAction(hand, playerState, roomState, okeyDef) {
  let workingHand = [...hand];
  const openGroups = [];
  const layoffs = [];

  if (!playerState.opened) {
    const { picked, usedIds } = findDisjointMelds(workingHand, okeyDef);
    // Keep at least 1 tile if we aren't emptying completely (or if emptying completely, 0 left is a finish with 1 discard? Wait: 0 left means 1 tile must remain to discard, or all melds + 1 discard!)
    let chosenMelds = picked;
    if (usedIds.size === workingHand.length && chosenMelds.length > 0) {
      chosenMelds = chosenMelds.slice(0, -1);
    }
    const groupsTiles = chosenMelds.map((m) => m.tiles);
    const checkMelds = validate101Opening(
      groupsTiles,
      okeyDef,
      roomState.katlamali,
      roomState.maxOpenPoints,
      roomState.maxOpenPairs
    );
    if (checkMelds.valid) {
      for (const m of chosenMelds) {
        openGroups.push(m.tiles);
        const ids = new Set(m.tiles.map((t) => t.id));
        workingHand = workingHand.filter((t) => !ids.has(t.id));
      }
    } else {
      // Try pairs opening
      const pairs = findPairs101(workingHand, okeyDef);
      const maxUsePairs =
        pairs.length * 2 >= workingHand.length ? pairs.slice(0, pairs.length - 1) : pairs;
      const checkPairs = validate101Opening(
        maxUsePairs,
        okeyDef,
        roomState.katlamali,
        roomState.maxOpenPoints,
        roomState.maxOpenPairs
      );
      if (checkPairs.valid) {
        for (const p of maxUsePairs) {
          openGroups.push(p);
          const ids = new Set(p.map((t) => t.id));
          workingHand = workingHand.filter((t) => !ids.has(t.id));
        }
      }
    }
  } else {
    // Already opened: can lay down additional melds or lay off onto table melds
    const { picked } = findDisjointMelds(workingHand, okeyDef);
    for (const m of picked) {
      if (workingHand.length - m.tiles.length >= 1) {
        openGroups.push(m.tiles);
        const ids = new Set(m.tiles.map((t) => t.id));
        workingHand = workingHand.filter((t) => !ids.has(t.id));
      }
    }

    // Check layoffs onto existing table melds
    let progress = true;
    while (progress && workingHand.length > 1) {
      progress = false;
      for (let i = 0; i < workingHand.length && workingHand.length > 1; i++) {
        const tile = workingHand[i];
        for (const tableMeld of roomState.tableMelds) {
          const updated = tryLayoffTile101(tableMeld, tile, okeyDef);
          if (updated) {
            layoffs.push({ meldId: tableMeld.id, tileId: tile.id });
            workingHand.splice(i, 1);
            progress = true;
            break;
          }
        }
        if (progress) break;
      }
    }
  }

  // Pick discard tile: prefer highest number isolated tile (avoid Okey)
  let discardTile = workingHand[0];
  let worstScore = Infinity;
  for (const t of workingHand) {
    const syn = scoreTileSynergy(t, workingHand, okeyDef);
    const penaltyBias = isOkeyTile(t, okeyDef) ? 0 : -(t.number * 0.6);
    const score = syn + penaltyBias;
    if (score < worstScore) {
      worstScore = score;
      discardTile = t;
    }
  }

  return {
    openGroups,
    layoffs,
    discardTileId: discardTile.id
  };
}

module.exports = {
  chooseClassicDraw,
  chooseClassicTurnAction,
  choose101Draw,
  choose101TurnAction
};

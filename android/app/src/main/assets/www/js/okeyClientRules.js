(function () {
  const TOTAL_SLOTS = 30; // 2 rows x 15 cols

  function isOkey(tile, okeyDef) {
    if (!tile || !okeyDef || tile.isFakeOkey) return false;
    return tile.color === okeyDef.color && tile.number === okeyDef.number;
  }

  function effective(tile, okeyDef) {
    if (isOkey(tile, okeyDef)) return { wildcard: true, color: null, number: 0, tile };
    if (tile.isFakeOkey) return { wildcard: false, color: okeyDef.color, number: okeyDef.number, tile };
    return { wildcard: false, color: tile.color, number: tile.number, tile };
  }

  function evaluateSet(tiles, okeyDef) {
    if (!tiles || tiles.length < 3 || tiles.length > 4) return null;
    const eff = tiles.map((t) => effective(t, okeyDef));
    const conc = eff.filter((e) => !e.wildcard);
    if (conc.length === 0) return null;
    const num = conc[0].number;
    const seen = new Set();
    for (const c of conc) {
      if (c.number !== num || seen.has(c.color)) return null;
      seen.add(c.color);
    }
    return { type: 'set', points: num * tiles.length, tiles };
  }

  function evaluateRun(tiles, okeyDef, allowWrap = false) {
    if (!tiles || tiles.length < 3 || tiles.length > 13) return null;
    const eff = tiles.map((t) => effective(t, okeyDef));
    const wildCount = eff.filter((e) => e.wildcard).length;
    const conc = eff.filter((e) => !e.wildcard);
    if (conc.length === 0) return null;
    const color = conc[0].color;
    if (conc.some((c) => c.color !== color)) return null;
    const nums = conc.map((c) => c.number);
    if (new Set(nums).size !== nums.length) return null;

    const len = tiles.length;
    const maxStart = allowWrap ? 14 - len + 1 : 13 - len + 1;
    for (let start = 1; start <= maxStart; start++) {
      const seq = [];
      for (let k = 0; k < len; k++) {
        const v = start + k;
        seq.push(v === 14 ? 1 : v);
      }
      const set = new Set(seq);
      if (nums.every((n) => set.has(n)) && seq.length - conc.length === wildCount) {
        return {
          type: 'run',
          points: seq.reduce((a, b) => a + b, 0),
          tiles
        };
      }
    }
    return null;
  }

  function evaluatePair(tiles, okeyDef) {
    if (!tiles || tiles.length !== 2) return null;
    const a = effective(tiles[0], okeyDef);
    const b = effective(tiles[1], okeyDef);
    if (a.wildcard || b.wildcard) return { type: 'pair', points: 0, tiles };
    if (a.color === b.color && a.number === b.number) return { type: 'pair', points: 0, tiles };
    return null;
  }

  function evaluateGroup(tiles, okeyDef, allowWrap = false) {
    return evaluateSet(tiles, okeyDef) || evaluateRun(tiles, okeyDef, allowWrap);
  }

  function canLayoffTile(meld, tile, okeyDef) {
    if (!meld || !tile || meld.type === 'pair') return false;
    const cand = [...meld.tiles, tile];
    if (meld.type === 'set') return Boolean(evaluateSet(cand, okeyDef));
    if (meld.type === 'run') return Boolean(evaluateRun(cand, okeyDef, false));
    return false;
  }

  // Extract contiguous runs of tiles separated by empty slots on each row of the 2x15 istaka
  function analyzeIstakaMelds(slots, okeyDef, allowWrap = false) {
    const groups = [];
    for (let row = 0; row < 2; row++) {
      const start = row * 15;
      const end = start + 15;
      let current = [];
      let startIdx = -1;
      for (let i = start; i < end; i++) {
        if (slots[i]) {
          if (current.length === 0) startIdx = i;
          current.push(slots[i]);
        } else if (current.length > 0) {
          groups.push({ tiles: current, startSlot: startIdx, endSlot: i - 1 });
          current = [];
          startIdx = -1;
        }
      }
      if (current.length > 0) {
        groups.push({ tiles: current, startSlot: startIdx, endSlot: end - 1 });
      }
    }

    const validMelds = [];
    const validPairs = [];
    const validRanges = [];
    let meldPoints = 0;

    for (const g of groups) {
      const m = evaluateGroup(g.tiles, okeyDef, allowWrap);
      if (m) {
        validMelds.push(m);
        validRanges.push({ startSlot: g.startSlot, endSlot: g.endSlot, kind: m.type, points: m.points });
        meldPoints += m.points;
      } else if (g.tiles.length === 2) {
        const p = evaluatePair(g.tiles, okeyDef);
        if (p) {
          validPairs.push(p);
          validRanges.push({ startSlot: g.startSlot, endSlot: g.endSlot, kind: 'pair', points: 0 });
        }
      }
    }

    return {
      allContiguous: groups.map((g) => g.tiles),
      validMelds,
      validPairs,
      validRanges,
      meldPoints
    };
  }

  // Smart sort into 2x15 slots: runs & sets (including wildcard-assisted 3-tile melds)
  function smartSortRunsSets(hand, okeyDef, allowWrap = true) {
    const remaining = [...hand];
    const effMap = new Map(remaining.map((t) => [t.id, effective(t, okeyDef)]));
    const wilds = remaining.filter((t) => effMap.get(t.id).wildcard);
    const concretes = remaining.filter((t) => !effMap.get(t.id).wildcard);

    const used = new Set();
    const groups = [];
    const colors = ['red', 'black', 'blue', 'yellow'];

    // 1. Pure Runs per color (including 12-13-1 wrap in Classic)
    for (const col of colors) {
      const ofColor = concretes
        .filter((t) => !used.has(t.id) && effMap.get(t.id).color === col)
        .sort((a, b) => effMap.get(a.id).number - effMap.get(b.id).number);

      const byNum = new Map();
      for (const t of ofColor) {
        const n = effMap.get(t.id).number;
        if (!byNum.has(n)) byNum.set(n, t);
      }

      let run = [];
      const limit = allowWrap ? 14 : 13;
      for (let n = 1; n <= limit; n++) {
        const val = n === 14 ? 1 : n;
        if (byNum.has(val) && !used.has(byNum.get(val).id)) {
          run.push(byNum.get(val));
        } else {
          if (run.length >= 3) {
            groups.push(run);
            run.forEach((x) => used.add(x.id));
          }
          run = [];
        }
      }
      if (run.length >= 3) {
        groups.push(run);
        run.forEach((x) => used.add(x.id));
      }
    }

    // 2. Pure Sets by number
    for (let n = 13; n >= 1; n--) {
      const ofNum = concretes.filter((t) => !used.has(t.id) && effMap.get(t.id).number === n);
      const distinct = [];
      const seenCol = new Set();
      for (const t of ofNum) {
        const c = effMap.get(t.id).color;
        if (!seenCol.has(c)) {
          seenCol.add(c);
          distinct.push(t);
        }
      }
      if (distinct.length >= 3) {
        groups.push(distinct);
        distinct.forEach((x) => used.add(x.id));
      }
    }

    // 3. Use any Okey wildcards to complete 2-tile near-runs or near-sets
    const unusedWilds = [...wilds];
    if (unusedWilds.length > 0) {
      for (const col of colors) {
        if (unusedWilds.length === 0) break;
        const leftCol = concretes
          .filter((t) => !used.has(t.id) && effMap.get(t.id).color === col)
          .sort((a, b) => effMap.get(a.id).number - effMap.get(b.id).number);
        for (let i = 0; i < leftCol.length - 1 && unusedWilds.length > 0; i++) {
          const a = leftCol[i];
          const b = leftCol[i + 1];
          if (used.has(a.id) || used.has(b.id)) continue;
          const na = effMap.get(a.id).number;
          const nb = effMap.get(b.id).number;
          if (nb - na === 1) {
            const w = unusedWilds.pop();
            groups.push([a, b, w]);
            used.add(a.id);
            used.add(b.id);
          } else if (nb - na === 2) {
            const w = unusedWilds.pop();
            groups.push([a, w, b]);
            used.add(a.id);
            used.add(b.id);
          }
        }
      }
      for (let n = 13; n >= 1 && unusedWilds.length > 0; n--) {
        const ofNum = concretes.filter((t) => !used.has(t.id) && effMap.get(t.id).number === n);
        const distinct = [];
        const seenCol = new Set();
        for (const t of ofNum) {
          const c = effMap.get(t.id).color;
          if (!seenCol.has(c)) {
            seenCol.add(c);
            distinct.push(t);
          }
        }
        if (distinct.length === 2) {
          const w = unusedWilds.pop();
          groups.push([distinct[0], distinct[1], w]);
          distinct.forEach((x) => used.add(x.id));
        }
      }
    }

    // 4. Leftover tiles sorted cleanly
    const leftovers = concretes
      .filter((t) => !used.has(t.id))
      .sort((a, b) => {
        const ea = effMap.get(a.id);
        const eb = effMap.get(b.id);
        if (ea.color !== eb.color) return ea.color.localeCompare(eb.color);
        return ea.number - eb.number;
      });

    return layoutGroupsIntoSlots(groups, [...unusedWilds, ...leftovers]);
  }

  function smartSortPairs(hand, okeyDef) {
    const effMap = new Map(hand.map((t) => [t.id, effective(t, okeyDef)]));
    const wilds = hand.filter((t) => effMap.get(t.id).wildcard);
    const concretes = hand.filter((t) => !effMap.get(t.id).wildcard);

    const buckets = new Map();
    for (const t of concretes) {
      const e = effMap.get(t.id);
      const key = `${e.color}:${e.number}`;
      if (!buckets.has(key)) buckets.set(key, []);
      buckets.get(key).push(t);
    }

    const groups = [];
    const singles = [];
    for (const list of buckets.values()) {
      while (list.length >= 2) {
        groups.push([list.pop(), list.pop()]);
      }
      if (list.length === 1) singles.push(list[0]);
    }
    singles.sort((a, b) => effMap.get(a.id).number - effMap.get(b.id).number);

    return layoutGroupsIntoSlots(groups, [...wilds, ...singles]);
  }

  function layoutGroupsIntoSlots(groups, leftovers) {
    const slots = new Array(TOTAL_SLOTS).fill(null);
    let row = 0;
    let col = 0;

    for (const grp of groups) {
      if (col + grp.length > 15) {
        row++;
        col = 0;
      }
      if (row >= 2) break;
      for (const tile of grp) {
        slots[row * 15 + col] = tile;
        col++;
      }
      col++;
      if (col >= 15) {
        row++;
        col = 0;
      }
    }

    let idx = row * 15 + col;
    if (idx < 15 && leftovers.length > 0 && 15 - idx < leftovers.length && leftovers.length <= 15) {
      idx = 15;
    }
    const overflow = [];
    for (const t of leftovers) {
      while (idx < TOTAL_SLOTS && slots[idx] !== null) idx++;
      if (idx < TOTAL_SLOTS) {
        slots[idx++] = t;
      } else {
        overflow.push(t);
      }
    }
    for (const t of overflow) {
      const empty = slots.findIndex((s) => s === null);
      if (empty !== -1) slots[empty] = t;
    }
    return slots;
  }

  window.OkeyClientRules = {
    TOTAL_SLOTS,
    isOkey,
    evaluateGroup,
    evaluatePair,
    canLayoffTile,
    analyzeIstakaMelds,
    smartSortRunsSets,
    smartSortPairs
  };
})();

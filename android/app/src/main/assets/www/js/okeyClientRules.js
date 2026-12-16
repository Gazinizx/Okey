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

  function evaluateRun(tiles, okeyDef) {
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
    for (let start = 1; start <= 14 - len + 1; start++) {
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

  function evaluateGroup(tiles, okeyDef) {
    return evaluateSet(tiles, okeyDef) || evaluateRun(tiles, okeyDef);
  }

  // Extract contiguous runs of tiles separated by empty slots on each row of the 2x15 istaka
  function analyzeIstakaMelds(slots, okeyDef) {
    const groups = [];
    for (let row = 0; row < 2; row++) {
      const start = row * 15;
      const end = start + 15;
      let current = [];
      for (let i = start; i < end; i++) {
        if (slots[i]) {
          current.push(slots[i]);
        } else if (current.length > 0) {
          groups.push(current);
          current = [];
        }
      }
      if (current.length > 0) groups.push(current);
    }

    const validMelds = [];
    const validPairs = [];
    let meldPoints = 0;

    for (const g of groups) {
      const m = evaluateGroup(g, okeyDef);
      if (m) {
        validMelds.push(m);
        meldPoints += m.points;
      } else if (g.length === 2) {
        const p = evaluatePair(g, okeyDef);
        if (p) validPairs.push(p);
      }
    }

    return {
      allContiguous: groups,
      validMelds,
      validPairs,
      meldPoints
    };
  }

  // Smart sort into 2x15 slots: runs & sets first, separated by 1 empty slot, leftovers at end
  function smartSortRunsSets(hand, okeyDef) {
    const remaining = [...hand];
    const effMap = new Map(remaining.map((t) => [t.id, effective(t, okeyDef)]));
    const wilds = remaining.filter((t) => effMap.get(t.id).wildcard);
    const concretes = remaining.filter((t) => !effMap.get(t.id).wildcard);

    const used = new Set();
    const groups = [];

    // 1. Find Runs per color
    const colors = ['red', 'black', 'blue', 'yellow'];
    for (const col of colors) {
      const ofColor = concretes
        .filter((t) => !used.has(t.id) && effMap.get(t.id).color === col)
        .sort((a, b) => effMap.get(a.id).number - effMap.get(b.id).number);

      // Deduplicate numbers in one pass to build longest runs
      const byNum = new Map();
      for (const t of ofColor) {
        const n = effMap.get(t.id).number;
        if (!byNum.has(n)) byNum.set(n, t);
      }

      let run = [];
      for (let n = 1; n <= 13; n++) {
        if (byNum.has(n) && !used.has(byNum.get(n).id)) {
          run.push(byNum.get(n));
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

    // 2. Find Sets by number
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

    // 3. Leftover tiles sorted by color & number, wildcards at the very front of row 2 or end
    const leftovers = concretes
      .filter((t) => !used.has(t.id))
      .sort((a, b) => {
        const ea = effMap.get(a.id);
        const eb = effMap.get(b.id);
        if (ea.color !== eb.color) return ea.color.localeCompare(eb.color);
        return ea.number - eb.number;
      });

    return layoutGroupsIntoSlots(groups, [...wilds, ...leftovers]);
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
      col++; // leave 1 gap
      if (col >= 15) {
        row++;
        col = 0;
      }
    }

    // Place leftovers starting from current cursor or row 1 if convenient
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
    // Fill any earlier gaps if overflow remains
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
    analyzeIstakaMelds,
    smartSortRunsSets,
    smartSortPairs
  };
})();

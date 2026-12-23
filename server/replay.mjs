import assert from 'node:assert/strict';
import {createInterface} from 'node:readline';

globalThis.self = globalThis;
await import('./engine.js');
const rounds = Number(process.argv[2] ?? 100);
const counts = [0, 0];
let actions = 0;
for await (const line of createInterface({input:process.stdin})) {
  const game = JSON.parse(line);
  let state = game.initial;
  const mode = Number(state.classic);
  assert.equal(game.seed, counts[mode]++);
  const tag = 'classic=' + state.classic + ' seed=' + game.seed;
  for (const [i, move] of game.moves.entries()) {
    const {p,action,ids,error} = move;
    const label = tag + ' move=' + i + ' ' + action;
    const result = JSON.parse(globalThis.okeyMove(JSON.stringify({state,p,action,ids})));
    assert.equal(result.error, error, label);
    if (error !== null) assert.deepEqual(result.state, state, label);
    state = result.state;
    assert.deepEqual(state, JSON.parse(move.after), label);
    assert.equal(result.view.deck, state.deck.length, label);
    for (const [seat,hand] of state.hands.entries()) {
      assert.deepEqual(result.view.hands[seat], seat === p ? hand : hand.length, label);
    }
    actions++;
  }
  assert.deepEqual(state, game.final, tag);
}
assert.deepEqual(counts, [rounds, rounds]);
console.log('Dart/JS parity OK:', rounds*2, 'games,', actions, 'actions');

import {relative,join} from "node:path";
import {readFileSync, readdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const sources = JSON.parse(readFileSync('.agents/sources.json','utf8'));
const root = '.agents/skills/';
for (const [name, {files}] of Object.entries(sources)) {
  const dir = root + name + '/';
  const found = readdirSync(dir,{recursive:true,withFileTypes:true})
    .filter(f=>f.isFile()).map(f=>relative(dir, join(f.parentPath, f.name))).sort();
  assert.deepEqual(found,Object.keys(files).sort(),name);
  for (const [file,expected] of Object.entries(files)) {
    const actual = createHash('sha256').update(readFileSync(dir+file)).digest('hex');
    assert.equal(actual,expected,dir+file);
  }
}
console.log(Object.keys(sources).length,'upstream skill snapshots verified');

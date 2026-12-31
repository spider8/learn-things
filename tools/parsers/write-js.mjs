// Writes a file of Resources/parsers/js and applies to it the English translation of the messages
// the runtime shows (tools/parsers/bilingual/<arquivo>.patch). The original only speaks Portuguese;
// the patch adds the English branch, chosen at run time by __LANG or Engine.setLang. If the
// original changes and the patch doesn't fit, the patch fails and nothing is left half done.
//
// To change a message: edit Resources/parsers/js/<arquivo> and regenerate the patch with
//   node tools/parsers/write-js.mjs --diff <arquivo>
import { writeFileSync, existsSync, mkdtempSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';

// The tools live in tools/parsers; the course content, in Resources/parsers.
const tools = dirname(fileURLToPath(import.meta.url));
const course = join(tools, '../../Resources/parsers');

export function writeJs(name, original) {
  // --diff mode: only saves the original, without touching the file being edited.
  if (process.env.ORIGINAL_JS_DIR) {
    writeFileSync(join(process.env.ORIGINAL_JS_DIR, name), original);
    return;
  }
  const target = join(course, 'js', name);
  writeFileSync(target, original);
  const patch = join(tools, 'bilingual', name + '.patch');
  if (existsSync(patch)) execFileSync('patch', ['-s', '--no-backup-if-mismatch', target, patch], { stdio: 'inherit' });
}

// `--diff <arquivo>`: remakes the patch by comparing the extracted original with the current file.
if (process.argv[2] === '--diff') {
  const name = process.argv[3];
  const extractor = name === 'guide-engine.js' ? 'extract-guide.mjs' : 'extract-playground.mjs';
  const scratch = mkdtempSync(join(tmpdir(), 'parsers-js-'));
  execFileSync('node', [join(tools, extractor)], { stdio: 'inherit', env: { ...process.env, ORIGINAL_JS_DIR: scratch } });
  const out = join(tools, 'bilingual', name + '.patch');
  try {
    execFileSync('diff', ['-u', '--label', 'a/' + name, '--label', 'b/' + name, join(scratch, name), join(course, 'js', name)]);
    console.log(`${name}: igual ao original, nenhum patch`);
  } catch (e) {
    if (e.status !== 1) throw e;
    writeFileSync(out, e.stdout);
    console.log(`gravado ${out}`);
  }
}

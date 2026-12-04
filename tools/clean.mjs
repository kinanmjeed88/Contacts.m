/** Cross-platform build-directory cleanup used by npm scripts (Windows & POSIX). */
import fs from 'node:fs';
import path from 'node:path';

const ALLOWED_DIRS = new Set(['dist', 'dist-electron', 'release', 'dev-dist']);
const targets = process.argv.slice(2);

for (const target of targets) {
  if (!ALLOWED_DIRS.has(target)) {
    console.error(`Refusing to remove unexpected path: ${target}`);
    process.exit(1);
  }
  fs.rmSync(path.resolve(process.cwd(), target), { recursive: true, force: true });
}

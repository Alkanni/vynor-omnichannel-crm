// Render with Mermaid CLI 11.12.0 installed outside application dependencies.
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
const root = fileURLToPath(new URL('../../', import.meta.url));
const folder = path.join(root, 'docs/architecture/diagrams');
const outputFolder = process.argv[2] ? path.resolve(process.argv[2]) : folder;
mkdirSync(outputFolder, { recursive: true });
const hash = p => createHash('sha256').update(readFileSync(p)).digest('hex');
const receipts = {};
for (const name of readdirSync(folder).filter(n => n.endsWith('.mmd')).sort()) {
  const input = path.join(folder, name);
  const output = path.join(outputFolder, name.replace(/\.mmd$/, '.svg'));
  const args = ['-i', input, '-o', output, '-c', path.join(root, 'scripts/architecture/mermaid.json'), '-b', 'white'];
  if (process.env.PUPPETEER_CONFIG) args.push('-p', process.env.PUPPETEER_CONFIG);
  const result = spawnSync(process.env.MERMAID_CLI || 'mmdc', args, { stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status || 1);
  receipts[name] = { source_sha256: hash(input), svg_sha256: hash(output), config_sha256: hash(path.join(root, 'scripts/architecture/mermaid.json')) };
}
writeFileSync(path.join(outputFolder, 'rendered.json'), JSON.stringify(receipts, null, 2) + '\n');
console.log(`Rendered ${Object.keys(receipts).length} diagrams; visually inspect before committing.`);

// Node built-ins only. No host mounts, exposed ports or existing databases.
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, readFileSync, copyFileSync, rmSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import assert from 'node:assert/strict';
import { setTimeout as wait } from 'node:timers/promises';

process.chdir(fileURLToPath(new URL('../', import.meta.url)));
const args = process.argv.slice(2);
assert(!args.length || (args.length === 1 && args[0] === '--access'), 'Use node migration/run.mjs [--access]');
const temp = mkdtempSync(join(tmpdir(), 'fish-demo-'));
const work = join(temp, 'demo');
const exportsDir = join(work, 'migration', 'exports');
const docker = (...args) => execFileSync('docker', args, {encoding:'utf8'}).trim();
let id;
try {
  mkdirSync(exportsDir, {recursive:true});
  if (args.length) {
    execFileSync('pwsh', ['-NoProfile','-File','migration/access.ps1','-OutputDir',temp], {stdio:'inherit'});
  }
  const csv = name => readFileSync(name,'utf8').replaceAll('\r\n','\n').trimEnd();
  for (const name of ['Handling.csv','Antenna.csv','StationDay.csv']) {
    const ref = join('migration','exports',name);
    const source = args.length ? join(temp,name) : ref;
    assert.equal(csv(source), csv(ref), 'Access round trip failed for '+name);
    copyFileSync(source, join(exportsDir,name));
  }
  console.log(args.length ? 'Access round trip passed for all three tables' : 'Using synthetic CSV exports');
  for (const name of ['schema.sql','verify.sql','expected.csv','fish.csv','tags.csv',
    'captures.csv','lab.csv','reads.csv','coverage.csv','migration/migrate.sql','migration/compare.sql']) {
    copyFileSync(name,join(work,name));
  }
  id = docker('run','--rm','-d','--network','none','-e','POSTGRES_HOST_AUTH_METHOD=trust','postgres:16-alpine');
  assert.match(id,/^[0-9a-f]{64}$/);
  docker('cp',work,id+':/demo');
  // Wait for the final server, not the temporary init server.
  for (let n=0; ; n++) {
    if (spawnSync('docker',['exec',id,'pg_isready','-h','127.0.0.1','-U','postgres']).status===0) break;
    if (n===45) throw Error('PostgreSQL startup timed out');
    await wait(1000);
  }
  const psql = ['exec','-w','/demo',id,'psql','-X','-U','postgres','-v','ON_ERROR_STOP=1','-q'];
  const bad = spawnSync('docker',[...psql,'-v','break_report=1','-f','migration/migrate.sql'],{encoding:'utf8'});
  if (bad.status !== 3 || !bad.stderr.includes('Daily report mismatch')) throw Error(bad.stderr || 'Expected mismatch');
  assert.equal(docker(...psql,'-Atc',"SELECT to_regnamespace('fish_example') IS NULL"),'t');
  console.log('Negative control passed. False zero rejected and schema rolled back.');
  console.log(docker(...psql,'-f','migration/migrate.sql'));
  console.log(docker(...psql,'-f','verify.sql'));
  console.log('All six tables match. Four site-days reconciled. Three distinct fish.');
} finally {
  try { if (id) docker('rm','-f','-v',id); }
  finally { rmSync(temp,{recursive:true,force:true}); }
}

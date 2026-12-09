import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const errors = [];
function walk(dir, ext) {
  return fs.readdirSync(dir,{withFileTypes:true}).flatMap(entry=>{
    const full=path.join(dir,entry.name);
    return entry.isDirectory()?walk(full,ext):(ext.some(x=>entry.name.endsWith(x))?[full]:[]);
  });
}
const jsFiles=walk(path.join(root,'js'),['.js']).concat([path.join(root,'sw.js')]);
for(const file of jsFiles){
  const result=spawnSync(process.execPath,['--check',file],{encoding:'utf8'});
  if(result.status!==0)errors.push(`${path.relative(root,file)} syntax: ${result.stderr||result.stdout}`);
  const source=fs.readFileSync(file,'utf8');
  for(const match of source.matchAll(/from\s*["'](\.[^"']+)["']|import\s*\(["'](\.[^"']+)["']\)/g)){
    const spec=match[1]||match[2];const target=path.resolve(path.dirname(file),spec);
    if(!fs.existsSync(target))errors.push(`${path.relative(root,file)} missing import ${spec}`);
  }
}
const index=fs.readFileSync(path.join(root,'index.html'),'utf8');
for(const match of index.matchAll(/(?:src|href)="(?!https?:|#)([^"?]+)"/g)){
  const target=path.resolve(root,match[1].replace(/^\//,''));
  if(!fs.existsSync(target))errors.push(`index.html missing asset ${match[1]}`);
}
const migrations=walk(path.join(root,'supabase/migrations'),['.sql']);
if(!migrations.some(f=>path.basename(f).startsWith('001_')))errors.push('missing core migration 001');
if(!migrations.some(f=>path.basename(f).startsWith('026_')))errors.push('missing expansion migration 026');
const app=fs.readFileSync(path.join(root,'js/app.js'),'utf8');
if(!app.includes('renderFeatureCenter'))errors.push('feature center is not wired into app.js');
if(!fs.existsSync(path.join(root,'js/app.js')))errors.push('main app entry point is missing');
const secretPatterns=[/sb_secret_[A-Za-z0-9_-]{12,}/,/sk-[A-Za-z0-9]{20,}/,/SUPABASE_SERVICE_ROLE_KEY\s*[:=]\s*[\"'][^\"']+/];
for(const file of walk(path.join(root,'js'),['.js'])){
  const source=fs.readFileSync(file,'utf8');
  for(const pattern of secretPatterns)if(pattern.test(source))errors.push(`${path.relative(root,file)} appears to contain a server credential`);
}
if(errors.length){console.error(`Verification failed (${errors.length} issue(s))`);for(const e of errors)console.error(`- ${e}`);process.exit(1);}
console.log(`Verification passed: ${jsFiles.length} JavaScript files syntax-checked; local imports and index assets resolved; ${migrations.length} SQL migrations present; no server secrets found in frontend modules.`);

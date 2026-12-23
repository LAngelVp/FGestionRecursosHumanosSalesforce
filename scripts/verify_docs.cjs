const fs=require('node:fs');
const path=require('node:path');
const os=require('node:os');
const http=require('node:http');
const {execFile,execFileSync}=require('node:child_process');
const {promisify}=require('node:util');
const assert=require('node:assert/strict');
const root=path.resolve(__dirname,'..'), docs=path.join(root,'docs');
const directories=dir=>fs.existsSync(dir)?fs.readdirSync(dir,{withFileTypes:true}).filter(x=>x.isDirectory()).map(x=>path.join(dir,x.name)):[];
function markdown(){
    const globalRoot=path.join(process.env.APPDATA||os.homedir(),'npm','node_modules');
    return require(process.env.HR_MARKED_MODULE||require.resolve('marked',{paths:[root,path.join(globalRoot,'@salesforce','cli')]})).marked;
}
function readDocs(lexer){
    const parsed=new Map(),diagrams=[];
    for(const relative of fs.readdirSync(docs,{recursive:true}).filter(p=>p.endsWith('.md'))){const file=path.join(docs,relative),source=fs.readFileSync(file,'utf8'),tokens=lexer.lexer(source),anchors=new Set(),links=[];
        lexer.walkTokens(tokens,token=>{
            if(token.type==='heading'){const slug=token.text.replace(/[`*_]/g,'').toLowerCase().replace(/[^\p{L}\p{M}\p{N}\s-]/gu,'').replace(/\s/g,'-');let id=slug,count=0;while(anchors.has(id))id=slug+'-'+(++count);anchors.add(id);}
            if(token.type==='link'||token.type==='image')links.push(token.href);
            if(token.type==='code'&&token.lang?.trim()==='mermaid')diagrams.push({source:token.text,file:relative.replaceAll('\\','/'),line:source.slice(0,source.indexOf(token.raw)).split('\n').length});
        });parsed.set(file,{source,tokens,anchors,links});}
    return {parsed,diagrams};
}
function checkLinks(parsed){let total=0;for(const [file,doc] of parsed)for(const href of doc.links){if(/^(?:[a-z][\w+.-]*:|\/\/)/i.test(href))continue;const [location,anchor]=href.split('#');const target=location?path.resolve(path.dirname(file),decodeURIComponent(location)):file;assert.ok(target===root||target.startsWith(root+path.sep),`Fuera del repositorio: ${file} -> ${href}`);assert.ok(fs.existsSync(target),`Enlace inexistente: ${file} -> ${href}`);if(anchor&&parsed.has(target))assert.ok(parsed.get(target).anchors.has(decodeURIComponent(anchor)),`Ancla inexistente: ${file} -> ${href}`);total++;}return total;}
function checkInventory(parsed){
    const {counts,objects,bundles}=JSON.parse(execFileSync(process.env.PYTHON||'python',['-B','scripts/metadata/inventory.py'],{cwd:root,encoding:'utf8'}));
    const table=parsed.get(path.join(docs,'AS-IS.md')).tokens.find(t=>t.type==='table'&&t.header[0].text==='Métrica en fuente');assert.ok(table,'Falta inventario AS-IS');const actual=Object.fromEntries(table.rows.map(row=>[row[0].text,Number(row[1].text)]));assert.deepEqual(actual,counts);
    const external=parsed.get(path.join(docs,'EXPEDIENTE_REVISION_EXTERNA.md')).source;
    for(const name of [...objects,...bundles])assert.ok(external.includes('`'+name+'`'),`Falta en expediente: ${name}`);
    const staged=JSON.parse(execFileSync(process.env.PYTHON||'python',['-B','scripts/metadata/production_source.py'],{cwd:root,encoding:'utf8'}));assert.ok(staged.archivosFuente>0&&staged.fixturesExcluidos>0);console.log(`Raíz 2GP sin demo: ${staged.archivosFuente} archivos de fuente, ${staged.fixturesExcluidos} fixtures excluidos.`);
}
function tools(){
    const vs=path.join(process.env.ProgramFiles||'','Microsoft VS Code');const suffix='resources/app/extensions/mermaid-markdown-features/markdown-preview-out';
    const assets=[process.env.HR_MERMAID_ASSETS,path.join(vs,suffix),...directories(vs).map(p=>path.join(p,suffix))].find(p=>p&&fs.existsSync(path.join(p,'index.js')));
    const cache=process.env.PLAYWRIGHT_BROWSERS_PATH||path.join(process.env.LOCALAPPDATA||os.homedir(),'ms-playwright');const headless=directories(cache).filter(dir=>path.basename(dir).startsWith('chromium_headless_shell')).reverse().flatMap(dir=>fs.readdirSync(dir,{recursive:true}).filter(name=>/^(?:headless_shell|chrome-headless-shell)(?:\.exe)?$/.test(path.basename(name))).map(file=>path.join(dir,file)));
    const browser=[process.env.HR_DOC_BROWSER,...headless,path.join(process.env.ProgramFiles||'','Google/Chrome/Application/chrome.exe')].find(p=>p&&fs.existsSync(p));
    assert.ok(assets&&browser,'Configura HR_MERMAID_ASSETS y HR_DOC_BROWSER con instalaciones locales autorizadas.');return {assets,browser};
}
async function checkDiagrams(diagrams){
    const {assets,browser}=tools();const names=new Set(fs.readdirSync(assets).filter(n=>n.endsWith('.js')));const modules={};
    for(const [kind,prefix] of Object.entries({flowchart:'flowDiagram-',erDiagram:'erDiagram-',sequenceDiagram:'sequenceDiagram-'})){modules[kind]=[...names].find(n=>n.startsWith(prefix));assert.ok(modules[kind],kind);}
    const js=`const docs=${JSON.stringify(diagrams)},modules=${JSON.stringify(modules)};let current;try{for(const entry of docs){current=entry;const kind=entry.source.trim().split(/\\s+/)[0];if(!modules[kind])throw Error('Tipo de diagrama no soportado: '+kind);const {diagram}=await import('/assets/'+modules[kind]);const parser=diagram.parser.parser||diagram.parser,db=diagram.db;db.clear?.();parser.yy=db;await parser.parse(entry.source+'\\n');}document.querySelector('output').textContent='OK:'+docs.length;}catch(error){document.querySelector('output').textContent='ERROR '+current.file+':'+current.line+' '+error.message;}`;
    const server=http.createServer((req,res)=>{res.setHeader('Content-Security-Policy',"default-src 'none'; script-src 'self'; connect-src 'self'");
        if(req.url==='/'){res.setHeader('Content-Type','text/html; charset=utf-8');res.end('<!doctype html><meta charset="utf-8"><output>WAIT</output><script type="module" src="/check.js"></script>');}
        else if(req.url==='/check.js'){res.setHeader('Content-Type','text/javascript; charset=utf-8');res.end(js);}
        else if(req.url.startsWith('/assets/')&&names.has(req.url.slice(8))){res.setHeader('Content-Type','text/javascript');fs.createReadStream(path.join(assets,req.url.slice(8))).pipe(res);}
        else{res.writeHead(404);res.end();}});
    const profile=fs.mkdtempSync(path.join(os.tmpdir(),'hr-mermaid-'));
    try{await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(0,'127.0.0.1',resolve);});const address=`http://127.0.0.1:${server.address().port}/`;
        const {stdout}=await promisify(execFile)(browser,['--headless','--disable-background-networking','--disable-sync','--no-first-run','--no-default-browser-check','--user-data-dir='+profile,'--virtual-time-budget=30000','--dump-dom',address],{timeout:90000,maxBuffer:4*1024*1024,windowsHide:true});
        const output=stdout.match(/<output>([\s\S]*?)<\/output>/)?.[1];assert.equal(output,'OK:'+diagrams.length,'Parser Mermaid: '+String(output).slice(0,750));
    }finally{server.closeAllConnections();await new Promise(resolve=>server.close(resolve));fs.rmSync(profile,{recursive:true,force:true,maxRetries:3});}
}
async function main(){const {parsed,diagrams}=readDocs(markdown());const diagramsOnly=process.argv.includes('--diagrams');if(!diagramsOnly){checkInventory(parsed);console.log(`${parsed.size} documentos, ${checkLinks(parsed)} enlaces locales e inventario verificados.`);}await checkDiagrams(diagrams);console.log(`${diagrams.length} bloques aceptados por los parsers Mermaid en Chromium local.`);}
main().catch(error=>{console.error(error.message);process.exitCode=1;});
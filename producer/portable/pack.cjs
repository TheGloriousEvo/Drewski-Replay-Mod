const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {pack}=require('./lib/direct.cjs');
function options(args) {
  const files=[],dirs=[],opts={};
  for(let i=0;i<args.length;i++){
    const v=args[i];if(!v.startsWith('--'))files.push(v);
    else if(v==='--verify-only')opts.verifyOnly=true;
    else if(['--out','--bank-dir','--threads','--all','--report'].includes(v)){
      const next=args[++i];assert(next && !next.startsWith('--'),'Missing argument for '+v);
      if(v==='--all')dirs.push(next);
      else if(v==='--threads'){opts.threads=Number(next);assert(Number.isInteger(opts.threads)&&opts.threads>=1&&opts.threads<=32);}
      else opts[{'--out':'dir','--bank-dir':'bankDir','--report':'report'}[v]]=next;
    }else throw new Error('Unknown option '+v);
  }
  const fromDir = dirs.flatMap(d=>fs.readdirSync(d).filter(n=>n.toLowerCase().endsWith('.pbo')).sort().map(n=>path.join(d,n)));
  return {opts,jobs:[...files.map(f=>[f,false]),...fromDir.map(f=>[f,true])]};
}
async function main(args){
  if(!args.length||args.includes('--help')){console.log('Pack replay.pbo [more.pbo] [--out directory] [--bank-dir directory] [--threads 6] [--report report.json]\nUse --all directory for an entire set or --verify-only to recheck previous outputs. Existing outputs are protected.');return;}
  const {opts,jobs}=options(args),records=[];
  for(const [f,group] of jobs) {
    console.log('Packing '+path.basename(f));
    try {
      const result=await pack(f,opts);
      records.push(result);
      const folder=opts.dir||path.join(path.dirname(f),'Portable replays');
      console.log('Verified '+result.bytes+' bytes in '+path.resolve(folder,result.file));
    }
    catch(error){const skip=group && error.code==='OTHER_LAYOUT';const failure={file:path.basename(f),[skip?'skipped':'error']:error.message};records.push(failure);console.error(JSON.stringify(failure));if(!skip)process.exitCode=1;}
    if(opts.report)fs.writeFileSync(opts.report,JSON.stringify(records,null,2));
  }
}

if(require.main===module)main(process.argv.slice(2)).catch(error=>{console.error(error.message);process.exitCode=1;});


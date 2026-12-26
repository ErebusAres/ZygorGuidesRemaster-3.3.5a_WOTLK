// Build a fresh, isolated AddOns tree. Never write to an installed client.
import fs from "node:fs";
import path from "node:path";
import {createHash} from "node:crypto";
import {fileURLToPath} from "node:url";
import {execFileSync} from "node:child_process";
const root=fileURLToPath(new URL("../../",import.meta.url));
const core="ZygorGuidesViewerRM";
const input=path.join(root,core);
const out=path.join(root,"candidate");
const tree=path.join(out,"AddOns");
const hash=b=>createHash("sha256").update(b).digest("hex");
const read=f=>fs.readFileSync(path.join(input,f),"utf8").replace(/^\uFEFF/,"").replace(/\r\n/g,"\n");
const norm=f=>path.posix.normalize(f.replaceAll("\\","/"));
const tracked=execFileSync("git",["ls-files","-z","--",core],{cwd:root,encoding:"utf8"}).split("\0").filter(Boolean).map(f=>f.slice(core.length+1));
const names=new Map(tracked.map(f=>[f.toLowerCase(),f]));
const manifest={files:{},modules:{},items:0,guides:0,bodyBytes:0};
const slash=f=>f.replaceAll("/","\\");
const addon=id=>id?core+"_"+id:core;
const entries=new Map();
const q=JSON.stringify;
function emit(id,file,data) {
  const rel=addon(id)+"/"+file;
  if(file.includes("..") || path.isAbsolute(file)) throw Error(file);
  if(manifest.files[rel]) {
    if(manifest.files[rel]!==hash(data)) throw Error("collision "+rel);
    return;
  }
  manifest.files[rel]=hash(data);
  if(!process.argv.includes("--verify")) {
    const dest=path.join(tree,rel);
    fs.mkdirSync(path.dirname(dest),{recursive:true});
    fs.writeFileSync(dest,data,{flag:"wx"});
  }
}
if(!process.argv.includes("--verify")) fs.mkdirSync(out); // refuse an existing output, including symlinks
function add(id,file,data) {
  if(!entries.has(id)) entries.set(id,[]);
  entries.get(id).push(slash(file));
  if(data!==undefined) emit(id,file,data);
  else copy(id,file);
}
const xml=s=>[...s.replace(/<!--[\s\S]*?-->/g,"").matchAll(/<(?:Include|Script)\b[^>]*?\bfile\s*=\s*["']([^"']+)["']/gi)].map(m=>norm(m[1]));
function copy(id,file) {
  if(manifest.files[addon(id)+"/"+file]) return;
  const src=names.get(file.toLowerCase());
  if(!src && /^ZygorTalentAdvisor\/Builds\/build\d\d\.lua$/i.test(file)) {
    emit(id,file,"-- Optional user build slot\n");
    return;
  }
  if(!src) throw Error("Missing reference: "+file);
  emit(id,file,fs.readFileSync(path.join(input,src)));
  if(file.endsWith(".xml")) for(const child of xml(read(src))) copy(id,norm(path.posix.dirname(file)+"/"+child));
}
for(const file of tracked) if(!/\.(lua|xml|toc)$/i.test(file)) copy("",file);
add("","Core.lua",fs.readFileSync(path.join(root,"tools/modules/Core.lua")));
const toc=read(core+".toc").split("\n");
for(const line of toc.filter(l=>/^[^#\s]/.test(l))) {
  const f=norm(line.trim()).replace(/^libs\//i,"Libs/");
  if(["files.xml","Guides/Autoload.xml"].includes(f)) continue;
  if(f==="Bindings.xml") {copy("",f);continue;}
  add(/^Libs\/Lib(?:Rover|Taxi)-/.test(f)?"Travel":"Runtime",f);
}
for(const f of xml(read("files.xml"))) {
  if(f==="ZygorItemDB.lua") continue;
  const id=/^(?:Item-|Code-WOTLK\/|Data-WOTLK\/|Zygor(?:Quest|Boss)LootDB|Dungeons\.lua)/.test(f)?"Gear":
    /^(?:TalentAdvisorCompat|ZygorTalentAdvisor\/)/.test(f)?"Talents":
    /^(Pointer\.lua|PointerMarkerTemplates|MapCoords|Foglight)/.test(f)?"Travel":
    /^(?:TargetPreview|QuestAutoAccept|GuideMenuHover)/.test(f)?"Guides":
    f.startsWith("GoldUI/")?"Gold":"Runtime";
  add(id,f);
}
const packs={Leveling:"Leveling",Dailies:"Dailies",Dungeons:"Dungeons and gear",GoldRoutes:"Gold routes",
  Professions:"Professions",Achievements:"Achievements",Extras:"Events, collections and other guides"};
const chunks={};
const files=xml(read("Guides/Autoload.xml"));
const catalog=[];
for(const rel of files) {
  const file="Guides/"+rel;
  if(!names.has(file.toLowerCase()) && /^Guide\d\d\.lua$/.test(rel)) {
    add("Guides",file,"-- Optional user guide slot\n");
    continue;
  }
  const src=read(file);
  const dir=rel.replace(/^Retail\//,"").split("/")[0];
  const pack=dir==="Gold"?"GoldRoutes":Object.hasOwn(packs,dir)?dir:"Extras";
  const shared=/^(?:ZygorIncludes|Retail\/(?:RetailCompat|Includes\/)|Guide\d\d\.lua)/.test(rel);
  if(shared){add("Guides",file);continue;}
  const bodies=chunks[pack]??=[];
  // Keep Lua guards, metadata, and registration order. Only long string
  // literals in the final argument of a RegisterGuide call become references.
  const stub=src.replace(/(:RegisterGuide\s*\(\s*"(?:\\.|[^"\\])*"\s*,\s*(?:\{(?:(?!:RegisterGuide\s*\()[\s\S])*?\}\s*,\s*)?)(\[(=*)\[([\s\S]*?)\]\3\])(?=\s*\))/g,
    (_,head,literal,equals,body)=>{
      const step=body.search(/^[ \t]*step(?:\s|\/\/|$)/m);
      if(step<0)return _;
      const index=bodies.push(literal);
      manifest.guides++;
      manifest.bodyBytes+=Buffer.byteLength(body);
      const header=body.slice(0,step)+"step\n";
      return head+"ZygorRM:Ref("+q(pack)+","+index+",["+equals+"["+header+"]"+equals+"],"+rel.startsWith("Retail/")+")";
    });
  add("Guides",file,"if not ZygorRM:Available("+q(pack)+") then return end\n"+stub);
  catalog.push([file,pack]);
}
for(const [id,bodies] of Object.entries(chunks)) {
  add(id,"Bodies.lua","ZygorRM.bodies."+id+"={\n"+bodies.join(",\n")+"\n}\n");
}
add("","Packs.lua","ZygorRM.packOrder={"+Object.keys(chunks).map(q).join(",")+"}\n"+
  Object.keys(chunks).map(k=>"ZygorRM.packs."+k+"="+q(packs[k])).join("\n")+"\n");
const buckets=new Map();
const ids=new Set();
for(const row of read("ZygorItemDB.lua").split("\n")) {
  const m=row.match(/^\s*\[(\d+)\]=\{.*\},$/);
  if(!m) {if(row.trim().startsWith("["))throw Error("unrecognized item");continue;}
  const id=Number(m[1]);
  // Keep the export's original order within each bucket (last row wins).
  if(ids.has(id) && ![33425,33375,1746].includes(id))throw Error("duplicate item "+id);
  ids.add(id);
  const key="Items"+Math.floor(id/4096);
  if(!buckets.has(key))buckets.set(key,[]);
  buckets.get(key).push(row);
}
manifest.items=ids.size;
if(ids.size!==25525) throw Error("ItemDB count changed: "+ids.size);
for(const [key,rows] of buckets) add(key,"Items.lua","local rows={\n"+rows.join("\n")+"\n}\nfor id,row in pairs(rows) do ZygorItemDB.items[id]=row end\n");
const index="local ranges={"+[...buckets.keys()].map(k=>k+"=true").join(",")+"}\n"+
  "ZygorItemDB={items=setmetatable({}, {__index=function(t,id)\n"+
  " if type(id)~='number' then return end\n local key='Items'..math.floor(id/4096)\n"+
  " if ranges[key] and not ZygorRM.loaded[key] then ZygorRM:Load(key) end\n return rawget(t,id)\nend})}\n";
emit("Gear","ItemIndex.lua",index);
entries.get("Gear").unshift("ItemIndex.lua");

for(const [id,list] of entries) {
  let headers=toc.filter(l=>/^## (?:Interface|Version|Author|X-License):/.test(l));
  let dep;
  if(!id) {
    headers.push("## Title: Zygor Remaster - Modules (/zgmodules)",
      "## SavedVariables: ZygorGuidesViewerSettings,ZygorTalentAdvisorSettings,ZygorRMSettings",
      "## OptionalDeps: Cartographer, Cartographer3, TomTom");
  } else {
    dep=id==="Runtime"?core:addon(chunks[id]?"Guides":buckets.has(id)?"Gear":"Runtime");
    headers.push("## Title: Zygor - "+(packs[id]||id),"## LoadOnDemand: 1","## Dependencies: "+dep);
    add(id,"Loaded.lua","ZygorRM:Loaded("+q(id)+")\n");
  }
  manifest.modules[addon(id)]={dependency:dep,files:list};
  emit(id,addon(id)+".toc",[...headers,"",...list,""].join("\n"));
}
for(const [name,m] of Object.entries(manifest.modules)) {
  if(m.dependency && !manifest.modules[m.dependency])throw Error("Missing dependency "+name);
  for(const f of m.files) if(!manifest.files[name+"/"+norm(f)])throw Error("Missing file "+f);
}
const manifestFile=path.join(out,"manifest.json");
const serialized=JSON.stringify(manifest,null,2)+"\n";
if(process.argv.includes("--verify")) {
  if(fs.readFileSync(manifestFile,"utf8")!==serialized)throw Error("Stale package manifest");
  const found=fs.readdirSync(tree,{recursive:true,withFileTypes:true}).filter(e=>!e.isDirectory());
  for(const e of found){
    const f=path.join(e.parentPath,e.name);
    if(!e.isFile() || hash(fs.readFileSync(f))!==manifest.files[norm(path.relative(tree,f))])throw Error("Unexpected or changed: "+f);
  }
  if(found.length!==Object.keys(manifest.files).length)throw Error("Removed package file");
} else fs.writeFileSync(manifestFile,serialized);
console.log("Package:",entries.size,"folders;",manifest.guides,"lazy guide bodies,",manifest.bodyBytes,"bytes;",ids.size,"items in",buckets.size,"ranges");

// Adapter for the reconstructed assembly at the revision in licenses/Bonaval.md.
// Load from a trusted local checkout without modifying the source files.
import {readFileSync, writeFileSync} from 'node:fs';
import {stripTypeScriptTypes} from 'node:module';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
const base = resolve(process.argv[2], 'src/architecture');
const three = pathToFileURL(resolve(base,'../../node_modules/three/build/three.module.js')).href;
const THREE = await import(three);
const helpers = pathToFileURL(resolve(base,'geometryHelpers.ts')).href;

let src = readFileSync(resolve(base,'bonavalModel.ts'),'utf8');
function replace(before, after) {
  if (!src.includes(before)) throw Error('Unexpected Bonaval revision: '+before);
  src = src.replace(before,after);
}
replace("from 'three'", "from '"+three+"'");
replace("import { BonavalMaterials } from '../materials';",'');
replace("from './geometryHelpers'", "from '"+helpers+"'");
// Leave both monumental doorways open. A modelled window becomes a passage
// from the second nave bay to the cloister. Keep the other three windows.
replace('reconstructedGroup.add(portadaSurDoors);','');
replace('reconstructedGroup.add(westDoors);','');
replace('reconstructedGroup.add(aisleWall);',`
  if (side < 0 && i === 1) {
    const door = createWallWithPointedOpening(bayLen,8.4,.88,2.5,3,1.1,stoneNew,0);
    door.position.copy(aisleWall.position);
    reconstructedGroup.add(door);
  } else reconstructedGroup.add(aisleWall);`);
replace('reconstructedGroup.add(makeBox(1.28','if (side > 0 || i !== 1) reconstructedGroup.add(makeBox(1.28');
// The original north transept backing wall seals the sacristy doorway.
replace('reconstructedGroup.add(makeBox(0.95, MAIN_EAVES_H, 9.2, 4.2, MAIN_EAVES_H * 0.5, -8.8, stoneNew));',`
  reconstructedGroup.add(makeBox(.95,MAIN_EAVES_H,6.9,4.2,MAIN_EAVES_H/2,-7.65,stoneNew));
  reconstructedGroup.add(makeBox(.95,MAIN_EAVES_H-3.3,2.3,4.2,MAIN_EAVES_H/2+1.65,-12.25,stoneNew));`);
// Hollow out the solid chapter house behind the original three arches.
replace('cloisterGroup.add(makeBox(8.4, 7.6, 13.6, 0.0, 3.8, -20.2, stoneNew));',`
  for (const z of [-14,-26.6]) cloisterGroup.add(makeBox(8.4,7.6,.55,0,3.8,z,stoneNew));
  cloisterGroup.add(makeBox(.5,7.6,13.6,3.95,3.8,-20.2,stoneNew));
  for(const z of [-15.35,-25.05]) cloisterGroup.add(makeBox(.5,7.6,4,-4,3.8,z,stoneNew));
  for(const z of [-19.2,-21.2]) cloisterGroup.add(makeBox(.5,3.3,.55,-4,1.65,z,trim));
  cloisterGroup.add(makeBox(.5,4.3,5.8,-4,5.45,-20.2,stoneNew));
  cloisterGroup.add(makeBox(8.4,.4,13.6,0,-.2,-20.2,floorMat));`);
// Open a central bay of the south cloister parapet to reach the well.
replace('arcGroup.add(makeBox(totalLen, 0.9, 0.55, 0, 0.45, 0, trim));',`
  for (const s of [-1,1]) arcGroup.add(makeBox(totalLen*.4,.9,.55,s*totalLen*.3,.45,0,trim));`);
// Cut a south entrance at ground level, retaining both skins above the arch.
// Render the original treads over a smooth helical walking surface in Godot.
replace("const turretX = -5.55;", "const turretX = -6.18;");
replace("const turretZ = 10.65;", "const turretZ = 11.36;");
for (const name of ['turretInner','turretOuter']) {
  replace('ruinsBaseGroup.add('+name+');', `
    {
      const shell = ${name};
      const {radiusBottom:b, radiusTop:t} = shell.geometry.parameters;
      const mid = b + (t-b)*2.7/turretBaseH;
      shell.geometry = new THREE.CylinderGeometry(t,mid,turretBaseH-2.7,16,1,true);
      shell.position.y+=1.35;
      const entry = new THREE.Mesh(new THREE.CylinderGeometry(mid,b,2.7,14,1,true,.61,2*Math.PI-1.22),shell.material);
      entry.position.set(turretX,1.35,turretZ);
      ruinsBaseGroup.add(shell,entry);
    }`);
}
replace('turretR, turretR, 2.2, 16)', 'turretR, turretR, 2.2, 16, 1, true)');
replace('ruinsBaseGroup.add(spiralStairs);',`
  spiralStairs.rotation.y = -Math.PI/2;
  for (const step of spiralStairs.children.slice(1)) {
    step.material = trim.clone();
    step.material.name = 'tread';
  }
  ruinsBaseGroup.add(spiralStairs);`);
const {buildBonavalMonastery} = await import('data:text/javascript;base64,'+Buffer.from(stripTypeScriptTypes(src)).toString('base64'));
const mats = new Proxy({}, {get(obj,name){return obj[name] ??= new THREE.MeshStandardMaterial({name})}});
const {root} = buildBonavalMonastery(mats);
root.updateMatrixWorld(true);
const parts = {};
let count=0;
root.traverseVisible(child=>{
  if (!child.isMesh) return;
  const geo = child.geometry.clone().applyMatrix4(child.matrixWorld);
  const key = child.material.name || child.material.color.getHexString();
  const s = parts[key] ??= {v:[],n:[],uv:[],indices:[]};
  const offset=s.v.length/3;
  s.v.push(...geo.attributes.position.array);
  s.n.push(...geo.attributes.normal.array);
  s.uv.push(...geo.attributes.uv.array);
  const ids=geo.index?.array ?? Array.from({length:geo.attributes.position.count},(_,i)=>i);
  for(let i=0;i<ids.length;i+=3) s.indices.push(offset+ids[i],offset+ids[i+2],offset+ids[i+1]);
  count++;
});
console.log(count, Object.keys(parts));
const stairs = {ashlarTrim:parts.tread};
delete parts.tread;
writeFileSync('.tools/monastery.json', JSON.stringify({monastery:parts,stairs},(k,v)=>typeof v==='number'? Math.round(v*1e5)/1e5:v));

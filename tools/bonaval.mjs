// Run with Node 22+ from the game root. Pass a checkout of javierb507/Bonaval
// with its three dependency installed. See licenses/Bonaval.md for the revision.
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {writeFileSync} from 'node:fs';
const source = resolve(process.argv[2], 'src/architecture/geometryHelpers.ts');
const g = await import(pathToFileURL(source));
const THREE = createRequire(source)('three');
const stone = new THREE.MeshBasicMaterial({name:'stone'});
const trim = new THREE.MeshBasicMaterial({name:'trim'});
const web = new THREE.MeshBasicMaterial({name:'web'});
// Use the source model's portal, rose, crossing and presbytery. Fit the
// arcade modules to the spans of the existing playable galleries.
const parts = {
  portal:g.createSplayedPortal(4.3,5.6,stone,trim),
  pier:g.createCistercianPier(6.6,.65,stone,trim),
  rose:g.createRoseWindow(1.72,trim,web,false),
  crossing:g.createRibbedVault(8.4,8.4,4.3,web,trim),
  presbytery:g.createRibbedVault(6,8.4,3.1,web,trim,true),
  arch:g.createPointedArch(7.4,3.8,.45,.55,trim,16),
  chapel:g.createPointedArch(4.4,2.6,.55,.95,trim,14),
};
const output = {};
for (const [name,group] of Object.entries(parts)) {
  const surfaces = output[name] = {};
  group.updateMatrixWorld(true);
  group.traverse(child => {
    if (!child.isMesh) return;
    const geo = child.geometry.clone().applyMatrix4(child.matrixWorld);
    const s = surfaces[child.material.name] ??= {v:[],n:[],uv:[],indices:[]};
    const offset = s.v.length/3;
    s.v.push(...geo.attributes.position.array);
    s.n.push(...geo.attributes.normal.array);
    s.uv.push(...geo.attributes.uv.array);
    const ids = geo.index?.array ?? Array.from({length:geo.attributes.position.count},(_,i)=>i);
    // Both spaces are Y-up. Godot uses clockwise front faces.
    for (let i=0;i<ids.length;i+=3) s.indices.push(offset+ids[i],offset+ids[i+2],offset+ids[i+1]);
  });
}
writeFileSync('.tools/bonaval.json',JSON.stringify(output));

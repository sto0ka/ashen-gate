# Santa María de Bonaval

Ashen Gate adapts architectural geometry by **javierb507** from [Monasterio de Santa María de Bonaval, Retiendas, Guadalajara](https://github.com/javierb507/Bonaval/tree/f171d4f0bca669504b8a63c72f2292795d5ad16d), version 1.1.0. The original project documents [its research and references](https://github.com/javierb507/Bonaval/blob/f171d4f0bca669504b8a63c72f2292795d5ad16d/docs/FUENTES_Y_REFERENCIAS.md).

The seven modular meshes in `assets/bonaval` use the project's Three.js geometry helpers and dimensions from its monastery assembly. Ashen Gate scales and places these pieces around a fictional route. The sisters, the fire, the two hours and the bell signal belong to the game. The source project's landscape, imagery, audio and web viewer are excluded.

The separate Santa María de Bonaval level uses the complete reconstructed building assembly from `src/architecture/bonavalModel.ts`, stored as `monastery.res` and `stairs.res`. The adapter opens the doorways and cloister parapets, gives the chapter house an interior and moves the stair turret slightly to provide player clearance. The game supplies the surrounding grounds, light, materials, puzzle and story. The changes are fictional and should not be used as historical evidence.

The game maintainer reports that the author permits use and improvement of the work. The referenced revision has no repository-wide license file.

## Rebuilding the meshes

With Three.js 0.174.0 installed in a checkout of the linked revision, run these commands from the Ashen Gate root using Node 22.18 or later and Godot 4.7.2. Playing the game needs neither Node nor the source checkout.

```sh
mkdir -p .tools assets/bonaval
node tools/bonaval.mjs /path/to/Bonaval
./run.sh --headless --script tools/bonaval_import.gd
node tools/monastery.mjs /path/to/Bonaval
./run.sh --headless --script tools/bonaval_import.gd -- --monastery
```

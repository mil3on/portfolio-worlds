# Latest published game: mobile control patch

The December 12 web release (`release/world-0af06e9c07d0.pck.part0` through `part2`) contains a newer game than the `godot/` source tree in this repository. In particular, it has 500 packed files, including expanded locations and water gameplay. The original source project for this release was not committed.

`scripts/` contains the three control scripts recovered from that exact release and modified for touch input. The corresponding compiled files are in `release/mobile-patch/`. The Pages workflow applies only those three files to the December 12 pack using `tools/patch_pck.py`, so it keeps the remaining 497 files intact.

The recovered scripts are a reference for the mobile patch. For a normal Godot source build of the latest game, add the original Godot project for the December 12 release to this repository.

# Shared Imphenzia PixPal material

Use `imphenzia-pixpal.tres` on meshes UV-mapped to the Imphenzia PixPal palette.
This is one external ShaderMaterial shared by all imported assets. Edit it to
change emission strength or the palette textures for every asset that uses it.

The visual shader and three PNGs come from the supplied
`Imphenzia_PixPal_Godot_4_6_1_Project`, credited to Imphenzia and Flynsarmy:
https://github.com/Flynsarmy/imphenzia-pixpal-godot-41-project
The upstream CC0 license is included in `LICENSE`.

The visual shader graph is preserved, including animated palette colors,
metallic, inverse-smoothness roughness, and emission. Its resource paths use
this project's folders. Textures use lossless import, no mipmaps, and the
shader's nearest filtering to preserve the palette pixels.

The enabled **Shared Imphenzia Materials** editor plugin automatically replaces
materials named `ImphenziaPixPal` or `ImphenziaPixelPal` during 3D scene imports.
Blender duplicate suffixes such as `.001` are supported. Other materials are
preserved. New `.blend` and `.glb` files need no per-file import script.

For existing assets, select the source model in Godot and click **Reimport**.
For assets using a differently named palette material, rename that material
in Blender or assign this `.tres` in Advanced Import Settings.

`common/character-import.gd` remains a compatible per-file import hook for
models that already reference it; it assigns this same shared material.

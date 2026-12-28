"""Export every character outfit and the shared armature from a Blender file.

Run with Blender's Python, for example:
  blender --background player.blend --python export_blender.py -- player.blend player.glb

The source .blend file is never modified. The GLB and manifest are written
atomically so the web server never serves a partially written export.
"""

from datetime import datetime, timezone
import json
import os
from pathlib import Path
import struct
import sys

import bpy


def arguments():
    if "--" not in sys.argv:
        raise SystemExit("Usage: export_blender.py -- <input.blend> <output.glb>")
    args = sys.argv[sys.argv.index("--") + 1 :]
    if len(args) != 2:
        raise SystemExit("Usage: export_blender.py -- <input.blend> <output.glb>")
    return Path(args[0]).resolve(), Path(args[1]).resolve()


def read_glb_json(path):
    with path.open("rb") as stream:
        magic, version, _ = struct.unpack("<4sII", stream.read(12))
        if magic != b"glTF" or version != 2:
            raise RuntimeError("Blender did not produce a glTF 2.0 GLB file")
        chunk_length, chunk_type = struct.unpack("<I4s", stream.read(8))
        if chunk_type != b"JSON":
            raise RuntimeError("GLB does not start with a JSON chunk")
        return json.loads(stream.read(chunk_length).decode("utf-8"))


def temporary_path(destination):
    return destination.with_name(f".{destination.name}.{os.getpid()}.tmp")


def main():
    source, destination = arguments()
    if not source.is_file():
        raise SystemExit(f"Blender source does not exist: {source}")
    if Path(bpy.data.filepath).resolve() != source:
        raise SystemExit(f"Blender must open {source} before running this script")

    destination.parent.mkdir(parents=True, exist_ok=True)
    manifest_destination = destination.with_name("manifest.json")
    # Blender appends .glb when the supplied filename lacks that extension.
    temporary_glb = destination.with_name(
        f".{destination.stem}.{os.getpid()}.tmp.glb"
    )
    temporary_manifest = temporary_path(manifest_destination)

    armatures = [obj for obj in bpy.data.objects if obj.type == "ARMATURE"]
    if not armatures:
        raise SystemExit("The Blender file contains no armature/rig")

    character_objects = [
        obj
        for obj in bpy.data.objects
        if obj.type == "MESH"
        and obj.parent in armatures
        and obj.name.startswith("Character.")
    ]
    character_objects.sort(key=lambda obj: obj.name)
    if not character_objects:
        raise SystemExit("No objects named Character.* were found under the armature")

    # ACTIONS exports every compatible action, including the named clips used by
    # Godot. All other export options are filtered for Blender-version compatibility.
    options = {
        "filepath": str(temporary_glb),
        "export_format": "GLB",
        "use_selection": False,
        "use_visible": False,
        "use_renderable": False,
        "use_active_collection": False,
        # Bake modifiers (e.g. Mirror on Foreman/Ninja) into the exported meshes.
        "export_apply": True,
        "export_cameras": False,
        "export_lights": False,
        "export_extras": True,
        "export_animations": True,
        "export_animation_mode": "ACTIONS",
        "export_merge_animation": "ACTION",
        "export_anim_single_armature": True,
        "export_force_sampling": True,
        "export_frame_range": False,
        "export_anim_slide_to_zero": True,
        "export_optimize_animation_size": False,
    }
    available = {
        prop.identifier
        for prop in bpy.ops.export_scene.gltf.get_rna_type().properties
    }
    options = {key: value for key, value in options.items() if key in available}

    try:
        bpy.ops.export_scene.gltf(**options)
        document = read_glb_json(temporary_glb)
        node_names = {node.get("name", "") for node in document.get("nodes", [])}

        def exported_name(obj):
            candidates = (obj.name, obj.name.replace(".", "_"), obj.name.replace(".", ""))
            return next((name for name in candidates if name in node_names), obj.name)

        helmet = next((obj for obj in bpy.data.objects if obj.name == "Helmet"), None)
        characters = []
        for obj in character_objects:
            name = obj.name.split(".", 1)[1]
            characters.append(
                {
                    "id": name.lower().replace(" ", "-"),
                    "name": name,
                    "objectName": obj.name,
                    "nodeName": exported_name(obj),
                    "helmetNodeName": exported_name(helmet) if name == "Foreman" and helmet else None,
                }
            )

        # _TPose is only the source file's rest-pose action, not a playable clip.
        animations = [
            animation.get("name", "Animation")
            for animation in document.get("animations", [])
            if "TPose" not in animation.get("name", "")
        ]
        manifest = {
            "model": destination.name,
            "source": str(source),
            "exportedAt": datetime.now(timezone.utc).isoformat(),
            "characters": characters,
            "animations": animations,
            "rig": {
                "armature": armatures[0].name,
                "boneCount": len(armatures[0].data.bones),
            },
        }
        temporary_manifest.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        os.replace(temporary_glb, destination)
        os.replace(temporary_manifest, manifest_destination)
        print(f"Exported {len(characters)} characters and {len(animations)} animations to {destination}")
    finally:
        temporary_glb.unlink(missing_ok=True)
        temporary_manifest.unlink(missing_ok=True)


if __name__ == "__main__":
    main()

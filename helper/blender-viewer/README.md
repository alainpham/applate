# Blender Character Viewer

This is a Node.js/Express project based on the repository's `nodejs-express` template. It watches the Godot player's Blender file and exports the character outfits, shared armature, and animation actions to a GLB. The browser viewer uses Three.js to switch outfits and play animations.

## Prerequisites

- Node.js and npm
- Blender available on `PATH` (the repository environment provides `/home/user/bin/blender`)
- The Godot source file at `godot/entities/player/player.blend`

Install and start locally:

```sh
cd helper/blender-viewer
npm install
npm start
```

Open <http://localhost:8080>. The server exports once at startup and then watches `player.blend`; saving the Blender file triggers another export after a short debounce. Successful exports are broadcast to open viewers over `/websocket`, so the GLB and animation controls refresh automatically.

To export manually without starting the web server:

```sh
npm run export
```

To run the template's development mode (server restart and browser live reload):

```sh
npm run dev
```

## Viewer controls

- **Character outfit:** Capybara, Cat, Foreman, Knight, Ninja, Princess, TeddyBear, and Tiger.
- **Animation:** CrouchIdle, CrouchWalk, Idle, JumpAir, JumpLand, JumpStart, Roll, Run, Throw, and Walk. The Blender `_TPose` rest-pose action is excluded from the viewer's animation list.
- **Play/Pause**, **Loop animation**, and **Show rig bones** controls.
- **Export Blender file** runs an export on demand; **Refresh** reloads the current manifest and GLB.

The exported files are:

- `public/models/player.glb`
- `public/models/manifest.json`

The source `.blend` is not modified. Modifiers such as the Mirror on `Character.Foreman` and `Character.Ninja` are baked into the exported meshes (`export_apply`), so the GLB always contains the full symmetric geometry. Blender writes temporary output and atomically replaces the GLB and manifest after a successful export.

## API

- `GET /api/assets` — current manifest and viewer metadata.
- `POST /api/export` — export the Blender file and return the new manifest.
- `GET /ping` — template health check.
- `POST /send-msg` — template WebSocket broadcast endpoint.
- `GET /v3/api-docs` and `/swagger-ui.html` — OpenAPI documentation.

## Configuration

| Variable | Default | Purpose |
| --- | --- | --- |
| `BLENDER_BIN` | `blender` | Blender executable |
| `BLEND_FILE` | `../../godot/entities/player/player.blend` relative to this project | Source Blender file |
| `GLB_OUTPUT` | `public/models/player.glb` | Export destination |
| `BLENDER_TIMEOUT_MS` | `120000` | Export timeout |
| `WATCH_BLEND` | enabled | Set to `0` to disable startup export and file watching |
| `HOST` | `0.0.0.0` | Network interface for the HTTP server |
| `PORT` | `8080` | HTTP port |

The Docker image serves the pre-exported GLB with `WATCH_BLEND=0`; it does not contain Blender. Use the local `npm start` workflow for live Blender watching. To watch a Blender file inside a container, install Blender and mount the source file, then override `WATCH_BLEND` and the path variables.

The remaining Express template functionality—static files, Swagger, OpenTelemetry, Docker/Kubernetes scripts—is retained from `nodejs-express`.

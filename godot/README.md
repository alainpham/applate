# Web export

## Player animations

Press Space to jump and C to roll. The controller plays `JumpStart` once before
applying the jump impulse, plays the `JumpAir` frontflip once while airborne
(including ledge falls), and plays `JumpLand` once on ground contact. Takeoff and recovery timings come
from the imported clips. The three actions replace the original `Jump` action
in `entities/player/player.blend` and use a few keyed poses with interpolation.

Movement runs by default at 5.8 units per second using `Run`. Hold Shift to walk
at 3.2 units per second using `Walk`. The animation blends between the two cycles
as movement speed changes and returns to `Idle` when stopped.

`Pelvis` is the body's top-level bone. Both foot IK targets and both knee poles
are separate top-level controls, so they remain independent of pelvis rotation.
Godot moves and turns the character.

The spring arm sits 0.75 units to the camera pivot's right, keeping the crosshair
clear of the character's head as the camera turns and zooms. Snowball aiming uses
the ray through the center of this offset camera.

`Roll` is an in-place, 20-frame action. Godot handles its travel through
`CharacterBody3D` collisions, using the same running or walking speed and
acceleration as normal movement. The direction is fixed when the roll starts.

The player handles left-click snowball throws, including the animation, release
delay, cooldown, and camera aiming. Set its `throw_speed` property to change the
fixed launch speed (24 units per second by default). Snowballs follow gravity
after release, so longer throws require aiming higher.

Clicks anywhere during a roll queue one throw. The arm wind-up starts during
the last 0.25 seconds of recovery, while the torso and legs finish rolling.
Late clicks speed up the wind-up so the ball is released as the character
stands upright at the end of the roll. Normal throws release 0.25 seconds
after their animation starts.

The **Web** preset exports the project's main scene to `exports/web/index.html`.
It uses the Compatibility renderer and single-threaded Web templates.

## Build

In Godot, select **Project > Export > Web > Export Project**.
The matching Godot 4.7.2 single-threaded Web templates are installed for the
Flatpak editor on this machine. On another machine, install the templates
matching that editor's version using **Editor > Manage Export Templates**.

Build using the script (it also works when called from another directory):

```bash
./build.sh
```

Use `./build.sh debug` for a debug export. The script detects native `godot4`,
`godot`, or the Flatpak editor. Set `GODOT_BIN=/path/to/godot` to choose a
specific executable. Blender must also be available when model reimporting
is needed. The script creates `exports/.gdignore` to keep exported files out
of future asset imports.

## Container

Build the Web files first, then build and run the Alpine-based Nginx image:

```bash
./build.sh
docker build -t alainpham/godot-template:latest .
docker run --rm -p 8060:8060 alainpham/godot-template:latest
```

Open http://localhost:8060/. The container runs as the `nginx` user, listens
on all interfaces on port 8060, serves WebAssembly with the appropriate MIME
type, and compresses supported responses with gzip. It has an HTTP health
check. Only exported Web files and the server configuration enter the image.

For deployment to a remote hostname, route HTTPS from your reverse proxy to
the container's port 8060. Godot requires a secure browser context; plain
HTTP works for localhost but not for a remote hostname.

## Push to Docker Hub

Log in with a Docker Hub account that can push to `alainpham/godot-template`:

```bash
docker login
./push.sh
```

`push.sh` builds a fresh release export, builds the container, and pushes
`alainpham/godot-template:latest`. Pass a tag to publish a specific version:

```bash
./push.sh v1.0.0
```

It pushes only the specified tag. `./build.sh` alone does not publish an image.

## Play locally

Serve the output over HTTP rather than opening the HTML file directly:

```bash
python3 -m http.server 8060 --bind 127.0.0.1 --directory exports/web
```

Open http://localhost:8060/ and click the game to capture the mouse.
Press Esc to release it.

## Upload

Upload all files in `exports/web` together to a static web host. For an HTML
game upload on itch.io, ZIP those files with `index.html` at the archive root.
`exports/web-game.zip` contains the build produced during setup; rebuild and
repackage it after changing the game.

Build output is excluded from Git by `.gitignore`.

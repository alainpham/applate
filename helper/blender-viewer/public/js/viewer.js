import * as THREE from "three";
import {GLTFLoader} from "three/addons/loaders/GLTFLoader.js";
import {OrbitControls} from "three/addons/controls/OrbitControls.js";

const canvas = document.getElementById("viewport");
const characterSelect = document.getElementById("character-select");
const animationSelect = document.getElementById("animation-select");
const playButton = document.getElementById("play-button");
const refreshButton = document.getElementById("refresh-button");
const exportButton = document.getElementById("export-button");
const rigToggle = document.getElementById("rig-toggle");
const loopToggle = document.getElementById("loop-toggle");
const rigInfo = document.getElementById("rig-info");
const status = document.getElementById("viewer-status");
const exportStatus = document.getElementById("export-status");

const renderer = new THREE.WebGLRenderer({canvas, antialias: true});
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
renderer.outputColorSpace = THREE.SRGBColorSpace;

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x17202a);
const camera = new THREE.PerspectiveCamera(45, 1, 0.01, 1000);
camera.position.set(4, 3, 5);
const controls = new OrbitControls(camera, canvas);
controls.enableDamping = true;
controls.target.set(0, 1, 0);

scene.add(new THREE.HemisphereLight(0xffffff, 0x404040, 2.2));
const sun = new THREE.DirectionalLight(0xffffff, 2.5);
sun.position.set(4, 8, 5);
scene.add(sun);
const grid = new THREE.GridHelper(12, 12, 0x667788, 0x334455);
scene.add(grid);

const state = {
    manifest: null,
    model: null,
    gltf: null,
    mixer: null,
    action: null,
    characterId: null,
    playing: false,
    rigHelper: null,
    loadToken: 0
};
const loader = new GLTFLoader();

function setStatus(message, isError = false) {
    status.textContent = message;
    status.classList.toggle("error", isError);
}

function resizeRenderer() {
    const width = canvas.clientWidth;
    const height = canvas.clientHeight;
    if (width && height) renderer.setSize(width, height, false);
}
window.addEventListener("resize", resizeRenderer);
resizeRenderer();

function findNode(name) {
    if (!name || !state.model) return null;
    const direct = state.model.getObjectByName(name);
    if (direct) return direct;
    const normalized = name.replace(/[^a-zA-Z0-9]/g, "");
    let match = null;
    state.model.traverse(object => {
        if (!match && object.name.replace(/[^a-zA-Z0-9]/g, "") === normalized) match = object;
    });
    return match;
}

function updatePlayButton() {
    playButton.disabled = !state.action;
    playButton.textContent = state.playing ? "Pause" : "Play";
}

function removeRigHelper() {
    if (state.rigHelper) {
        scene.remove(state.rigHelper);
        state.rigHelper = null;
    }
}

function updateRigHelper(selectedNode) {
    removeRigHelper();
    let firstSkinnedMesh = null;
    state.model.traverse(object => {
        if (!firstSkinnedMesh && object.isSkinnedMesh) firstSkinnedMesh = object;
    });
    const target = selectedNode?.isSkinnedMesh ? selectedNode : firstSkinnedMesh;
    rigToggle.disabled = !target;
    if (target) {
        state.rigHelper = new THREE.SkeletonHelper(target);
        state.rigHelper.visible = rigToggle.checked;
        scene.add(state.rigHelper);
    }
    rigInfo.textContent = `${state.manifest.rig.boneCount} bones in ${state.manifest.rig.armature}`;
}

function frameCharacter(node) {
    if (!node) return;
    const box = new THREE.Box3().setFromObject(node);
    if (box.isEmpty()) return;
    const center = box.getCenter(new THREE.Vector3());
    const radius = Math.max(box.getSize(new THREE.Vector3()).length(), 1);
    controls.target.copy(center);
    camera.position.set(
        center.x + radius * 0.8,
        center.y + radius * 0.45,
        center.z + radius * 0.8
    );
    camera.far = Math.max(1000, radius * 100);
    camera.updateProjectionMatrix();
    controls.update();
}

function selectCharacter(id) {
    const character = state.manifest.characters.find(item => item.id === id);
    if (!character) return;
    state.characterId = id;

    for (const item of state.manifest.characters) {
        const node = findNode(item.nodeName);
        if (node) node.visible = item.id === id;
    }
    const helmetCharacter = state.manifest.characters.find(item => item.helmetNodeName);
    const helmet = helmetCharacter ? findNode(helmetCharacter.helmetNodeName) : null;
    if (helmet) helmet.visible = id === "foreman";

    const selectedNode = findNode(character.nodeName);
    updateRigHelper(selectedNode);
    frameCharacter(selectedNode);
    setStatus(`${character.name} selected${state.playing ? ` — ${animationSelect.value} playing` : ""}`);
}

function populateCharacters() {
    const previous = characterSelect.value;
    characterSelect.replaceChildren();
    for (const character of state.manifest.characters) {
        const option = document.createElement("option");
        option.value = character.id;
        option.textContent = character.name;
        characterSelect.append(option);
    }
    characterSelect.disabled = false;
    const selected = state.manifest.characters.some(item => item.id === previous)
        ? previous
        : state.manifest.characters[0].id;
    characterSelect.value = selected;
    selectCharacter(selected);
}

function playableAnimations() {
    const allowed = new Set(state.manifest.animations || []);
    return state.gltf.animations.filter(clip => allowed.has(clip.name));
}

function populateAnimations() {
    const previous = animationSelect.value;
    const clips = playableAnimations();
    animationSelect.replaceChildren();
    for (const clip of clips) {
        const option = document.createElement("option");
        option.value = clip.name;
        option.textContent = `${clip.name} (${clip.duration.toFixed(2)} s)`;
        animationSelect.append(option);
    }
    animationSelect.disabled = clips.length === 0;
    if (state.gltf.animations.some(clip => clip.name === previous)) {
        animationSelect.value = previous;
    }
}

function playAnimation(name) {
    const clip = playableAnimations().find(item => item.name === name);
    if (!clip) {
        setStatus(`Animation not found: ${name}`, true);
        return;
    }
    if (!state.mixer) {
        state.mixer = new THREE.AnimationMixer(state.model);
        state.mixer.addEventListener("finished", () => {
            state.playing = false;
            updatePlayButton();
            setStatus(`${name} finished`);
        });
    }
    state.mixer.stopAllAction();
    state.action = state.mixer.clipAction(clip);
    state.action.reset();
    state.action.setLoop(
        loopToggle.checked ? THREE.LoopRepeat : THREE.LoopOnce,
        loopToggle.checked ? Infinity : 1
    );
    state.action.clampWhenFinished = !loopToggle.checked;
    state.action.play();
    state.playing = true;
    updatePlayButton();
    setStatus(`${name} is playing on ${state.manifest.characters.find(item => item.id === state.characterId)?.name}`);
}

async function loadModel(manifest) {
    const token = ++state.loadToken;
    setStatus("Loading GLB export…");
    const revision = manifest.exportedAt || Date.now();
    const url = `/models/${encodeURIComponent(manifest.model)}?v=${encodeURIComponent(revision)}`;
    const gltf = await loader.loadAsync(url);
    if (token !== state.loadToken) return;

    if (state.mixer) state.mixer.stopAllAction();
    removeRigHelper();
    if (state.model) scene.remove(state.model);
    state.model = gltf.scene;
    state.gltf = gltf;
    state.action = null;
    state.playing = false;
    state.mixer = new THREE.AnimationMixer(state.model);
    state.mixer.addEventListener("finished", () => {
        state.playing = false;
        updatePlayButton();
        setStatus(`${animationSelect.value} finished`);
    });
    scene.add(state.model);

    populateAnimations();
    populateCharacters();
    if (playableAnimations().length) playAnimation(animationSelect.value);
    else {
        playButton.disabled = true;
        setStatus("The GLB contains no animation clips");
    }
}

function updateExportStatus(manifest) {
    const watching = manifest.watching ?? state.manifest?.watching ?? true;
    exportStatus.textContent = `Last export: ${manifest.exportedAt} · ${watching ? "Watching player.blend" : "Watcher disabled"}`;
}

async function loadManifest() {
    refreshButton.disabled = true;
    try {
        const response = await fetch("/api/assets", {cache: "no-store"});
        const manifest = await response.json();
        if (!response.ok) throw new Error(manifest.detail || manifest.error || "Could not load assets");
        state.manifest = manifest;
        updateExportStatus(manifest);
        await loadModel(manifest);
    } catch (error) {
        setStatus(error.message, true);
    } finally {
        refreshButton.disabled = false;
    }
}

characterSelect.addEventListener("change", () => selectCharacter(characterSelect.value));
animationSelect.addEventListener("change", () => playAnimation(animationSelect.value));
rigToggle.addEventListener("change", () => {
    if (state.rigHelper) state.rigHelper.visible = rigToggle.checked;
});
loopToggle.addEventListener("change", () => {
    if (!state.action) return;
    state.action.setLoop(
        loopToggle.checked ? THREE.LoopRepeat : THREE.LoopOnce,
        loopToggle.checked ? Infinity : 1
    );
    state.action.clampWhenFinished = !loopToggle.checked;
});
playButton.addEventListener("click", () => {
    if (!state.action) return;
    if (state.playing) {
        state.action.paused = true;
        state.playing = false;
    } else {
        const clip = state.action.getClip();
        if (!loopToggle.checked && state.action.time >= clip.duration) state.action.reset();
        state.action.paused = false;
        state.action.play();
        state.playing = true;
    }
    updatePlayButton();
});
refreshButton.addEventListener("click", loadManifest);
exportButton.addEventListener("click", async () => {
    exportButton.disabled = true;
    setStatus("Exporting Blender file…");
    try {
        const response = await fetch("/api/export", {method: "POST"});
        const manifest = await response.json();
        if (!response.ok) throw new Error(manifest.detail || manifest.error || "Export failed");
        state.manifest = {...state.manifest, ...manifest};
        updateExportStatus(manifest);
        await loadModel(manifest);
    } catch (error) {
        setStatus(error.message, true);
    } finally {
        exportButton.disabled = false;
    }
});

function connectSocket() {
    const protocol = window.location.protocol === "https:" ? "wss://" : "ws://";
    const socket = new WebSocket(`${protocol}${window.location.host}/websocket`);
    socket.onmessage = async event => {
        try {
            const message = JSON.parse(event.data);
            if (message.metadata?.type !== "assets-updated") return;
            state.manifest = {...state.manifest, ...message.data};
            updateExportStatus(message.data);
            await loadModel(message.data);
        } catch (error) {
            setStatus(error.message, true);
        }
    };
    socket.onclose = () => setTimeout(connectSocket, 3000);
    socket.onerror = () => socket.close();
}

let previousTime = performance.now();
function animate(time) {
    requestAnimationFrame(animate);
    const delta = Math.min((time - previousTime) / 1000, 0.1);
    previousTime = time;
    if (state.mixer && state.playing) state.mixer.update(delta);
    controls.update();
    renderer.render(scene, camera);
}
requestAnimationFrame(animate);

loadManifest();
connectSocket();

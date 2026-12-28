const fs = require("fs");
const path = require("path");
const {spawn} = require("child_process");
const logger = require("./logger");

const PROJECT_DIR = path.resolve(__dirname, "..");
const DEFAULT_BLEND_FILE = path.resolve(PROJECT_DIR, "../../godot/entities/player/player.blend");
const DEFAULT_OUTPUT_FILE = path.join(PROJECT_DIR, "public/models/player.glb");
const EXPORT_SCRIPT = path.join(PROJECT_DIR, "scripts/export_blender.py");

function outputTail(output) {
    return output.trim().split("\n").slice(-12).join("\n");
}

function runBlenderExport({blendFile, outputFile, blenderBin, timeoutMs}) {
    return new Promise((resolve, reject) => {
        if (!fs.existsSync(blendFile)) {
            reject(new Error(`Blender source does not exist: ${blendFile}`));
            return;
        }
        if (!fs.existsSync(EXPORT_SCRIPT)) {
            reject(new Error(`Blender export script does not exist: ${EXPORT_SCRIPT}`));
            return;
        }
        fs.mkdirSync(path.dirname(outputFile), {recursive: true});

        const child = spawn(
            blenderBin,
            ["--background", blendFile, "--python", EXPORT_SCRIPT, "--", blendFile, outputFile],
            {
                stdio: ["ignore", "pipe", "pipe"],
                timeout: timeoutMs,
                killSignal: "SIGTERM"
            }
        );
        let output = "";
        const capture = chunk => {
            output = (output + chunk.toString()).slice(-20000);
        };
        child.stdout.on("data", capture);
        child.stderr.on("data", capture);
        child.on("error", error => reject(new Error(`Could not start Blender: ${error.message}`)));
        child.on("close", code => {
            if (code !== 0) {
                reject(new Error(`Blender export failed (${code}). ${outputTail(output)}`));
                return;
            }
            try {
                const manifest = JSON.parse(
                    fs.readFileSync(path.join(path.dirname(outputFile), "manifest.json"), "utf8")
                );
                resolve(manifest);
            } catch (error) {
                reject(new Error(`Could not read export manifest: ${error.message}`));
            }
        });
    });
}

class BlenderExportService {
    constructor({onUpdated = () => {}, onError = error => logger.error(error.message)} = {}) {
        this.blendFile = path.resolve(process.env.BLEND_FILE || DEFAULT_BLEND_FILE);
        this.outputFile = path.resolve(process.env.GLB_OUTPUT || DEFAULT_OUTPUT_FILE);
        this.blenderBin = process.env.BLENDER_BIN || "blender";
        this.timeoutMs = Number(process.env.BLENDER_TIMEOUT_MS || 120000);
        this.onUpdated = onUpdated;
        this.onError = onError;
        this.queue = Promise.resolve();
        this.watcher = null;
        this.debounceTimer = null;
    }

    readManifest() {
        return JSON.parse(
            fs.readFileSync(path.join(path.dirname(this.outputFile), "manifest.json"), "utf8")
        );
    }

    async export() {
        const manifest = await runBlenderExport({
            blendFile: this.blendFile,
            outputFile: this.outputFile,
            blenderBin: this.blenderBin,
            timeoutMs: this.timeoutMs
        });
        this.onUpdated(manifest);
        logger.info(`Exported Blender characters and animations to ${this.outputFile}`);
        return manifest;
    }

    enqueueExport() {
        const result = this.queue.then(() => this.export());
        // Keep the queue usable after a failed export; callers still receive the rejection.
        this.queue = result.catch(error => this.onError(error));
        return result;
    }

    start() {
        if (process.env.WATCH_BLEND === "0") {
            logger.info("Blender watching is disabled; serving the existing GLB");
            return;
        }
        this.enqueueExport().catch(() => {});

        try {
            // Watch the directory rather than the file so atomic Blender saves,
            // which replace the file, do not leave the watcher detached.
            this.watcher = fs.watch(path.dirname(this.blendFile), (event, filename) => {
                if (filename && filename.toString() !== path.basename(this.blendFile)) return;
                clearTimeout(this.debounceTimer);
                this.debounceTimer = setTimeout(() => {
                    this.enqueueExport().catch(() => {});
                }, 750);
            });
            this.watcher.on("error", error => this.onError(error));
            logger.info(`Watching ${this.blendFile}`);
        } catch (error) {
            this.onError(error);
        }
    }

    close() {
        clearTimeout(this.debounceTimer);
        if (this.watcher) this.watcher.close();
        this.watcher = null;
    }
}

if (require.main === module) {
    const service = new BlenderExportService();
    service.export()
        .then(manifest => console.log(JSON.stringify(manifest, null, 2)))
        .catch(error => {
            logger.error(error.message);
            process.exitCode = 1;
        });
}

module.exports = {BlenderExportService, runBlenderExport};

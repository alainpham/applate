const express = require("express");
const logger = require("./logger");

function createServices({broadcast, exporter}) {
    const router = express.Router();

    /**
     * @openapi
     * /ping:
     *   get:
     *     responses:
     *       '200':
     *         description: Service is available
     *         content:
     *           application/json:
     *             schema:
     *               type: object
     *               required: [message]
     *               properties:
     *                 message:
     *                   type: string
     *                   example: pong
     */
    router.get("/ping", (req, res) => {
        res.status(200).json({message: "pong"});
    });

    /**
     * @openapi
     * /send-msg:
     *   post:
     *     requestBody:
     *       required: true
     *       content:
     *         application/json:
     *           schema:
     *             type: object
     *             additionalProperties: true
     *     responses:
     *       '200':
     *         description: Message broadcast to connected viewers
     *         content:
     *           application/json:
     *             schema:
     *               type: object
     *               additionalProperties: true
     */
    router.post("/send-msg", (req, res) => {
        broadcast({metadata: {type: "person"}, data: [req.body]});
        res.json(req.body);
    });

    /**
     * @openapi
     * /api/assets:
     *   get:
     *     responses:
     *       '200':
     *         description: Characters, rig, animations, and current GLB metadata
     *         content:
     *           application/json:
     *             schema:
     *               type: object
     *               additionalProperties: true
     *       '503':
     *         description: No successful Blender export is available
     */
    router.get("/api/assets", (req, res) => {
        try {
            const manifest = exporter.readManifest();
            res.json({
                ...manifest,
                watching: process.env.WATCH_BLEND !== "0",
                blendFile: exporter.blendFile
            });
        } catch (error) {
            res.status(503).json({error: "No Blender export is available", detail: error.message});
        }
    });

    /**
     * @openapi
     * /api/export:
     *   post:
     *     responses:
     *       '200':
     *         description: Export the Blender file and return the new manifest
     *         content:
     *           application/json:
     *             schema:
     *               type: object
     *               additionalProperties: true
     *       '500':
     *         description: Blender export failed
     */
    router.post("/api/export", async (req, res) => {
        try {
            const manifest = await exporter.enqueueExport();
            res.json(manifest);
        } catch (error) {
            logger.error(error.message);
            res.status(500).json({error: "Blender export failed", detail: error.message});
        }
    });

    return router;
}

module.exports = {createServices};

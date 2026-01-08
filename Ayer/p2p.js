const net = require("net");
const fs = require("fs");
const path = require("path");
const { app } = require("electron"); // Needed for safe production paths

const TCP_PORT = 9090;

/**
 * 🔥 FIX: Use app.getPath('userData') instead of __dirname
 * This ensures the folder is writable after installation.
 */
let STORAGE_PATH = path.join(app.getPath("downloads"), "AyerTransfers");

function ensureStorage(dir) {
  if (!fs.existsSync(dir)) {
    fs.mkdirSync(dir, { recursive: true });
  }
}

// Initial check
ensureStorage(STORAGE_PATH);

let server = null;
let currentSendSocket = null;

function receiveFile(onStart, onProgress) {
  return new Promise((resolve, reject) => {
    if (server) {
      reject(new Error("Receiver already running"));
      return;
    }

    server = net.createServer((socket) => {
      let fileStream = null;
      let remaining = 0;
      let headerBuffer = Buffer.alloc(0);
      let partPath = null;
      let finalPath = null;
      let name = "";

      socket.on("data", (chunk) => {
        // ----- HEADER PARSING -----
        if (!fileStream) {
          headerBuffer = Buffer.concat([headerBuffer, chunk]);
          const headerEnd = headerBuffer.indexOf("\n");
          if (headerEnd === -1) return;

          const header = headerBuffer.slice(0, headerEnd).toString();
          const parts = header.split(":");
          
          if (parts[0] === "META") {
            name = parts[1];
            remaining = Number(parts[2]);

            // Ensure we are writing to a safe directory
            ensureStorage(STORAGE_PATH);
            finalPath = path.join(STORAGE_PATH, name);
            partPath = finalPath + ".part";
            fileStream = fs.createWriteStream(partPath);

            onStart?.({ type: "start", filename: name, filesize: remaining });

            const rest = headerBuffer.slice(headerEnd + 1);
            if (rest.length) writeChunk(rest, name);
            headerBuffer = null;
          }
          return;
        }

        writeChunk(chunk, name);
      });

      function writeChunk(data, filename) {
        if (!fileStream) return;

        fileStream.write(data);
        remaining -= data.length;

        onProgress?.({
          type: "progress",
          filename: filename,
          bytes: data.length,
        });

        // ----- FINALIZATION -----
        if (remaining <= 0) {
          fileStream.end(() => {
            try {
              // Rename .part to final filename once stream is fully closed
              if (fs.existsSync(partPath)) {
                fs.renameSync(partPath, finalPath);
              }
            } catch (e) {
              console.error("Rename error:", e);
            }
          });
          socket.end();
        }
      }

      socket.on("close", () => {
        if (remaining > 0 && partPath) {
          try { fs.unlinkSync(partPath); } catch (e) {}
        }
      });

      socket.on("error", (err) => {
        console.error("Socket Error:", err);
        if (partPath) try { fs.unlinkSync(partPath); } catch (e) {}
      });
    });

    server.listen(TCP_PORT, () => {
      console.log("📥 Receiver listening on", TCP_PORT);
    });

    server.on("error", (err) => {
      server = null;
      reject(err);
    });
  });
}

function stopReceive() {
  if (server) {
    server.close();
    server = null;
  }
}

function sendFile(ip, filePath, onProgress) {
  return new Promise((resolve, reject) => {
    const socket = new net.Socket();
    currentSendSocket = socket;
    
    if (!fs.existsSync(filePath)) {
        return reject("File not found");
    }

    const filename = path.basename(filePath);
    const filesize = fs.statSync(filePath).size;

    socket.connect(TCP_PORT, ip, () => {
      onProgress?.({ type: "start", filename, filesize });

      // Send Header
      socket.write(`META:${filename}:${filesize}\n`);

      const stream = fs.createReadStream(filePath);
      stream.on("data", (chunk) => {
        socket.write(chunk);
        onProgress?.({ type: "progress", filename, bytes: chunk.length });
      });

      stream.on("end", () => socket.end());
    });

    socket.on("close", () => {
      if (currentSendSocket === socket) currentSendSocket = null;
      onProgress?.({ type: "end", filename });
      resolve("Success");
    });

    socket.on("error", (err) => reject(err.message));
  });
}

function abortCurrentSend() {
  if (currentSendSocket) {
    currentSendSocket.destroy();
    currentSendSocket = null;
  }
}

module.exports = {
  stopReceive,
  abortCurrentSend,
  sendFile,
  receiveFile,
  setStoragePath: (p) => {
    STORAGE_PATH = p;
    ensureStorage(STORAGE_PATH);
  }
};
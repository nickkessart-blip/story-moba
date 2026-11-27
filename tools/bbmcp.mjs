#!/usr/bin/env node
// Minimal MCP stdio client for the Blockbench headless server.
// Usage:
//   node tools/bbmcp.mjs list
//   node tools/bbmcp.mjs call bbmodel_info '{"path":"..."}'
// Root defaults to assets_src/models of this project.

import { spawn } from "node:child_process";
import { resolve } from "node:path";

const ROOT = resolve(process.cwd(), "assets_src/models");
const isWin = process.platform === "win32";
const command = isWin ? "cmd.exe" : "npx";
const args = isWin
  ? ["/c", "npx", "-y", "github:jasonjgardner/blockbench-mcp-plugin", "--root", ROOT]
  : ["-y", "github:jasonjgardner/blockbench-mcp-plugin", "--root", ROOT];
const child = spawn(command, args, {
  stdio: ["pipe", "pipe", "pipe"],
  windowsHide: true,
});

let nextId = 1;
const pending = new Map();
let buf = "";

child.stdout.setEncoding("utf8");
child.stdout.on("data", (chunk) => {
  buf += chunk;
  let idx;
  while ((idx = buf.indexOf("\n")) >= 0) {
    const line = buf.slice(0, idx).trim();
    buf = buf.slice(idx + 1);
    if (!line) continue;
    try {
      const msg = JSON.parse(line);
      if (msg.id && pending.has(msg.id)) {
        pending.get(msg.id)(msg);
        pending.delete(msg.id);
      }
    } catch {
      // Ignore non-JSON noise (should not happen on stdout).
    }
  }
});
child.stderr.setEncoding("utf8");
child.stderr.on("data", (d) => process.stderr.write(d));

function send(method, params) {
  return new Promise((resolvePromise, reject) => {
    const id = nextId++;
    pending.set(id, (msg) => {
      if (msg.error) reject(new Error(JSON.stringify(msg.error)));
      else resolvePromise(msg.result);
    });
    child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n");
  });
}

async function main() {
  await send("initialize", {
    protocolVersion: "2025-06-18",
    capabilities: {},
    clientInfo: { name: "story-moba-bbmcp", version: "1.0.0" },
  });
  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized", params: {} }) + "\n");

  const cmd = process.argv[2] || "list";
  if (cmd === "list") {
    const res = await send("tools/list", {});
    for (const t of res.tools || []) {
      console.log(t.name);
    }
  } else if (cmd === "call") {
    const name = process.argv[3];
    const args = process.argv[4] ? JSON.parse(process.argv[4]) : {};
    const res = await send("tools/call", { name, arguments: args });
    console.log(JSON.stringify(res, null, 2));
  } else {
    throw new Error("Unknown command: " + cmd);
  }
}

main()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(() => {
    child.kill();
  });

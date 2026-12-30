#!/usr/bin/env node
// skill-butler 启动刷新启动器：判新鲜度 → mkdir 锁 → detached 拉起 worker → 立刻退出
// 任何异常都不能影响 Agent 启动；日志写到 <runtime>/logs/refresh.log
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { spawn } from "node:child_process";
import { logLine, readJson } from "./refresh-common.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const RUNTIME_DIR = process.env.SKILL_BUTLER_HOME
  ? path.resolve(process.env.SKILL_BUTLER_HOME)
  : HERE;
const LOG_DIR = path.join(RUNTIME_DIR, "logs");
const LOG_FILE = path.join(LOG_DIR, "refresh.log");
const LOCK_DIR = path.join(RUNTIME_DIR, "refresh.lock");
const STATE_FILE = path.join(RUNTIME_DIR, "state.json");
const CONFIG_FILE = path.join(RUNTIME_DIR, "config.json");
const WORKER = path.join(RUNTIME_DIR, "refresh-worker.mjs");
const STALE_LOCK_MS = 10 * 60 * 1000;

function log(message) {
  logLine(LOG_DIR, LOG_FILE, "launcher", message);
}

function removeLock() {
  try {
    fs.rmSync(LOCK_DIR, { recursive: true, force: true });
  } catch {}
}

function acquireLock() {
  try {
    fs.mkdirSync(LOCK_DIR);
    try {
      fs.writeFileSync(
        path.join(LOCK_DIR, "owner.json"),
        JSON.stringify({ pid: process.pid, at: new Date().toISOString(), args: process.argv.slice(2) }) + "\n"
      );
    } catch {}
    return true;
  } catch (err) {
    if (!err || err.code !== "EEXIST") return false;
    try {
      const stat = fs.statSync(LOCK_DIR);
      if (Date.now() - stat.mtimeMs > STALE_LOCK_MS) {
        log("removing stale lock");
        removeLock();
        fs.mkdirSync(LOCK_DIR);
        return true;
      }
    } catch {}
    return false;
  }
}

function main() {
  const force = process.argv.includes("--force") || process.env.SKILL_BUTLER_FORCE === "1";
  const config = readJson(CONFIG_FILE) || {};
  const minIntervalMs = Number(config.minIntervalMs ?? 120000);
  const state = readJson(STATE_FILE) || {};
  const lastSuccess = Date.parse(state.lastSuccessAt || "");
  if (!force && Number.isFinite(lastSuccess) && Date.now() - lastSuccess < minIntervalMs) {
    return;
  }

  if (!fs.existsSync(WORKER)) {
    log(`worker missing: ${WORKER}`);
    return;
  }
  if (!acquireLock()) {
    return;
  }

  try {
    const child = spawn(process.execPath, [WORKER, ...process.argv.slice(2).filter((a) => a !== "--force")], {
      detached: true,
      stdio: "ignore",
      env: process.env,
      windowsHide: true,
    });
    child.on("error", (err) => {
      log(`spawn failed: ${err && err.message ? err.message : err}`);
      removeLock();
    });
    child.unref();
    log(`spawned worker (${process.argv.slice(2).join(" ") || "no-agent"})`);
  } catch (err) {
    log(`spawn threw: ${err && err.message ? err.message : err}`);
    removeLock();
  }
}

try {
  main();
} catch (err) {
  log(`unexpected error: ${err && err.message ? err.message : err}`);
}
process.exit(0);

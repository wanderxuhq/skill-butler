#!/usr/bin/env node
// 卸载 skill-butler：移除启动钩子、skill 目录、运行时文件；保留用户其它配置
// ./install.sh --uninstall [--purge] [--dry-run]
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { readJson } from "./refresh-common.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const HOME = os.homedir();
const RUNTIME_DIR = process.env.SKILL_BUTLER_HOME
  ? path.resolve(process.env.SKILL_BUTLER_HOME)
  : path.join(HOME, ".local/share/agent-lazy-pack");
const XDG_CONFIG = process.env.XDG_CONFIG_HOME ? path.resolve(process.env.XDG_CONFIG_HOME) : path.join(HOME, ".config");
const CLAUDE_HOME = process.env.CLAUDE_CONFIG_DIR ? path.resolve(process.env.CLAUDE_CONFIG_DIR) : path.join(HOME, ".claude");
const CODEX_HOME = process.env.CODEX_HOME ? path.resolve(process.env.CODEX_HOME) : path.join(HOME, ".codex");
const PI_AGENT_DIR = process.env.PI_CODING_AGENT_DIR ? path.resolve(process.env.PI_CODING_AGENT_DIR) : path.join(HOME, ".pi", "agent");
const DSH_HOME = process.env.DSH_HOME ? path.resolve(process.env.DSH_HOME) : path.join(HOME, ".dsh");

const purge = process.argv.includes("--purge");
const dryRun = process.argv.includes("--dry-run");

function exists(p) {
  try {
    fs.accessSync(p);
    return true;
  } catch {
    return false;
  }
}

function removePath(p, label, forceRecursive = true) {
  if (!exists(p)) return false;
  if (dryRun) {
    console.log(`[dry-run] 将删除 ${label || p}`);
    return true;
  }
  try {
    fs.rmSync(p, { recursive: forceRecursive, force: true });
    console.log(`已删除 ${label || p}`);
    return true;
  } catch (err) {
    console.error(`删除失败 ${p}: ${err.message}`);
    return false;
  }
}

function main() {
  console.log(`卸载 skill-butler${purge ? "（--purge）" : ""}${dryRun ? "（dry-run）" : ""}`);

  // 1) 从 Claude/Codex hooks、OpenCode 插件、Pi 扩展、DSH patch 里移除自己的条目（保留别的）
  if (dryRun) {
    console.log("[dry-run] 将清理 Claude/Codex SessionStart hook、OpenCode 插件、Pi 扩展、DSH 插件与 patch");
  } else {
    const installHooks = path.join(HERE, "install-hooks.mjs");
    if (exists(installHooks)) {
      const r = spawnSync(process.execPath, [installHooks, RUNTIME_DIR, "--no-hooks"], {
        stdio: "inherit",
        env: process.env,
      });
      if (r.status !== 0) console.error("警告：清理启动钩子时出错，继续清理其余文件");
    } else {
      console.error(`警告：找不到 ${installHooks}，跳过钩子清理`);
    }
  }

  // 2) 删除 skill-butler 技能目录（只删 basename 为 skill-butler 的目录，防止配置被改坏时误删）
  const config = readJson(path.join(RUNTIME_DIR, "config.json")) || {};
  const dirs = new Set();
  if (Array.isArray(config.skillDirs)) {
    for (const d of config.skillDirs) if (typeof d === "string" && d) dirs.add(path.resolve(d));
  }
  dirs.add(path.join(HOME, ".agents", "skills", "skill-butler"));
  dirs.add(path.join(CLAUDE_HOME, "skills", "skill-butler"));
  dirs.add(path.join(HOME, ".cursor", "skills", "skill-butler"));
  for (const dir of dirs) {
    if (path.basename(dir) !== "skill-butler") {
      console.log(`跳过非 skill-butler 目录：${dir}`);
      continue;
    }
    removePath(dir, dir);
  }

  // 3) 删除运行时目录
  if (path.basename(RUNTIME_DIR) === "agent-lazy-pack") {
    removePath(RUNTIME_DIR, RUNTIME_DIR);
  } else {
    console.log(`跳过非预期运行时目录：${RUNTIME_DIR}`);
  }

  // 4) --purge：同时删备份与用户规则文件
  if (purge) {
    const backups = [
      path.join(CLAUDE_HOME, "settings.json.bak-skill-butler"),
      path.join(CODEX_HOME, "hooks.json.bak-skill-butler"),
      path.join(DSH_HOME, "cordis.patch.yml.bak-skill-butler"),
      path.join(XDG_CONFIG, "opencode", "plugins", "skill-butler.js.bak-skill-butler"),
      path.join(PI_AGENT_DIR, "extensions", "skill-butler-refresh.ts.bak-skill-butler"),
    ];
    for (const file of backups) removePath(file, file);
    const rules = path.join(XDG_CONFIG, "skill-butler", "rules.md");
    removePath(rules, rules);
    const rulesDir = path.join(XDG_CONFIG, "skill-butler");
    if (!dryRun && exists(rulesDir)) {
      try {
        if (fs.readdirSync(rulesDir).length === 0) fs.rmdirSync(rulesDir);
      } catch {}
    }
  } else {
    console.log("保留：.bak-skill-butler 备份文件和自定义 rules.md（要一起删请加 --purge）");
  }

  console.log(dryRun ? "dry-run 完成，未做修改" : "卸载完成");
}

try {
  main();
} catch (err) {
  console.error(err && err.stack ? err.stack : err);
  process.exitCode = 1;
}

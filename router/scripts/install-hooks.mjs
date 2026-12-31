#!/usr/bin/env node
// 安装/更新/移除 skill-butler 的启动刷新钩子：
// Claude Code / Codex (SessionStart, async) / OpenCode 插件 / Pi 扩展 / DSH 插件 + home patch
// 用法：install-hooks.mjs [runtimeDir] [--agents a,b,c] [--no-hooks]
// 幂等：重复运行只保留一份自己的条目，保留用户已有其它 hooks / 配置；未选中的 Agent 会移除自己的钩子。
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
// 源码布局：router/scripts/install-hooks.mjs + router/hooks/；运行时布局：runtime/install-hooks.mjs + runtime/hooks/
const TEMPLATE_DIR = fs.existsSync(path.resolve(HERE, "..", "hooks", "opencode-plugin.js"))
  ? path.resolve(HERE, "..", "hooks")
  : path.join(HERE, "hooks");
const HOME = os.homedir();
const HOOK_AGENTS = ["claude-code", "codex", "opencode", "pi", "dsh"];

const args = process.argv.slice(2);
let runtimeArg = null;
let noHooks = false;
let agentsArg = null;
for (let i = 0; i < args.length; i++) {
  const arg = args[i];
  if (arg === "--no-hooks") noHooks = true;
  else if (arg === "--agents") agentsArg = args[++i] ?? "";
  else if (arg.startsWith("--agents=")) agentsArg = arg.slice("--agents=".length);
  else if (!arg.startsWith("-") && runtimeArg === null) runtimeArg = arg;
}

const RUNTIME_DIR = path.resolve(runtimeArg || process.env.SKILL_BUTLER_HOME || path.join(HOME, ".local/share/skill-butler"));
const LAUNCHER = path.join(RUNTIME_DIR, "refresh-launcher.mjs");
const HOOK_WRAPPER = path.join(RUNTIME_DIR, "refresh-hook.sh");
const selected = new Set(
  noHooks
    ? []
    : agentsArg === null
      ? HOOK_AGENTS
      : agentsArg.split(",").map((s) => s.trim()).filter((s) => HOOK_AGENTS.includes(s))
);

const envDir = (name, fallback) => (process.env[name] ? path.resolve(process.env[name]) : fallback);
const XDG_CONFIG = envDir("XDG_CONFIG_HOME", path.join(HOME, ".config"));
const CLAUDE_HOME = envDir("CLAUDE_CONFIG_DIR", path.join(HOME, ".claude"));
const CODEX_HOME = envDir("CODEX_HOME", path.join(HOME, ".codex"));
const PI_AGENT_DIR = envDir("PI_CODING_AGENT_DIR", path.join(HOME, ".pi", "agent"));
const DSH_HOME = envDir("DSH_HOME", path.join(HOME, ".dsh"));

function ensureDir(dir) {
  fs.mkdirSync(dir, { recursive: true });
}

function backup(file) {
  try {
    if (fs.existsSync(file)) fs.copyFileSync(file, `${file}.bak-skill-butler`);
  } catch {}
}

function writeAtomic(file, content) {
  ensureDir(path.dirname(file));
  let mode = 0o644;
  try {
    mode = fs.statSync(file).mode & 0o777;
  } catch {}
  const tmp = `${file}.${process.pid}.${Math.random().toString(36).slice(2)}.tmp`;
  fs.writeFileSync(tmp, content, { encoding: "utf8", mode });
  try {
    fs.renameSync(tmp, file);
  } catch (err) {
    try {
      fs.unlinkSync(tmp);
    } catch {}
    throw err;
  }
}

function writeIfChanged(file, content) {
  if (fs.existsSync(file)) {
    try {
      if (fs.readFileSync(file, "utf8") === content) return "unchanged";
    } catch {}
  }
  backup(file);
  writeAtomic(file, content);
  return "updated";
}

function removeIfOurs(file, marker) {
  if (!fs.existsSync(file)) return "absent";
  let content = "";
  try {
    content = fs.readFileSync(file, "utf8");
  } catch {}
  if (!content.includes(marker)) return "kept-foreign";
  fs.rmSync(file, { force: true });
  return "removed";
}

function readJsonFile(file) {
  if (!fs.existsSync(file)) return {};
  const raw = fs.readFileSync(file, "utf8");
  if (!raw.trim()) return {};
  return JSON.parse(raw); // 解析失败抛出，让安装明确失败而不是破坏用户配置
}

function shellQuote(value) {
  return "'" + String(value).replace(/'/g, "'\\''") + "'";
}

function isOurHook(h) {
  if (!h || typeof h.command !== "string") return false;
  return h.command.includes("refresh-hook.sh") || h.command.includes("refresh-launcher.mjs");
}

function stripOurs(list) {
  const out = [];
  for (const group of Array.isArray(list) ? list : []) {
    if (!group || typeof group !== "object" || !Array.isArray(group.hooks)) {
      out.push(group);
      continue;
    }
    const kept = group.hooks.filter((h) => !isOurHook(h));
    if (kept.length !== group.hooks.length) {
      if (kept.length > 0) out.push({ ...group, hooks: kept });
    } else {
      out.push(group);
    }
  }
  return out;
}

function writeHookData(file, data) {
  const content = JSON.stringify(data, null, 2) + "\n";
  if (fs.existsSync(file)) {
    try {
      if (fs.readFileSync(file, "utf8") === content) return "unchanged";
    } catch {}
  }
  backup(file);
  writeAtomic(file, content);
  return "updated";
}

function mergeSessionStartHook(file, command) {
  const data = readJsonFile(file);
  if (!data.hooks || typeof data.hooks !== "object" || Array.isArray(data.hooks)) data.hooks = {};
  const list = stripOurs(data.hooks.SessionStart);
  list.push({
    matcher: "startup|resume|clear|compact|fork",
    hooks: [
      {
        type: "command",
        command,
        async: true,
        timeout: 10,
        statusMessage: "Refreshing skill-butler index",
      },
    ],
  });
  data.hooks.SessionStart = list;
  return writeHookData(file, data);
}

function removeSessionStartHook(file) {
  if (!fs.existsSync(file)) return "absent";
  const data = readJsonFile(file);
  if (!data.hooks || !Array.isArray(data.hooks.SessionStart)) return "unchanged";
  const list = stripOurs(data.hooks.SessionStart);
  if (list.length === data.hooks.SessionStart.length) return "unchanged";
  if (list.length) data.hooks.SessionStart = list;
  else delete data.hooks.SessionStart;
  if (Object.keys(data.hooks).length === 0) delete data.hooks;
  backup(file);
  if (Object.keys(data).length === 0) {
    fs.rmSync(file, { force: true });
    return "removed";
  }
  writeAtomic(file, JSON.stringify(data, null, 2) + "\n");
  return "removed";
}

function template(name) {
  return fs.readFileSync(path.join(TEMPLATE_DIR, name), "utf8");
}

function renderHookTemplate(name) {
  return template(name).replace(/__LAUNCHER_JSON__/g, JSON.stringify(LAUNCHER));
}

function mergeDshPatch(file, pluginPath) {
  const block = `- insert:\n    - id: skill-butler-refresh\n      name: ${JSON.stringify(pluginPath)}\n`;
  if (!fs.existsSync(file)) {
    writeAtomic(file, block);
    return "created";
  }
  const raw = fs.readFileSync(file, "utf8");
  if (raw.includes("skill-butler-refresh")) {
    // 已有自己的条目：只更新插件路径（迁移/换目录时用），其余内容保持不动
    const updated = raw.replace(
      /(- id: skill-butler-refresh\n\s+name: )("(?:[^"\\]|\\.)*"|'[^']*'|[^\n]+)/,
      `$1${JSON.stringify(pluginPath)}`
    );
    if (updated === raw) return "unchanged";
    backup(file);
    writeAtomic(file, updated);
    return "updated";
  }
  const codeOnly = raw
    .split(/\r?\n/)
    .map((line) => line.replace(/#.*$/, "").trim())
    .join("")
    .trim();
  backup(file);
  if (!codeOnly) {
    const kept = raw.trim();
    writeAtomic(file, (kept ? kept + "\n" : "") + block);
    return "updated";
  }
  const sep = raw.endsWith("\n") ? "" : "\n";
  writeAtomic(file, raw + sep + block);
  return "appended";
}

function removeDshPatch(file) {
  if (!fs.existsSync(file)) return "absent";
  const raw = fs.readFileSync(file, "utf8");
  if (!raw.includes("skill-butler-refresh")) return "unchanged";
  const lines = raw.split(/\r?\n/);
  const out = [];
  for (let i = 0; i < lines.length; i++) {
    if (lines[i].trim() === "- insert:") {
      let j = i + 1;
      while (j < lines.length && (lines[j].trim() === "" || /^\s/.test(lines[j]))) j++;
      const block = lines.slice(i, j);
      if (block.some((l) => l.trim() === "- id: skill-butler-refresh")) {
        i = j - 1;
        continue;
      }
    }
    out.push(lines[i]);
  }
  const cleaned = out.join("\n").replace(/\n{3,}/g, "\n\n").trim();
  const codeOnly = cleaned
    .split(/\r?\n/)
    .map((line) => line.replace(/#.*$/, "").trim())
    .join("")
    .trim();
  backup(file);
  if (!codeOnly) {
    fs.rmSync(file, { force: true });
    return "removed";
  }
  writeAtomic(file, cleaned + "\n");
  return "removed";
}

function main() {
  const wantClaude = selected.has("claude-code");
  const wantCodex = selected.has("codex");
  const wantOpenCode = selected.has("opencode");
  const wantPi = selected.has("pi");
  const wantDsh = selected.has("dsh");

  // 固定路径的 hook wrapper：写死安装时的 node 绝对路径，避免非交互 shell 找不到 nvm/volta 的 node；
  // 只在 Claude/Codex 选中时保留；hook 命令只引用固定路径，Codex 信任不会因 node 路径变化失效。
  if (wantClaude || wantCodex) {
    ensureDir(RUNTIME_DIR);
    const wrapper = `#!/bin/sh\nexec ${shellQuote(process.execPath)} ${shellQuote(LAUNCHER)} "$@"\n`;
    const wrapperStatus = writeIfChanged(HOOK_WRAPPER, wrapper);
    try {
      fs.chmodSync(HOOK_WRAPPER, 0o755);
    } catch {}
    console.log(`[hooks] hook wrapper (${HOOK_WRAPPER}): ${wrapperStatus}`);
  } else if (fs.existsSync(HOOK_WRAPPER)) {
    fs.rmSync(HOOK_WRAPPER, { force: true });
    console.log(`[hooks] hook wrapper (${HOOK_WRAPPER}): removed`);
  }

  // 1) Claude Code
  const claudeSettings = path.join(CLAUDE_HOME, "settings.json");
  const claudeStatus = wantClaude
    ? mergeSessionStartHook(claudeSettings, `${shellQuote(HOOK_WRAPPER)} claude`)
    : removeSessionStartHook(claudeSettings);
  console.log(`[hooks] Claude Code (${claudeSettings}): ${claudeStatus}`);

  // 2) Codex
  const codexHooks = path.join(CODEX_HOME, "hooks.json");
  const codexStatus = wantCodex
    ? mergeSessionStartHook(codexHooks, `${shellQuote(HOOK_WRAPPER)} codex`)
    : removeSessionStartHook(codexHooks);
  console.log(`[hooks] Codex (${codexHooks}): ${codexStatus}`);

  // 3) OpenCode
  const opencodePlugin = path.join(XDG_CONFIG, "opencode", "plugins", "skill-butler.js");
  const opencodeStatus = wantOpenCode
    ? writeIfChanged(opencodePlugin, renderHookTemplate("opencode-plugin.js"))
    : removeIfOurs(opencodePlugin, "skill-butler");
  console.log(`[hooks] OpenCode plugin (${opencodePlugin}): ${opencodeStatus}`);

  // 4) Pi
  const piExtension = path.join(PI_AGENT_DIR, "extensions", "skill-butler-refresh.ts");
  const piStatus = wantPi
    ? writeIfChanged(piExtension, renderHookTemplate("pi-extension.ts"))
    : removeIfOurs(piExtension, "skill-butler");
  console.log(`[hooks] Pi extension (${piExtension}): ${piStatus}`);

  // 5) DSH
  const dshPlugin = path.join(RUNTIME_DIR, "dsh-plugin.mjs");
  const dshPatch = path.join(DSH_HOME, "cordis.patch.yml");
  let dshPluginStatus;
  let dshPatchStatus;
  if (wantDsh) {
    dshPluginStatus = writeIfChanged(dshPlugin, renderHookTemplate("dsh-plugin.mjs"));
    dshPatchStatus = mergeDshPatch(dshPatch, dshPlugin);
  } else {
    dshPluginStatus = removeIfOurs(dshPlugin, "skill-butler") === "absent" ? "absent" : "removed";
    dshPatchStatus = removeDshPatch(dshPatch);
  }
  console.log(`[hooks] DSH plugin (${dshPlugin}): ${dshPluginStatus}; patch (${dshPatch}): ${dshPatchStatus}`);

  if (selected.size === 0) console.log("[hooks] 未选择任何启动钩子 Agent（--no-hooks / 空 --agents）：已移除 skill-butler 自己的 hooks");
  console.log("[hooks] done");
}

try {
  main();
} catch (err) {
  console.error(`[hooks] 失败: ${err && err.stack ? err.stack : err}`);
  process.exitCode = 1;
}

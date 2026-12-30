#!/usr/bin/env node
// skill-butler doctor / 懒人包状态检查（只读）
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { readJson } from "./refresh-common.mjs";

const HOME = os.homedir();
const RUNTIME_DIR = process.env.SKILL_BUTLER_HOME
  ? path.resolve(process.env.SKILL_BUTLER_HOME)
  : path.join(HOME, ".local/share/agent-lazy-pack");
const XDG_CONFIG = process.env.XDG_CONFIG_HOME ? path.resolve(process.env.XDG_CONFIG_HOME) : path.join(HOME, ".config");
const CLAUDE_HOME = process.env.CLAUDE_CONFIG_DIR ? path.resolve(process.env.CLAUDE_CONFIG_DIR) : path.join(HOME, ".claude");
const CODEX_HOME = process.env.CODEX_HOME ? path.resolve(process.env.CODEX_HOME) : path.join(HOME, ".codex");
const PI_AGENT_DIR = process.env.PI_CODING_AGENT_DIR ? path.resolve(process.env.PI_CODING_AGENT_DIR) : path.join(HOME, ".pi", "agent");
const DSH_HOME = process.env.DSH_HOME ? path.resolve(process.env.DSH_HOME) : path.join(HOME, ".dsh");

function exists(file) {
  try {
    fs.accessSync(file);
    return true;
  } catch {
    return false;
  }
}

function hasCmd(name) {
  const dirs = String(process.env.PATH || "").split(path.delimiter).filter(Boolean);
  for (const dir of dirs) {
    const file = path.join(dir, name);
    try {
      fs.accessSync(file, fs.constants.X_OK);
      if (fs.statSync(file).isFile()) return true;
    } catch {}
  }
  return false;
}

function detectAgents() {
  const agents = [];
  if (hasCmd("claude") || exists(path.join(HOME, ".claude"))) agents.push("claude-code");
  if (hasCmd("codex") || exists(path.join(HOME, ".codex"))) agents.push("codex");
  if (hasCmd("opencode") || exists(path.join(XDG_CONFIG, "opencode"))) agents.push("opencode");
  if (hasCmd("gemini") || exists(path.join(HOME, ".gemini"))) agents.push("gemini");
  if (hasCmd("cursor") || exists(path.join(HOME, ".cursor"))) agents.push("cursor");
  if (hasCmd("copilot") || exists(path.join(HOME, ".copilot"))) agents.push("github-copilot");
  return agents;
}

function skillExists(name) {
  const dirs = [
    path.join(HOME, ".agents", "skills"),
    path.join(CLAUDE_HOME, "skills"),
    path.join(XDG_CONFIG, "opencode", "skills"),
    path.join(CODEX_HOME, "skills"),
    path.join(HOME, ".cursor", "skills"),
    path.join(HOME, ".gemini", "skills"),
    path.join(PI_AGENT_DIR, "skills"),
    path.join(DSH_HOME, "skills"),
  ];
  return dirs.some((dir) => exists(path.join(dir, name, "SKILL.md")));
}

function cacheHas(name) {
  const roots = [
    path.join(CLAUDE_HOME, "plugins", "cache"),
    path.join(CODEX_HOME, "plugins", "cache"),
    path.join(HOME, ".cache", "opencode", "npm"),
  ];
  const needle = name.toLowerCase();
  const hit = (dir, depth) => {
    if (depth < 0) return false;
    let entries;
    try {
      entries = fs.readdirSync(dir, { withFileTypes: true });
    } catch {
      return false;
    }
    for (const entry of entries) {
      if (!entry.isDirectory()) continue;
      if (entry.name.toLowerCase().includes(needle)) return true;
      // 只下探有限层，避免把整个 node_modules 翻一遍
      if (depth > 0 && hit(path.join(dir, entry.name), depth - 1)) return true;
    }
    return false;
  };
  return roots.some((root) => hit(root, 4));
}

function lockHas(needle) {
  const lock = readJson(path.join(HOME, ".agents", ".skill-lock.json"));
  if (!lock || !lock.skills) return false;
  return Object.values(lock.skills).some((v) => String((v && v.source) || "").toLowerCase().includes(needle));
}

const COMPONENTS = [
  { id: "matt-skills", name: "Matt 的 skills", check: () => skillExists("setup-matt-pocock-skills") || skillExists("grill-me") },
  { id: "ecc", name: "ECC", check: () => exists(path.join(process.cwd(), ".opencode", "ecc-install-state.json")) || cacheHas("ecc") || lockHas("affaan-m/ecc") || lockHas("ecc-universal") },
  { id: "karpathy-skills", name: "Karpathy Skills", check: () => skillExists("karpathy-guidelines") || cacheHas("karpathy") },
  { id: "ponytail", name: "Ponytail", check: () => skillExists("ponytail") || cacheHas("dietrichgebert/ponytail") || cacheHas("ponytail") },
  { id: "spec-kit", name: "Spec Kit", check: () => hasCmd("specify") },
  { id: "graphify", name: "Graphify", check: () => hasCmd("graphify") || skillExists("graphify") },
  { id: "caveman", name: "Caveman", check: () => hasCmd("caveman") || skillExists("caveman") },
  { id: "archify", name: "Archify", check: () => skillExists("archify") },
  { id: "understand-anything", name: "Understand-Anything", check: () => skillExists("understand") || cacheHas("understand-anything") },
  { id: "rtk", name: "RTK", check: () => hasCmd("rtk") },
  { id: "agent-reach", name: "Agent-Reach", check: () => hasCmd("agent-reach") || skillExists("agent-reach") },
];

function readText(file) {
  try {
    return fs.readFileSync(file, "utf8");
  } catch {
    return "";
  }
}

function hookFileHasOur(file) {
  const data = readJson(file);
  if (!data || !data.hooks || !Array.isArray(data.hooks.SessionStart)) return false;
  return data.hooks.SessionStart.some((g) =>
    Array.isArray(g.hooks) && g.hooks.some((h) => typeof h.command === "string" && (h.command.includes("refresh-hook.sh") || h.command.includes("refresh-launcher.mjs")))
  );
}

function catalogCounts(dir, agents) {
  const ref = path.join(dir, "references");
  const out = [];
  for (const agent of agents) {
    const file = path.join(ref, `catalog.${agent}.md`);
    if (!exists(file)) {
      out.push(`${agent}:缺少`);
      continue;
    }
    const text = readText(file);
    const n = (text.match(/^- \*\*/gm) || []).length;
    out.push(`${agent}:${n}`);
  }
  return out.join("  ");
}

function main() {
  const issues = [];
  console.log("skill-butler / 懒人包状态检查");
  console.log(`HOME: ${HOME}`);
  console.log(`Agent 检测: ${detectAgents().join(", ") || "（无）"}`);
  console.log("");

  console.log("== 组件 ==");
  for (const c of COMPONENTS) {
    let ok = false;
    try {
      ok = Boolean(c.check());
    } catch {}
    console.log(`  [${ok ? "已装" : "未装"}] ${c.id}  ${c.name}`);
  }
  console.log("");

  console.log("== skill-butler 运行时 ==");
  const required = ["refresh-common.mjs", "refresh-launcher.mjs", "refresh-worker.mjs", "find.mjs", "agent-install.sh", "config.json"];
  for (const name of required) {
    const file = path.join(RUNTIME_DIR, name);
    const ok = exists(file);
    console.log(`  [${ok ? "ok" : "缺失"}] ${file}`);
    if (!ok) issues.push(`缺少 ${file}`);
  }
  const wrapper = path.join(RUNTIME_DIR, "refresh-hook.sh");
  if (exists(wrapper)) {
    let mode = 0;
    try {
      mode = fs.statSync(wrapper).mode;
    } catch {}
    const exec = (mode & 0o111) !== 0;
    console.log(`  [${exec ? "ok" : "不可执行"}] ${wrapper}`);
    if (!exec) issues.push("refresh-hook.sh 不可执行");
  } else {
    console.log(`  [缺失] ${wrapper}（没有 Claude/Codex 钩子时可不装）`);
  }
  const state = readJson(path.join(RUNTIME_DIR, "state.json"));
  if (state) {
    console.log(`  上次成功刷新: ${state.lastSuccessAt || "（无）"}`);
    if (state.lastError) {
      console.log(`  上次错误: ${state.lastError}`);
      issues.push("上次刷新失败：" + state.lastError);
    }
    if (state.agents) console.log(`  catalog 数量: ${Object.entries(state.agents).map(([a, n]) => `${a}=${n}`).join("  ")}`);
  } else {
    console.log("  还没有 state.json（尚未刷新过）");
    issues.push("还没有成功刷新过索引");
  }
  const config = readJson(path.join(RUNTIME_DIR, "config.json"));
  const skillDirs = config && Array.isArray(config.skillDirs) ? config.skillDirs : [];
  if (!config) issues.push("缺少 config.json");
  if (skillDirs.length) {
    for (const dir of skillDirs) {
      const okSkill = exists(path.join(dir, "SKILL.md"));
      const okRefs = exists(path.join(dir, "references"));
      console.log(`  [${okSkill && okRefs ? "ok" : "不完整"}] ${dir}`);
      if (!okSkill || !okRefs) issues.push(`skill 目录不完整：${dir}`);
      else console.log(`      ${catalogCounts(dir, ["opencode", "claude-code", "codex"])}`);
    }
  } else {
    console.log("  未找到已登记的 skill 目录");
    issues.push("未找到已登记的 skill 目录");
  }
  console.log("");

  console.log("== 启动刷新钩子 ==");
  const claudeSettings = path.join(CLAUDE_HOME, "settings.json");
  const claudeHas = hookFileHasOur(claudeSettings);
  const claudeExists = exists(claudeSettings);
  console.log(`  Claude Code: ${claudeHas ? "已配置" : claudeExists ? "未配置" : "无 settings.json"}`);
  if (!claudeHas && exists(path.join(HOME, ".claude"))) issues.push("Claude Code 的 skill-butler 钩子未配置");
  const codexHooks = path.join(CODEX_HOME, "hooks.json");
  const codexHas = hookFileHasOur(codexHooks);
  console.log(`  Codex: ${codexHas ? "已配置（需在 /hooks 信任）" : exists(codexHooks) ? "未配置" : "无 hooks.json"}`);
  const ocPlugin = path.join(XDG_CONFIG, "opencode", "plugins", "skill-butler.js");
  console.log(`  OpenCode 插件: ${exists(ocPlugin) ? "已安装" : "未安装"}`);
  const piExt = path.join(PI_AGENT_DIR, "extensions", "skill-butler-refresh.ts");
  console.log(`  Pi 扩展: ${exists(piExt) ? "已安装" : "未安装"}`);
  const dshPatch = path.join(DSH_HOME, "cordis.patch.yml");
  const dshHas = readText(dshPatch).includes("skill-butler-refresh");
  console.log(`  DSH patch: ${dshHas ? "已配置" : "未配置"}`);
  console.log("");

  console.log("== 自定义规则 ==");
  const rulesLocal = path.join(XDG_CONFIG, "skill-butler", "rules.md");
  console.log(`  ${rulesLocal}: ${exists(rulesLocal) ? "存在" : "未创建"}`);
  console.log("");

  console.log("== 最近日志 ==");
  const logText = readText(path.join(RUNTIME_DIR, "logs", "refresh.log"));
  const lines = logText.trim() ? logText.trim().split(/\r?\n/).slice(-4) : ["（无日志）"];
  for (const line of lines) console.log(`  ${line}`);
  console.log("");

  if (issues.length) {
    console.log(`检查结果：${issues.length} 项需要关注`);
    for (const issue of issues) console.log(`  - ${issue}`);
  } else {
    console.log("检查结果：OK");
  }
}

try {
  main();
} catch (err) {
  console.error(err && err.stack ? err.stack : err);
  process.exitCode = 1;
}

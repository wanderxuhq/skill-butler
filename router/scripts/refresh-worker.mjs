#!/usr/bin/env node
// skill-butler 索引刷新 worker：扫描懒人包已安装技能 → 写各 Agent catalog → 原子替换
// 只读扫描，不修改任何 skill 源文件；任何失败都保留旧 catalog。
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { fileURLToPath } from "node:url";
import { logLine, readJson } from "./refresh-common.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const RUNTIME_DIR = process.env.SKILL_BUTLER_HOME ? path.resolve(process.env.SKILL_BUTLER_HOME) : HERE;
const HOME = os.homedir();
const LOG_DIR = path.join(RUNTIME_DIR, "logs");
const LOG_FILE = path.join(LOG_DIR, "refresh.log");
const STATE_FILE = path.join(RUNTIME_DIR, "state.json");
const CONFIG_FILE = path.join(RUNTIME_DIR, "config.json");
const LOCK_DIR = path.join(RUNTIME_DIR, "refresh.lock");

const AGENTS = ["claude-code", "codex", "opencode", "pi", "dsh", "gemini", "cursor", "github-copilot"];
const PROJECT_ORDER = [
  "Matt 的 skills",
  "ECC",
  "Karpathy Skills",
  "Ponytail",
  "Spec Kit",
  "Graphify",
  "Caveman",
  "Archify",
  "Understand-Anything",
  "RTK",
  "Agent-Reach",
];

const envDir = (name, fallback) => (process.env[name] ? path.resolve(process.env[name]) : fallback);
const XDG_CONFIG = envDir("XDG_CONFIG_HOME", path.join(HOME, ".config"));
const XDG_CACHE = envDir("XDG_CACHE_HOME", path.join(HOME, ".cache"));
const CLAUDE_HOME = envDir("CLAUDE_CONFIG_DIR", path.join(HOME, ".claude"));
const CODEX_HOME = envDir("CODEX_HOME", path.join(HOME, ".codex"));
const PI_AGENT_DIR = envDir("PI_CODING_AGENT_DIR", path.join(HOME, ".pi", "agent"));
const DSH_HOME = envDir("DSH_HOME", path.join(HOME, ".dsh"));
const SHARED_SKILLS = path.join(HOME, ".agents", "skills");

function log(message) {
  logLine(LOG_DIR, LOG_FILE, "worker", message);
}

function writeAtomic(file, content) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const tmp = `${file}.${process.pid}.${Math.random().toString(36).slice(2)}.tmp`;
  fs.writeFileSync(tmp, content, "utf8");
  try {
    let lastErr;
    for (let attempt = 0; attempt < 3; attempt++) {
      try {
        fs.renameSync(tmp, file);
        return;
      } catch (err) {
        lastErr = err;
        try {
          Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 40);
        } catch {}
      }
    }
    throw lastErr;
  } catch (err) {
    try {
      fs.unlinkSync(tmp);
    } catch {}
    throw err;
  }
}

function stripQuotes(raw) {
  const val = raw.trim();
  if (val.length >= 2 && val.startsWith('"') && val.endsWith('"')) {
    try {
      return JSON.parse(val);
    } catch {
      return val.slice(1, -1).replace(/\\"/g, '"').replace(/\\n/g, "\n");
    }
  }
  if (val.length >= 2 && val.startsWith("'") && val.endsWith("'")) {
    return val.slice(1, -1).replace(/''/g, "'");
  }
  return val.replace(/\s+#.*$/, "").trim();
}

function parseFrontmatter(text) {
  const clean = String(text || "").replace(/^\uFEFF/, "");
  const lines = clean.split(/\r?\n/);
  if (!lines.length || lines[0].trim() !== "---") return {};
  let end = -1;
  for (let i = 1; i < lines.length; i++) {
    if (lines[i].trim() === "---") {
      end = i;
      break;
    }
  }
  if (end < 0) return {};
  const data = {};
  for (let i = 1; i < end; i++) {
    const line = lines[i];
    if (!line.trim() || /^\s/.test(line) || line.trim().startsWith("#")) continue;
    const m = line.match(/^([A-Za-z0-9_-]+):\s*(.*)$/);
    if (!m) continue;
    const key = m[1];
    const val = m[2].trim();

    if (val === "") {
      const cont = [];
      let j = i + 1;
      while (j < end && (lines[j].trim() === "" || /^\s/.test(lines[j]))) {
        if (lines[j].trim()) cont.push(lines[j].trim());
        j++;
      }
      if (cont.length) {
        data[key] = cont.join(" ");
        i = j - 1;
      } else {
        data[key] = "";
      }
      continue;
    }

    if (/^[>|][+-]?$/.test(val)) {
      const block = [];
      let j = i + 1;
      while (j < end) {
        const l = lines[j];
        if (l.trim() === "") {
          block.push("");
          j++;
          continue;
        }
        if (!/^\s/.test(l)) break;
        block.push(l);
        j++;
      }
      const indents = block.filter(Boolean).map((l) => l.match(/^\s*/)[0].length);
      const minIndent = indents.length ? Math.min(...indents) : 0;
      const stripped = block.map((l) => l.slice(minIndent));
      let joined = stripped.join("\n");
      if (val.startsWith(">")) {
        joined = joined
          .split(/\n{2,}/)
          .map((para) => para.split("\n").filter(Boolean).join(" "))
          .join("\n");
      }
      data[key] = joined.trim();
      i = j - 1;
      continue;
    }

    if (val.startsWith('"') || val.startsWith("'")) {
      data[key] = stripQuotes(val);
      continue;
    }
    data[key] = val.replace(/\s+#.*$/, "").trim();
  }
  return data;
}

function normalizeText(text, max = 320) {
  let s = String(text || "").replace(/\s+/g, " ").trim();
  if (!s) return "";
  if (s.length > max) s = s.slice(0, max - 1).replace(/\s+\S*$/, "") + "…";
  return s;
}

function readSkillLock() {
  const byName = new Map();
  const data = readJson(path.join(HOME, ".agents", ".skill-lock.json"));
  if (!data || typeof data.skills !== "object" || !data.skills) return byName;
  for (const [key, value] of Object.entries(data.skills)) {
    if (value && typeof value === "object" && value.source) {
      byName.set(String(key).toLowerCase(), { source: String(value.source) });
    }
  }
  return byName;
}

const SKILL_LOCK = readSkillLock();
function lookupLock(name) {
  return SKILL_LOCK.get(String(name || "").toLowerCase()) || null;
}

function projectFromSource(source) {
  const s = String(source || "").toLowerCase();
  if (!s) return null;
  if (s.includes("mattpocock")) return "Matt 的 skills";
  if (s.includes("affaan-m/ecc") || s.includes("ecc-universal") || s.includes("ecc-agentshield") || s.includes("/ecc") || s.startsWith("ecc")) return "ECC";
  if (s.includes("andrej-karpathy") || s.includes("forrestchang")) return "Karpathy Skills";
  if (s.includes("ponytail")) return "Ponytail";
  if (s.includes("archify")) return "Archify";
  if (s.includes("understand-anything")) return "Understand-Anything";
  if (s.includes("graphify")) return "Graphify";
  if (s.includes("caveman")) return "Caveman";
  if (s.includes("agent-reach")) return "Agent-Reach";
  if (s.includes("spec-kit")) return "Spec Kit";
  return null;
}

function projectFromName(name, folder) {
  const n = String(name || "").toLowerCase();
  const f = String(folder || "").toLowerCase();
  if (!n && !f) return null;
  if (n === "skill-butler" || f === "skill-butler") return null;
  if (n === "archify" || n === "archify-pr" || f === "archify" || f === "archify-pr") return "Archify";
  if (n === "karpathy-guidelines" || f === "karpathy-guidelines") return "Karpathy Skills";
  if (n === "graphify" || f === "graphify") return "Graphify";
  if (n === "agent-reach" || f === "agent-reach") return "Agent-Reach";
  if (n.startsWith("understand") || f.startsWith("understand")) return "Understand-Anything";
  if (n === "ponytail" || n.startsWith("ponytail-") || f === "ponytail" || f.startsWith("ponytail-")) return "Ponytail";
  if (n.startsWith("caveman") || f.startsWith("caveman")) return "Caveman";
  // 通用名（如 tdd / research）可能被第三方 skill 复用，Matt / ECC 只认锁文件或插件来源
  return null;
}

function resolveProject(name, folder) {
  const lock = lookupLock(name) || lookupLock(folder);
  if (lock && lock.source) {
    // 锁文件里有记录就以记录为准：非懒人包来源直接排除，避免同名误收
    return projectFromSource(lock.source);
  }
  return projectFromName(name, folder);
}

function projectFromPluginId(id) {
  const s = String(id || "").toLowerCase();
  if (s.includes("ponytail")) return "Ponytail";
  if (s.includes("karpathy")) return "Karpathy Skills";
  if (s.includes("understand-anything")) return "Understand-Anything";
  if (s.includes("ecc")) return "ECC";
  if (s.includes("mattpocock")) return "Matt 的 skills";
  if (s.includes("caveman")) return "Caveman";
  if (s.includes("graphify")) return "Graphify";
  if (s.includes("agent-reach")) return "Agent-Reach";
  return null;
}

function readSkillEntry(skillFile, folder, priority, projectHint) {
  let text;
  let stat;
  try {
    text = fs.readFileSync(skillFile, "utf8");
    stat = fs.statSync(skillFile);
  } catch {
    return null;
  }
  const fm = parseFrontmatter(text);
  const name = String(fm.name || folder || "").trim().toLowerCase();
  if (!name) return null;
  const safeFolder = folder || path.basename(path.dirname(skillFile));
  if (name === "skill-butler" || safeFolder.toLowerCase() === "skill-butler") return null;
  const project = projectHint || resolveProject(name, safeFolder);
  if (!project) return null;
  const description = normalizeText(fm.description || fm.whenToUse || "");
  return {
    name,
    description: description || "(No description provided)",
    project,
    priority,
    mtimeMs: stat.mtimeMs || 0,
  };
}

function scanSkillsDir(dir, priority, projectHint, add) {
  let entries;
  try {
    entries = fs.readdirSync(dir, { withFileTypes: true });
  } catch {
    return;
  }
  for (const entry of entries) {
    const folder = entry.name;
    if (!folder || folder === "skill-butler" || folder.startsWith(".")) continue;
    const full = path.join(dir, folder);
    let isDir = false;
    try {
      isDir = fs.statSync(full).isDirectory();
    } catch {
      continue;
    }
    if (!isDir) continue;
    const skillFile = path.join(full, "SKILL.md");
    if (!fs.existsSync(skillFile)) continue;
    const item = readSkillEntry(skillFile, folder, priority, projectHint);
    if (item) add(item);
  }
}

function listDirsSafe(dir) {
  try {
    return fs.readdirSync(dir, { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => e.name);
  } catch {
    return [];
  }
}

function loadClaudeEnabledPlugins() {
  const merged = {};
  let found = false;
  for (const name of ["settings.json", "settings.local.json"]) {
    const data = readJson(path.join(CLAUDE_HOME, name));
    if (data && data.enabledPlugins && typeof data.enabledPlugins === "object") {
      found = true;
      Object.assign(merged, data.enabledPlugins);
    }
  }
  return found ? merged : null;
}

function isClaudePluginDisabled(id, enabledMap) {
  return Boolean(enabledMap && Object.prototype.hasOwnProperty.call(enabledMap, id) && enabledMap[id] === false);
}

function isCodexPluginDisabled(id) {
  let raw;
  try {
    raw = fs.readFileSync(path.join(CODEX_HOME, "config.toml"), "utf8");
  } catch {
    return false;
  }
  const escaped = String(id).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  const section = raw.match(new RegExp(`\\[plugins\\."${escaped}"\\]([\\s\\S]*?)(?=\\n\\[|$)`));
  return Boolean(section && /(^|\n)\s*enabled\s*=\s*false\s*(?:\n|$)/.test(section[1]));
}

function scanClaudePlugins(add) {
  const pluginsRoot = path.join(CLAUDE_HOME, "plugins");
  const registryFile = path.join(pluginsRoot, "installed_plugins.json");
  const enabledMap = loadClaudeEnabledPlugins();
  const registry = readJson(registryFile);
  if (registry && registry.plugins && typeof registry.plugins === "object") {
    for (const [id, installs] of Object.entries(registry.plugins)) {
      if (isClaudePluginDisabled(id, enabledMap)) continue;
      const project = projectFromPluginId(id);
      if (!project || !Array.isArray(installs)) continue;
      for (const inst of installs) {
        if (inst && typeof inst.installPath === "string") {
          scanSkillsDir(path.join(inst.installPath, "skills"), 3, project, add);
        }
      }
    }
    return;
  }
  // 没有 installed_plugins.json 时兜底扫缓存：cache/<marketplace>/<plugin>/<version>/skills
  const cacheRoot = path.join(pluginsRoot, "cache");
  for (const marketplace of listDirsSafe(cacheRoot)) {
    for (const plugin of listDirsSafe(path.join(cacheRoot, marketplace))) {
      const id = `${plugin}@${marketplace}`;
      if (isClaudePluginDisabled(id, enabledMap)) continue;
      const project = projectFromPluginId(id);
      if (!project) continue;
      for (const version of listDirsSafe(path.join(cacheRoot, marketplace, plugin))) {
        scanSkillsDir(path.join(cacheRoot, marketplace, plugin, version, "skills"), 3, project, add);
      }
    }
  }
}

function scanCodexPlugins(add) {
  const cacheRoot = path.join(CODEX_HOME, "plugins", "cache");
  for (const marketplace of listDirsSafe(cacheRoot)) {
    for (const plugin of listDirsSafe(path.join(cacheRoot, marketplace))) {
      const id = `${plugin}@${marketplace}`;
      if (isCodexPluginDisabled(id)) continue;
      const project = projectFromPluginId(id);
      if (!project) continue;
      for (const version of listDirsSafe(path.join(cacheRoot, marketplace, plugin))) {
        scanSkillsDir(path.join(cacheRoot, marketplace, plugin, version, "skills"), 3, project, add);
      }
    }
  }
}

function scanOpenCodePlugins(add) {
  const scopeRoot = path.join(XDG_CACHE, "opencode", "npm", "@dietrichgebert");
  for (const name of listDirsSafe(scopeRoot)) {
    if (!name.startsWith("ponytail")) continue;
    const versionRoot = path.join(scopeRoot, name);
    const candidates = [
      path.join(versionRoot, "node_modules", "@dietrichgebert", "ponytail", "skills"),
      path.join(versionRoot, "skills"),
    ];
    for (const cacheKey of listDirsSafe(versionRoot)) {
      candidates.push(
        path.join(versionRoot, cacheKey, "node_modules", "@dietrichgebert", "ponytail", "skills"),
        path.join(versionRoot, cacheKey, "node_modules", "@dietrichgebert", name, "skills"),
        path.join(versionRoot, cacheKey, "skills")
      );
    }
    for (const dir of candidates) {
      if (fs.existsSync(dir)) scanSkillsDir(dir, 3, "Ponytail", add);
    }
  }
}

function createCollector() {
  const map = new Map();
  return {
    add(item) {
      const cur = map.get(item.name);
      if (!cur || item.priority > cur.priority || (item.priority === cur.priority && item.mtimeMs > cur.mtimeMs)) {
        map.set(item.name, item);
      }
    },
    list() {
      return [...map.values()].sort((a, b) => {
        const pa = PROJECT_ORDER.indexOf(a.project);
        const pb = PROJECT_ORDER.indexOf(b.project);
        if (pa !== pb) return (pa < 0 ? 999 : pa) - (pb < 0 ? 999 : pb);
        return a.name.localeCompare(b.name);
      });
    },
  };
}

function collectAgent(agent) {
  const col = createCollector();
  const own = (dir) => scanSkillsDir(dir, 2, null, col.add);
  const shared = () => scanSkillsDir(SHARED_SKILLS, 1, null, col.add);

  if (agent === "claude-code") {
    own(path.join(CLAUDE_HOME, "skills"));
    scanClaudePlugins(col.add);
  } else if (agent === "codex") {
    own(path.join(CODEX_HOME, "skills"));
    shared();
    scanCodexPlugins(col.add);
  } else if (agent === "opencode") {
    own(path.join(XDG_CONFIG, "opencode", "skills"));
    shared();
    scanOpenCodePlugins(col.add);
  } else if (agent === "pi") {
    own(path.join(PI_AGENT_DIR, "skills"));
    shared();
  } else if (agent === "dsh") {
    own(path.join(DSH_HOME, "skills"));
    shared();
  } else if (agent === "gemini") {
    own(path.join(HOME, ".gemini", "skills"));
    own(path.join(HOME, ".gemini", "config", "skills"));
    shared();
  } else if (agent === "cursor") {
    own(path.join(HOME, ".cursor", "skills"));
    shared();
  } else if (agent === "github-copilot") {
    own(path.join(HOME, ".copilot", "skills"));
    shared();
  }
  return col.list();
}

function projectRank(project) {
  const i = PROJECT_ORDER.indexOf(project);
  return i < 0 ? 999 : i;
}

function renderCatalog(agent, skills) {
  const lines = [
    `# skill-butler catalog · ${agent}`,
    "",
    `> Generated at: ${new Date().toISOString()} · Installed lazy-pack skills: ${skills.length}`,
    "> Contains only installed lazy-pack skills visible to this Agent; non-pack and uninstalled skills are excluded.",
    "> After choosing a skill, read that skill's own SKILL.md before acting.",
    "",
  ];
  if (!skills.length) {
    lines.push("(No lazy-pack skills are currently available)", "");
    return lines.join("\n");
  }
  const groups = new Map();
  for (const s of skills) {
    if (!groups.has(s.project)) groups.set(s.project, []);
    groups.get(s.project).push(s);
  }
  const projects = [...groups.keys()].sort((a, b) => projectRank(a) - projectRank(b));
  for (const project of projects) {
    lines.push(`## ${project}`, "");
    for (const s of groups.get(project)) {
      lines.push(`- **${s.name}** — ${s.description}`);
    }
    lines.push("");
  }
  return lines.join("\n");
}

function renderFallback(agentSkills) {
  const union = new Map();
  for (const [agent, skills] of Object.entries(agentSkills)) {
    for (const s of skills) {
      if (!union.has(s.name)) union.set(s.name, { ...s, agents: new Set([agent]) });
      else union.get(s.name).agents.add(agent);
    }
  }
  const list = [...union.values()].sort((a, b) => projectRank(a.project) - projectRank(b.project) || a.name.localeCompare(b.name));
  const lines = [
    "# skill-butler catalog · fallback",
    "",
    `> Generated at: ${new Date().toISOString()} · Deduplicated fallback catalog for when the current Agent cannot be identified (${list.length} skills)`,
    "",
  ];
  if (!list.length) {
    lines.push("(No lazy-pack skills are currently available)", "");
    return lines.join("\n");
  }
  const groups = new Map();
  for (const s of list) {
    if (!groups.has(s.project)) groups.set(s.project, []);
    groups.get(s.project).push(s);
  }
  for (const project of [...groups.keys()].sort((a, b) => projectRank(a) - projectRank(b))) {
    lines.push(`## ${project}`, "");
    for (const s of groups.get(project)) {
      lines.push(`- **${s.name}** — ${s.description} (available: ${[...s.agents].join(", ")})`);
    }
    lines.push("");
  }
  return lines.join("\n");
}

function main() {
  const config = readJson(CONFIG_FILE) || {};
  const configuredAgents = Array.isArray(config.agents)
    ? config.agents.filter((a) => AGENTS.includes(a))
    : AGENTS;
  const agents = configuredAgents.length ? configuredAgents : AGENTS;
  const skillDirs = Array.isArray(config.skillDirs)
    ? config.skillDirs.filter((d) => typeof d === "string" && d)
    : [];

  const agentSkills = {};
  const counts = {};
  for (const agent of agents) {
    const skills = collectAgent(agent);
    agentSkills[agent] = skills;
    counts[agent] = skills.length;
  }
  const fallback = renderFallback(agentSkills);

  let written = 0;
  const skipped = [];
  for (const dir of skillDirs) {
    if (!fs.existsSync(dir)) {
      skipped.push(dir);
      continue;
    }
    const refDir = path.join(dir, "references");
    fs.mkdirSync(refDir, { recursive: true });
    for (const agent of agents) {
      writeAtomic(path.join(refDir, `catalog.${agent}.md`), renderCatalog(agent, agentSkills[agent]));
    }
    writeAtomic(path.join(refDir, "catalog.md"), fallback);
    written++;
  }
  if (written === 0) {
    throw new Error(`no existing target skillDirs (configured: ${skillDirs.length}, skipped: ${skipped.length})`);
  }

  const state = {
    lastSuccessAt: new Date().toISOString(),
    agents: counts,
    writtenDirs: written,
    skippedDirs: skipped,
  };
  writeAtomic(STATE_FILE, JSON.stringify(state, null, 2) + "\n");
  log(`ok: ${agents.map((a) => `${a}=${counts[a]}`).join(", ")}; wrote=${written}${skipped.length ? `; skipped=${skipped.length}` : ""}`);
}

try {
  main();
} catch (err) {
  try {
    log(`error: ${err && err.stack ? err.stack : err}`);
    const prev = readJson(STATE_FILE) || {};
    writeAtomic(STATE_FILE, JSON.stringify({ ...prev, lastAttemptAt: new Date().toISOString(), lastError: String(err && err.message ? err.message : err) }, null, 2) + "\n");
  } catch {}
  process.exitCode = 1;
} finally {
  try {
    fs.rmSync(LOCK_DIR, { recursive: true, force: true });
  } catch {}
}

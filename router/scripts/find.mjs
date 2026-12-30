#!/usr/bin/env node
// skill-butler 本地候选检索：按任务描述给当前 Agent 的 catalog 打分，输出 Top N 候选，省 token
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const HOME = os.homedir();
const RUNTIME_DIR = process.env.SKILL_BUTLER_HOME
  ? path.resolve(process.env.SKILL_BUTLER_HOME)
  : path.join(HOME, ".local/share/agent-lazy-pack");

const HINTS = [
  { test: /架构|流程图|时序图|画图|图表|可视化|diagram|architect|flow|sequence|erd/i, add: ["archify", "architect", "diagram", "workflow", "sequence", "erd", "visualize", "draw", "canvas"] },
  { test: /审查|评审|review|audit|检查/i, add: ["review", "audit", "standards", "spec"] },
  { test: /测试|tdd|test/i, add: ["test", "tdd", "red-green-refactor"] },
  { test: /需求|规格|spec|要求|prd/i, add: ["spec", "requirement", "interview", "grill", "clarify"] },
  { test: /调试|修.*bug|报错|崩溃|debug|diagnos|故障/i, add: ["bug", "debug", "diagnose", "debugging", "fix", "regression"] },
  { test: /文档|docs|documentation|说明/i, add: ["doc", "docs", "documentation", "guide", "reference"] },
  { test: /重构|模块|架构设计|deep module|refactor/i, add: ["design", "module", "architecture", "refactor", "codebase"] },
  { test: /理解.*代码|代码库|知识图谱|源码|codebase|understand/i, add: ["understand", "codebase", "graph", "knowledge", "explain", "architecture"] },
  { test: /计划|规划|拆.*任务|ticket|排期|plan/i, add: ["plan", "task", "ticket", "wayfinder", "spec", "triage"] },
  { test: /调研|研究|research|查资料/i, add: ["research", "investigate", "source"] },
  { test: /提交|pull request|拉取请求|\bpr\b|合并请求/i, add: ["pr", "pull request", "commit"] },
  { test: /交接|handoff|上下文压缩/i, add: ["handoff", "compact", "session"] },
  { test: /前端|界面|ui|ux|设计/i, add: ["ui", "design", "frontend", "prototype", "visual"] },
  { test: /安全|security|漏洞/i, add: ["security", "audit", "risk"] },
  { test: /数据|抓取|爬虫|搜索|联网|网页|抓包/i, add: ["data", "scrape", "search", "web", "reach"] },
  { test: /复盘|retro|回顾/i, add: ["retro", "retrospective", "review"] },
];

function usage() {
  console.log(`Usage: find.mjs [--agent <agent>] [--limit N] "<task description>"
Examples:
  node find.mjs --agent opencode "draw a system architecture diagram"
  node find.mjs --agent claude-code --limit 8 "review this PR"`);
}

function parseArgs(argv) {
  let agent = null;
  let limit = 5;
  let help = false;
  const words = [];
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === "--help" || arg === "-h") help = true;
    else if (arg === "--agent" || arg === "-a") agent = argv[++i] || null;
    else if (arg.startsWith("--agent=")) agent = arg.slice("--agent=".length);
    else if (arg === "--limit" || arg === "-n") limit = Number(argv[++i]) || 5;
    else if (arg.startsWith("--limit=")) limit = Number(arg.slice("--limit=".length)) || 5;
    else if (arg.startsWith("-")) {
      // 未知识别为查询词（比如 -foo 的误用），保持宽松
      words.push(arg);
    } else words.push(arg);
  }
  return { agent, limit: Math.max(1, Math.min(20, limit)), query: words.join(" ").trim(), help };
}

function findCatalog(agent) {
  const config = (() => {
    try {
      return JSON.parse(fs.readFileSync(path.join(RUNTIME_DIR, "config.json"), "utf8"));
    } catch {
      return {};
    }
  })();
  const dirs = Array.isArray(config.skillDirs) && config.skillDirs.length
    ? config.skillDirs
    : [path.join(HOME, ".agents/skills/skill-butler")];
  const names = agent ? [`catalog.${agent}.md`, "catalog.md"] : ["catalog.md"];
  for (const name of names) {
    for (const dir of dirs) {
      const file = path.join(dir, "references", name);
      if (fs.existsSync(file)) return { file, fallback: agent && name === "catalog.md" };
    }
  }
  return null;
}

function parseCatalog(text) {
  const entries = [];
  let project = "Uncategorized";
  for (const line of text.split(/\r?\n/)) {
    if (line.startsWith("## ")) {
      project = line.slice(3).trim();
      continue;
    }
    const m = line.match(/^- \*\*(.+?)\*\* — (.*)$/);
    if (m) entries.push({ name: m[1], description: m[2], project });
  }
  return entries;
}

function queryTerms(query) {
  const lower = query.toLowerCase();
  const terms = new Set();
  for (const m of lower.matchAll(/[a-z0-9][a-z0-9+#._-]*/g)) {
    if (m[0].length >= 2) terms.add(m[0]);
  }
  for (const run of lower.match(/\p{Script=Han}+/gu) || []) {
    if (run.length === 1) terms.add(run);
    for (let i = 0; i + 1 < run.length; i++) terms.add(run.slice(i, i + 2));
  }
  for (const hint of HINTS) {
    if (hint.test.test(lower)) {
      for (const w of hint.add) terms.add(w.toLowerCase());
    }
  }
  return { lower, terms: [...terms] };
}

function score(entry, lowerQuery, terms) {
  const name = entry.name.toLowerCase();
  const project = entry.project.toLowerCase();
  const desc = entry.description.toLowerCase();
  let total = 0;
  for (const term of terms) {
    if (name.includes(term)) total += 8;
    if (project.includes(term)) total += 3;
    if (desc.includes(term)) total += 1;
  }
  if (terms.some((t) => t.length >= 3) && desc.includes(lowerQuery)) total += 5;
  return total;
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help || !args.query) {
    usage();
    process.exit(args.help ? 0 : 2);
  }
  const found = findCatalog(args.agent);
  if (!found) {
    console.error("Catalog not found. Run ./install.sh --only skill-butler first, or check $HOME/.local/share/agent-lazy-pack/config.json");
    process.exit(1);
  }
  const entries = parseCatalog(fs.readFileSync(found.file, "utf8"));
  const { lower, terms } = queryTerms(args.query);
  const ranked = entries
    .map((e) => ({ ...e, score: score(e, lower, terms) }))
    .filter((e) => e.score > 0)
    .sort((a, b) => b.score - a.score || a.name.localeCompare(b.name))
    .slice(0, args.limit);

  console.log(`Agent: ${args.agent || "fallback"} · catalog: ${found.file}${found.fallback ? " (agent catalog not found; using fallback)" : ""}`);
  if (!ranked.length) {
    console.log(`No candidate matched "${args.query}"; handle the task as normal conversation, or name a skill directly.`);
    return;
  }
  ranked.forEach((e, i) => {
    console.log(`${i + 1}. ${e.name}（${e.project}，score ${e.score}）— ${e.description}`);
  });
}

try {
  main();
} catch (err) {
  console.error(err && err.message ? err.message : err);
  process.exitCode = 1;
}

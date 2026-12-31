#!/usr/bin/env node
// 校验 skills/ 源文件：frontmatter schema、重名/别名/trigger 冲突、引用路径、routes.tsv 目标
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

export const PACK_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
export const SKILLS_DIR = path.join(PACK_ROOT, "skills");
export const SHARED_DIR = path.join(PACK_ROOT, "shared");
const ROUTES_FILE = path.join(PACK_ROOT, "tests", "routes.tsv");
const NAME_RE = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const STATUSES = new Set(["stable", "experimental", "deprecated"]);
const INVOCATIONS = new Set(["model", "user"]);

export function parseFrontmatter(text) {
  const clean = String(text || "").replace(/^\uFEFF/, "");
  const lines = clean.split(/\r?\n/);
  if (lines[0]?.trim() !== "---") return { data: {}, body: clean };
  let end = -1;
  for (let i = 1; i < lines.length; i++) {
    if (lines[i].trim() === "---") {
      end = i;
      break;
    }
  }
  if (end < 0) return { data: {}, body: clean };
  const data = {};
  for (let i = 1; i < end; i++) {
    const line = lines[i];
    if (!line.trim() || /^\s/.test(line) || line.trim().startsWith("#")) continue;
    const m = line.match(/^([A-Za-z0-9_-]+):\s*(.*)$/);
    if (!m) continue;
    const key = m[1];
    let raw = m[2].trim();
    if (raw.startsWith("[") && raw.endsWith("]")) {
      const inner = raw.slice(1, -1).trim();
      data[key] = inner
        ? inner.split(",").map((part) => {
            let v = part.trim();
            if ((v.startsWith('"') && v.endsWith('"')) || (v.startsWith("'") && v.endsWith("'"))) {
              v = v.slice(1, -1);
            }
            return v;
          })
        : [];
    } else if (raw.startsWith('"') || raw.startsWith("'")) {
      if (raw.startsWith('"')) {
        try {
          data[key] = JSON.parse(raw);
        } catch {
          data[key] = raw.slice(1, -1);
        }
      } else {
        data[key] = raw.slice(1, -1).replace(/''/g, "'");
      }
    } else {
      raw = raw.replace(/\s+#.*$/, "").trim();
      data[key] = raw;
    }
  }
  return { data, body: lines.slice(end + 1).join("\n") };
}

export function loadSkills() {
  if (!fs.existsSync(SKILLS_DIR)) return [];
  const dirs = fs
    .readdirSync(SKILLS_DIR, { withFileTypes: true })
    .filter((e) => e.isDirectory() && !e.name.startsWith("."))
    .map((e) => e.name)
    .sort();
  return dirs.map((dir) => {
    const skillDir = path.join(SKILLS_DIR, dir);
    const file = path.join(skillDir, "SKILL.md");
    const raw = fs.existsSync(file) ? fs.readFileSync(file, "utf8") : "";
    const { data, body } = parseFrontmatter(raw);
    return { dir, skillDir, file, data, body, raw };
  });
}

function listSharedFiles(prefix = "") {
  const out = [];
  const base = path.join(SHARED_DIR, prefix);
  if (!fs.existsSync(base)) return out;
  for (const entry of fs.readdirSync(base, { withFileTypes: true })) {
    const rel = path.join(prefix, entry.name);
    if (entry.isDirectory()) out.push(...listSharedFiles(rel));
    else out.push(rel.split(path.sep).join("/"));
  }
  return out;
}

export function validateSkills({ silent = false } = {}) {
  const errors = [];
  const warnings = [];
  const skills = loadSkills();
  const sharedFiles = new Set(listSharedFiles());
  const names = new Map();
  const aliases = new Map();
  const triggers = new Map();

  if (!skills.length) errors.push("skills/ 下没有 skill 目录");
  if (skills.some((s) => s.dir === "skill-butler") === false) errors.push("缺少 skills/skill-butler");

  for (const skill of skills) {
    const { dir, data, body, file } = skill;
    const where = `skills/${dir}/SKILL.md`;
    const name = String(data.name || "");

    if (!name) errors.push(`${where}: 缺少 frontmatter name`);
    else if (name !== dir) errors.push(`${where}: name "${name}" 与目录名 "${dir}" 不一致`);
    if (name && !NAME_RE.test(name)) errors.push(`${where}: name 必须是小写 kebab-case`);

    if (!data.description || !String(data.description).trim()) errors.push(`${where}: 缺少 description`);
    else if (String(data.description).length > 1024) errors.push(`${where}: description 超过 1024 字符`);

    if (!data.version || !/^\d+\.\d+\.\d+/.test(String(data.version))) errors.push(`${where}: version 需要 semver（如 1.0.0）`);
    if (!STATUSES.has(String(data.status))) errors.push(`${where}: status 必须是 ${[...STATUSES].join("/")}`);
    if (!INVOCATIONS.has(String(data.invocation))) errors.push(`${where}: invocation 必须是 ${[...INVOCATIONS].join("/")}`);

    if (!Array.isArray(data.triggers) || data.triggers.length === 0) errors.push(`${where}: triggers 必须是非空数组`);
    else if (String(data.invocation) === "model") {
      for (const trigger of data.triggers) {
        const key = String(trigger).trim().toLowerCase();
        if (!key) errors.push(`${where}: triggers 中有空值`);
        else if (triggers.has(key) && triggers.get(key) !== name) {
          errors.push(`${where}: trigger "${trigger}" 同时出现在 ${triggers.get(key)} 与 ${name}`);
        } else triggers.set(key, name);
      }
    }

    if (data.modes !== undefined && !Array.isArray(data.modes)) errors.push(`${where}: modes 应该是数组`);
    if (data.aliases !== undefined && !Array.isArray(data.aliases)) errors.push(`${where}: aliases 应该是数组`);

    if (name) {
      if (names.has(name)) errors.push(`${where}: skill 名称重复`);
      names.set(name, dir);
    }
    for (const alias of data.aliases || []) {
      const a = String(alias);
      if (!NAME_RE.test(a)) errors.push(`${where}: alias "${a}" 不是 kebab-case`);
      if (aliases.has(a) && aliases.get(a) !== name) errors.push(`${where}: alias "${a}" 重复`);
      aliases.set(a, name);
    }

    // 检查正文里的 references/... 引用
    const refRe = /references\/[A-Za-z0-9._/-]+/g;
    for (const m of body.matchAll(refRe)) {
      const ref = m[0].replace(/[.,;:)]+$/, "");
      if (ref === "references/catalog.md") continue; // 由 build.mjs 生成
      if (ref.startsWith("references/shared/")) {
        const sharedRel = ref.slice("references/shared/".length);
        if (!sharedFiles.has(sharedRel)) errors.push(`${where}: 引用的共享文件不存在：shared/${sharedRel}`);
      } else if (!fs.existsSync(path.join(skill.skillDir, ref))) {
        errors.push(`${where}: 引用的文件不存在：${ref}`);
      }
    }
    if (!body.trim()) warnings.push(`${where}: 正文为空`);
  }

  for (const [alias, owner] of aliases) {
    if (names.has(alias) && names.get(alias) !== owner) errors.push(`alias "${alias}" 与已有 skill 重名`);
  }

  // routes.tsv：期望的 primary 必须是存在且 model-invoked 的 skill
  if (fs.existsSync(ROUTES_FILE)) {
    const byName = new Map(skills.map((s) => [s.dir, s]));
    for (const [idx, line] of fs.readFileSync(ROUTES_FILE, "utf8").split(/\r?\n/).entries()) {
      if (!line.trim() || line.startsWith("#")) continue;
      const [prompt, expected] = line.split("\t");
      if (!prompt || !expected) {
        errors.push(`tests/routes.tsv:${idx + 1}: 需要两列 prompt<TAB>expected_primary`);
        continue;
      }
      const skill = byName.get(expected.trim());
      if (!skill) errors.push(`tests/routes.tsv:${idx + 1}: 未知 skill "${expected}"`);
      else if (String(skill.data.invocation) !== "model") errors.push(`tests/routes.tsv:${idx + 1}: ${expected} 不是 model-invoked`);
    }
  }

  if (!silent) {
    for (const w of warnings) console.warn(`[warn] ${w}`);
    if (errors.length) {
      for (const e of errors) console.error(`[error] ${e}`);
      console.error(`validate-skills: ${errors.length} error(s)`);
    } else {
      console.log(`validate-skills: ok (${skills.length} skills, ${warnings.length} warning(s))`);
    }
  }
  return { skills, errors, warnings, ok: errors.length === 0 };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const result = validateSkills();
  process.exitCode = result.ok ? 0 : 1;
}

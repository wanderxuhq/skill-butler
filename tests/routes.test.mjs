// 路由回归：用 frontmatter 的 triggers/aliases 做确定性打分，断言每条任务只落到一个主 skill
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import assert from "node:assert/strict";
import { PACK_ROOT, loadSkills } from "../scripts/validate-skills.mjs";

const ROUTES_FILE = path.join(PACK_ROOT, "tests", "routes.tsv");
const skills = loadSkills().filter((s) => s.dir !== "skill-butler" && String(s.data.invocation) === "model");

function escapeRegExp(s) {
  return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

export function scoreSkill(skill, prompt) {
  const text = String(prompt).toLowerCase();
  let score = 0;
  for (const name of [skill.dir, ...(skill.data.aliases || []).map(String)]) {
    const re = new RegExp(`(^|[^a-z0-9-])${escapeRegExp(name.toLowerCase())}([^a-z0-9-]|$)`);
    if (re.test(text)) score += 100;
  }
  for (const trigger of (skill.data.triggers || []).map(String)) {
    const t = trigger.toLowerCase();
    if (t && text.includes(t)) score += t.length * 4 + 8;
  }
  return score;
}

function rank(prompt) {
  return skills
    .map((s) => ({ name: s.dir, score: scoreSkill(s, prompt) }))
    .sort((a, b) => b.score - a.score || a.name.localeCompare(b.name));
}

const rows = fs
  .readFileSync(ROUTES_FILE, "utf8")
  .split(/\r?\n/)
  .map((line) => line.trim())
  .filter((line) => line && !line.startsWith("#"))
  .map((line, i) => {
    const [prompt, expected, ...rest] = line.split("\t");
    assert.ok(prompt && expected && rest.length === 0, `tests/routes.tsv:${i + 1} 需要两列 prompt<TAB>expected`);
    return { prompt, expected };
  });

for (const { prompt, expected } of rows) {
  test(`${prompt} -> ${expected}`, () => {
    const ranked = rank(prompt);
    assert.notEqual(ranked[0].score, 0, `no trigger/alias matched: ${JSON.stringify(prompt)}`);
    assert.equal(ranked[0].name, expected, `top candidates: ${JSON.stringify(ranked.slice(0, 3))}`);
    if (ranked[1].score === ranked[0].score) {
      assert.fail(`ambiguous top score between ${ranked[0].name} and ${ranked[1].name}`);
    }
  });
}

// build + dev-link 回归：产物自包含、catalog 完整、dev-link 冲突保护/备份
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { PACK_ROOT } from "../scripts/validate-skills.mjs";

const BUILD = path.join(PACK_ROOT, "scripts", "build.mjs");
const DEV_LINK = path.join(PACK_ROOT, "scripts", "dev-link.sh");
const DIST = path.join(PACK_ROOT, "dist", "skills");
const SHARED_REF_RE = /references\/shared\/[A-Za-z0-9._-]+/g;

function run(bin, args, opts = {}) {
  return spawnSync(bin, args, { encoding: "utf8", ...opts });
}

test("build produces self-contained skills and a complete catalog", () => {
  const res = run(process.execPath, [BUILD], { cwd: PACK_ROOT });
  assert.equal(res.status, 0, res.stderr);

  const skillDirs = fs.readdirSync(DIST, { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => e.name);
  assert.equal(skillDirs.length, 9);
  const walk = (dir) => fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const p = path.join(dir, e.name);
    return e.isDirectory() ? walk(p) : [p];
  });
  for (const name of skillDirs) {
    const dir = path.join(DIST, name);
    for (const file of walk(dir).filter((f) => f.endsWith(".md"))) {
      const text = fs.readFileSync(file, "utf8");
      for (const ref of new Set((text.match(SHARED_REF_RE) || []).map((r) => r.replace(/[.,;:)]+$/, "")))) {
        assert.ok(fs.existsSync(path.join(dir, ref)), `${name}: missing ${ref} referenced by ${path.relative(dir, file)}`);
      }
    }
  }

  const catalog = fs.readFileSync(path.join(DIST, "skill-butler", "references", "catalog.md"), "utf8");
  for (const name of skillDirs.filter((n) => n !== "skill-butler")) {
    assert.match(catalog, new RegExp(`^- \\*\\*${name}\\*\\* — `, "m"));
  }
  assert.doesNotMatch(catalog, /^- \*\*skill-butler\*\* — /m);
  assert.match(catalog, /aliases: code-review/);
});

test("dev-link links dist skills, refuses conflicts, backs up with --force", () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "sb-dev-link-"));
  try {
    const home = path.join(tmp, "home");
    const target = path.join(tmp, "skills");
    fs.mkdirSync(home, { recursive: true });
    const env = { ...process.env, HOME: home };

    let res = run("bash", [DEV_LINK, "--no-build", "--target", target], { env });
    assert.equal(res.status, 0, res.stderr);
    const names = fs.readdirSync(DIST);
    for (const name of names) {
      const link = path.join(target, name);
      assert.ok(fs.lstatSync(link).isSymbolicLink(), `${name} should be a symlink`);
      assert.equal(fs.realpathSync(link), fs.realpathSync(path.join(DIST, name)));
    }

    // 旧 skill 被删除后，重新 dev-link 应清掉自己留下的失效软链
    const stale = path.join(target, "removed-skill");
    fs.symlinkSync(path.join(DIST, "removed-skill"), stale);
    res = run("bash", [DEV_LINK, "--no-build", "--target", target], { env });
    assert.equal(res.status, 0, res.stderr);
    assert.throws(() => fs.lstatSync(stale), /ENOENT/);

    // 真实目录冲突：不带 --force 整体拒绝且不改动现有链接
    fs.unlinkSync(path.join(target, "review"));
    fs.mkdirSync(path.join(target, "review"));
    fs.writeFileSync(path.join(target, "review", "keep.txt"), "user data");
    res = run("bash", [DEV_LINK, "--no-build", "--target", target], { env });
    assert.notEqual(res.status, 0);
    assert.match(res.stderr, /冲突/);
    assert.ok(fs.lstatSync(path.join(target, "clarify")).isSymbolicLink());

    res = run("bash", [DEV_LINK, "--no-build", "--force", "--target", target], { env });
    assert.equal(res.status, 0, res.stderr);
    assert.ok(fs.lstatSync(path.join(target, "review")).isSymbolicLink());
    const backups = fs.readdirSync(path.join(target, ".skill-butler-dev-backup"));
    assert.equal(backups.length, 1);
    const backupFile = path.join(target, ".skill-butler-dev-backup", backups[0], "review", "keep.txt");
    assert.equal(fs.readFileSync(backupFile, "utf8"), "user data");
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});

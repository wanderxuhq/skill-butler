#!/usr/bin/env node
// skill-butler 自测：不联网、不读真实 HOME，全部在临时目录里跑
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const WORKER = path.join(HERE, "refresh-worker.mjs");
const HOOKS = path.join(HERE, "install-hooks.mjs");
const LAUNCHER = path.join(HERE, "refresh-launcher.mjs");
const FIND = path.join(HERE, "find.mjs");
const STATUS = path.join(HERE, "status.mjs");
const UNINSTALL = path.join(HERE, "uninstall.mjs");
const INSTALL = path.resolve(HERE, "..", "..", "install.sh");

let checks = 0;
function check(value, message) {
  checks++;
  assert.ok(value, message);
}

function write(file, content) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, content, "utf8");
}

function baseEnv(home, extra = {}) {
  return { HOME: home, PATH: process.env.PATH || "/usr/bin:/bin", LANG: "C.UTF-8", ...extra };
}

function runNode(script, args, env, cwd = process.cwd()) {
  return spawnSync(process.execPath, [script, ...args], {
    env,
    cwd,
    encoding: "utf8",
  });
}

function sleepMs(ms) {
  try {
    Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);
  } catch {
    const end = Date.now() + ms;
    while (Date.now() < end) {}
  }
}

function writeSkill(dir, name, description, sourceYaml) {
  write(
    path.join(dir, name, "SKILL.md"),
    `---\nname: ${name}\ndescription: ${sourceYaml ?? description}\n---\n\n# ${name}\n`
  );
}

function testWorker() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "sb-selftest-worker-"));
  try {
    const home = path.join(root, "home");
    const runtime = path.join(root, "runtime");
    const target = path.join(root, "installed", "skill-butler");
    fs.mkdirSync(path.join(target, "references"), { recursive: true });

    // 锁文件：ttd 属于懒人包；third-party 来源不是懒人包
    write(
      path.join(home, ".agents", ".skill-lock.json"),
      JSON.stringify({
        version: 3,
        skills: {
          tdd: { source: "mattpocock/skills" },
          "third-party": { source: "someone/other-repo" },
        },
      })
    );
    writeSkill(path.join(home, ".agents", "skills"), "tdd", "", ">-\n  Test first.\n  Red green refactor.");
    writeSkill(path.join(home, ".agents", "skills"), "third-party", "should not appear");
    writeSkill(path.join(home, ".agents", "skills"), "archify", "", "'Draw: \"arch\" #1'");

    // Claude：同名插件应压过普通 skills 目录；没有锁记录的通用名 research 不能被猜成 Matt
    writeSkill(path.join(home, ".claude", "skills"), "research", "third party research");
    writeSkill(path.join(home, ".claude", "skills"), "ponytail", "own ponytail");
    const ponytailPlugin = path.join(home, ".claude", "plugins", "cache", "ponytail", "ponytail", "5.4.0");
    writeSkill(path.join(ponytailPlugin, "skills"), "ponytail", "plugin ponytail");
    const eccPlugin = path.join(home, ".claude", "plugins", "cache", "ecc", "ecc", "2.2.3");
    writeSkill(path.join(eccPlugin, "skills"), "ecc-disabled-skill", "disabled plugin skill");
    write(
      path.join(home, ".claude", "plugins", "installed_plugins.json"),
      JSON.stringify({
        version: 2,
        plugins: {
          "ponytail@ponytail": [{ installPath: ponytailPlugin }],
          "ecc@ecc": [{ installPath: eccPlugin }],
        },
      })
    );
    write(
      path.join(home, ".claude", "settings.json"),
      JSON.stringify({ enabledPlugins: { "ponytail@ponytail": true, "ecc@ecc": false } })
    );

    // OpenCode 插件缓存：只有定点路径会被扫到
    const ocPlugin = path.join(
      home, ".cache", "opencode", "npm", "@dietrichgebert", "ponytail@latest", "1798628822567",
      "node_modules", "@dietrichgebert", "ponytail"
    );
    writeSkill(path.join(ocPlugin, "skills"), "ponytail", "opencode plugin ponytail");

    const config = {
      skillDirs: [target],
      agents: ["claude-code", "codex", "opencode", "pi"],
      minIntervalMs: 120000,
    };
    write(path.join(runtime, "config.json"), JSON.stringify(config));
    const env = baseEnv(home, { SKILL_BUTLER_HOME: runtime });

    let r = runNode(WORKER, [], env);
    check(r.status === 0, `worker failed: ${r.stderr || r.stdout}`);

    const readCatalog = (agent) =>
      fs.readFileSync(path.join(target, "references", `catalog.${agent}.md`), "utf8");
    const codex = readCatalog("codex");
    const claude = readCatalog("claude-code");
    const opencode = readCatalog("opencode");
    const fallback = fs.readFileSync(path.join(target, "references", "catalog.md"), "utf8");

    // frontmatter：折叠块和单引号都能解析
    check(codex.includes("- **tdd** — Test first. Red green refactor."), "folded description parse failed");
    check(codex.includes("- **archify** — Draw: \"arch\" #1"), "quoted description parse failed");
    check(!codex.includes("third-party"), "non-pack source leaked into codex catalog");
    check(claude.includes("- **ponytail** — plugin ponytail"), "plugin priority over own skill failed");
    check(!claude.includes("own ponytail"), "own duplicate should lose to plugin");
    check(!claude.includes("research"), "generic third-party name leaked into claude catalog");
    check(!claude.includes("ecc-disabled-skill"), "disabled Claude plugin leaked into catalog");
    check(!claude.includes("**tdd**") && !claude.includes("**archify**"), "Claude should not see shared .agents skills");
    check(opencode.includes("- **ponytail** — opencode plugin ponytail"), "OpenCode plugin cache scan failed");
    check(opencode.includes("**tdd**") && opencode.includes("**archify**"), "shared skills missing in opencode catalog");
    check(!opencode.includes("third-party"), "non-pack source leaked into opencode catalog");
    check(fallback.includes("**tdd**") && fallback.includes("(available:"), "fallback catalog missing tdd/availability");

    // worker 失败时保留旧 catalog 和旧的 lastSuccessAt
    const stateBefore = JSON.parse(fs.readFileSync(path.join(runtime, "state.json"), "utf8"));
    check(typeof stateBefore.lastSuccessAt === "string", "state missing lastSuccessAt");
    write(path.join(runtime, "config.json"), JSON.stringify({ ...config, skillDirs: [path.join(root, "missing")] }));
    r = runNode(WORKER, [], env);
    check(r.status === 1, "worker should fail when no target skillDir exists");
    check(readCatalog("codex") === codex, "failed worker must keep old catalog");
    const stateAfter = JSON.parse(fs.readFileSync(path.join(runtime, "state.json"), "utf8"));
    check(stateAfter.lastSuccessAt === stateBefore.lastSuccessAt, "failed worker must keep lastSuccessAt");
    check(typeof stateAfter.lastError === "string", "failed worker should record lastError");
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}

function testHooks() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "sb-selftest-hooks-"));
  try {
    const home = path.join(root, "home");
    const runtime = path.join(root, "runtime");
    fs.mkdirSync(runtime, { recursive: true });
    for (const name of ["refresh-launcher.mjs", "refresh-common.mjs"]) {
      fs.copyFileSync(path.join(HERE, name), path.join(runtime, name));
    }
    write(
      path.join(home, ".claude", "settings.json"),
      JSON.stringify({
        env: { KEEP: "1" },
        hooks: {
          SessionStart: [{ matcher: "startup", hooks: [{ type: "command", command: "echo existing" }] }],
          PreToolUse: [{ matcher: "Bash", hooks: [{ type: "command", command: "echo pre" }] }],
        },
      })
    );
    write(
      path.join(home, ".codex", "hooks.json"),
      JSON.stringify({ hooks: { PreToolUse: [{ matcher: "Bash", hooks: [{ type: "command", command: "echo codex-pre" }] }] } })
    );
    write(
      path.join(home, ".dsh", "cordis.patch.yml"),
      "- insert:\n    - id: existing-plugin\n      name: existing-plugin\n"
    );
    const env = baseEnv(home);
    let r = runNode(HOOKS, [runtime], env);
    check(r.status === 0, `install-hooks failed: ${r.stderr || r.stdout}`);

    const claude = JSON.parse(fs.readFileSync(path.join(home, ".claude", "settings.json"), "utf8"));
    check(claude.env.KEEP === "1", "existing Claude settings lost");
    check(claude.hooks.PreToolUse.length === 1, "existing PreToolUse lost");
    const claudeOwn = claude.hooks.SessionStart.flatMap((g) => g.hooks || []).filter((h) => String(h.command).includes("refresh-hook.sh"));
    check(claudeOwn.length === 1, "Claude hook count wrong");
    check(claudeOwn[0].command.includes("claude") && claudeOwn[0].async === true, "Claude hook command/async wrong");
    check(claude.hooks.SessionStart.some((g) => (g.hooks || []).some((h) => h.command === "echo existing")), "existing Claude hook lost");

    const wrapper = path.join(runtime, "refresh-hook.sh");
    check(fs.existsSync(wrapper), "hook wrapper missing");
    check((fs.statSync(wrapper).mode & 0o111) !== 0, "hook wrapper not executable");
    const wrapperText = fs.readFileSync(wrapper, "utf8");
    check(wrapperText.includes(process.execPath), "wrapper should use absolute node path");
    check(wrapperText.includes("refresh-launcher.mjs"), "wrapper should call launcher");

    // 即使非交互 shell 的 PATH 里没有 node，wrapper 也要能跑
    r = spawnSync(wrapper, ["manual"], { env: { HOME: home, PATH: "/usr/bin:/bin" }, encoding: "utf8" });
    check(r.status === 0, `wrapper failed under stripped PATH: ${r.stderr || r.stdout}`);

    const dshPatch = fs.readFileSync(path.join(home, ".dsh", "cordis.patch.yml"), "utf8");
    check(dshPatch.includes("existing-plugin") && dshPatch.includes("skill-butler-refresh"), "DSH patch merge wrong");
    check(fs.existsSync(path.join(home, ".config", "opencode", "plugins", "skill-butler.js")), "OpenCode plugin missing");
    check(fs.existsSync(path.join(home, ".pi", "agent", "extensions", "skill-butler-refresh.ts")), "Pi extension missing");

    // 幂等：再跑一遍内容完全不变，且自己只留一条
    const before = {
      claude: fs.readFileSync(path.join(home, ".claude", "settings.json"), "utf8"),
      codex: fs.readFileSync(path.join(home, ".codex", "hooks.json"), "utf8"),
      dsh: dshPatch,
    };
    r = runNode(HOOKS, [runtime], env);
    check(r.status === 0, "second install-hooks failed");
    check(fs.readFileSync(path.join(home, ".claude", "settings.json"), "utf8") === before.claude, "Claude settings not idempotent");
    check(fs.readFileSync(path.join(home, ".codex", "hooks.json"), "utf8") === before.codex, "Codex hooks not idempotent");
    check(fs.readFileSync(path.join(home, ".dsh", "cordis.patch.yml"), "utf8") === before.dsh, "DSH patch not idempotent");

    // --agents 只留 Claude + OpenCode：Codex/Pi/DSH 的 skill-butler 钩子要移除，用户自己的保留
    r = runNode(HOOKS, [runtime, "--agents", "claude-code,opencode"], env);
    check(r.status === 0, `selective install-hooks failed: ${r.stderr || r.stdout}`);
    const claudeSelective = fs.readFileSync(path.join(home, ".claude", "settings.json"), "utf8");
    const codexSelective = fs.readFileSync(path.join(home, ".codex", "hooks.json"), "utf8");
    const dshSelective = fs.readFileSync(path.join(home, ".dsh", "cordis.patch.yml"), "utf8");
    check(claudeSelective.includes("refresh-hook.sh") && claudeSelective.includes("echo existing"), "selective Claude hook wrong");
    check(!codexSelective.includes("refresh-hook.sh") && codexSelective.includes("echo codex-pre"), "selective Codex hook not removed/kept wrong");
    check(fs.existsSync(path.join(home, ".config", "opencode", "plugins", "skill-butler.js")), "selective OpenCode plugin missing");
    check(!fs.existsSync(path.join(home, ".pi", "agent", "extensions", "skill-butler-refresh.ts")), "selective Pi extension should be removed");
    check(!dshSelective.includes("skill-butler-refresh") && dshSelective.includes("existing-plugin"), "selective DSH patch wrong");

    // --no-hooks：全部移除，用户自己的配置保留
    r = runNode(HOOKS, [runtime, "--no-hooks"], env);
    check(r.status === 0, `no-hooks install-hooks failed: ${r.stderr || r.stdout}`);
    check(!fs.readFileSync(path.join(home, ".claude", "settings.json"), "utf8").includes("refresh-hook.sh"), "no-hooks Claude hook not removed");
    check(fs.readFileSync(path.join(home, ".claude", "settings.json"), "utf8").includes("echo existing"), "no-hooks lost existing Claude hook");
    check(!fs.readFileSync(path.join(home, ".codex", "hooks.json"), "utf8").includes("refresh-hook.sh"), "no-hooks Codex hook not removed");
    check(fs.readFileSync(path.join(home, ".codex", "hooks.json"), "utf8").includes("echo codex-pre"), "no-hooks lost existing Codex hook");
    check(!fs.existsSync(path.join(home, ".config", "opencode", "plugins", "skill-butler.js")), "no-hooks OpenCode plugin not removed");
    check(!fs.existsSync(path.join(home, ".pi", "agent", "extensions", "skill-butler-refresh.ts")), "no-hooks Pi extension not removed");
    check(!fs.existsSync(wrapper), "no-hooks wrapper not removed");
    check(fs.readFileSync(path.join(home, ".dsh", "cordis.patch.yml"), "utf8").includes("existing-plugin"), "no-hooks lost existing DSH plugin");
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}

function testFind() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "sb-selftest-find-"));
  try {
    const home = path.join(root, "home");
    const runtime = path.join(root, "runtime");
    const skillDir = path.join(home, ".agents", "skills", "skill-butler");
    write(
      path.join(skillDir, "references", "catalog.opencode.md"),
      `# skill-butler catalog · opencode
## Archify
- **archify** — Use when visualizing requirements as architecture, workflow, sequence or ERD diagrams.
## Ponytail
- **ponytail-review** — Quality review of a change: bugs, security, tests and needed code.
## Understand-Anything
- **understand** — Analyze a codebase into an interactive knowledge graph.
`
    );
    write(path.join(runtime, "config.json"), JSON.stringify({ skillDirs: [skillDir], agents: ["opencode"] }));
    const env = baseEnv(home, { SKILL_BUTLER_HOME: runtime });

    let r = runNode(FIND, ["--agent", "opencode", "帮我画系统架构图"], env);
    check(r.status === 0, `find failed: ${r.stderr || r.stdout}`);
    check(r.stdout.includes("1. archify"), "find should rank archify first for architecture diagram query");

    r = runNode(FIND, ["--agent", "opencode", "帮我审查这次代码"], env);
    check(r.status === 0 && r.stdout.includes("ponytail-review"), "find should match review hint");

    r = runNode(FIND, ["--agent", "opencode", "zzzqqq"], env);
    check(r.status === 0 && r.stdout.includes("No candidate matched"), "find should report no match");
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}

function testStatusAndUninstall() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "sb-selftest-status-"));
  try {
    const home = path.join(root, "home");
    const runtime = path.join(home, ".local/share/agent-lazy-pack");
    const skillDir = path.join(home, ".agents", "skills", "skill-butler");
    fs.mkdirSync(path.join(skillDir, "references"), { recursive: true });
    fs.mkdirSync(runtime, { recursive: true });
    for (const name of ["refresh-common.mjs", "refresh-launcher.mjs", "refresh-worker.mjs", "find.mjs"]) {
      fs.copyFileSync(path.join(HERE, name), path.join(runtime, name));
    }
    write(path.join(skillDir, "SKILL.md"), "---\nname: skill-butler\ndescription: test\n---\n");
    write(path.join(skillDir, "references", "catalog.opencode.md"), "# c\n- **archify** — draw\n");
    write(path.join(runtime, "config.json"), JSON.stringify({ skillDirs: [skillDir], agents: ["opencode"] }));
    write(path.join(runtime, "state.json"), JSON.stringify({ lastSuccessAt: new Date().toISOString(), agents: { opencode: 1 } }));
    write(
      path.join(home, ".claude", "settings.json"),
      JSON.stringify({ env: { KEEP: "1" }, hooks: { SessionStart: [{ matcher: "startup", hooks: [{ type: "command", command: "echo existing" }] }] } })
    );
    write(path.join(home, ".dsh", "cordis.patch.yml"), "- insert:\n    - id: existing-plugin\n      name: existing-plugin\n");
    const env = baseEnv(home);
    let r = runNode(HOOKS, [runtime], env);
    check(r.status === 0, `install-hooks for uninstall fixture failed: ${r.stderr || r.stdout}`);

    const rules = path.join(home, ".config", "skill-butler", "rules.md");
    write(rules, "# custom rules\n");

    r = runNode(STATUS, [], env);
    check(r.status === 0, `status failed: ${r.stderr || r.stdout}`);
    check(r.stdout.includes("skill-butler / 懒人包状态检查") && r.stdout.includes("检查结果"), "status output wrong");

    r = runNode(UNINSTALL, [], env);
    check(r.status === 0, `uninstall failed: ${r.stderr || r.stdout}`);
    check(!fs.existsSync(skillDir), "uninstall did not remove skill dir");
    check(!fs.existsSync(runtime), "uninstall did not remove runtime dir");
    check(fs.existsSync(rules), "uninstall default should keep rules.md");
    check(fs.existsSync(path.join(home, ".claude", "settings.json.bak-skill-butler")), "uninstall default should keep backup");
    const claudeAfter = fs.readFileSync(path.join(home, ".claude", "settings.json"), "utf8");
    check(!claudeAfter.includes("refresh-hook.sh") && claudeAfter.includes("echo existing"), "uninstall hook cleanup wrong");
    check(!fs.existsSync(path.join(home, ".config", "opencode", "plugins", "skill-butler.js")), "uninstall OpenCode plugin not removed");
    const dshAfter = fs.readFileSync(path.join(home, ".dsh", "cordis.patch.yml"), "utf8");
    check(dshAfter.includes("existing-plugin") && !dshAfter.includes("skill-butler-refresh"), "uninstall DSH patch wrong");

    r = runNode(UNINSTALL, ["--purge"], env);
    check(r.status === 0, `uninstall --purge failed: ${r.stderr || r.stdout}`);
    check(!fs.existsSync(rules), "uninstall --purge did not remove rules.md");
    check(!fs.existsSync(path.join(home, ".claude", "settings.json.bak-skill-butler")), "uninstall --purge did not remove backup");
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}

function testInteractiveWizard() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "sb-selftest-wizard-"));
  try {
    const home = path.join(root, "home");
    const project = path.join(root, "project");
    fs.mkdirSync(project, { recursive: true });
    write(path.join(project, "package.json"), '{"name":"demo"}\n');
    // agents=opencode；组件选自定义 skill-butler；不装钩子；确认执行（dry-run 不修改任何内容）
    const r = spawnSync("bash", [INSTALL, "-i", "--dry-run"], {
      cwd: project,
      env: baseEnv(home),
      input: "opencode\n4\nskill-butler\nn\n\n",
      encoding: "utf8",
    });
    check(r.status === 0, `interactive wizard failed: ${r.stderr || r.stdout}`);
    check(r.stdout.includes("交互式安装向导"), "wizard banner missing");
    check(r.stdout.includes("组件：skill-butler"), "wizard component summary wrong");
    check(r.stdout.includes("ECC OpenCode 项目：不适用"), "wizard should skip ECC question when ECC not selected");
    check(r.stdout.includes("成功 1 个 / 失败 0 个 / 共 1 个"), "wizard did not apply selected component");
    check(!fs.existsSync(path.join(home, ".agents", "skills", "skill-butler")), "dry-run wizard must not write files");
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}

function testLauncher() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "sb-selftest-launcher-"));
  try {
    const runtime = path.join(root, "runtime");
    fs.mkdirSync(runtime, { recursive: true });
    for (const name of ["refresh-launcher.mjs", "refresh-common.mjs"]) {
      fs.copyFileSync(path.join(HERE, name), path.join(runtime, name));
    }
    // 假 worker：写标记并释放锁
    write(
      path.join(runtime, "refresh-worker.mjs"),
      `import fs from "node:fs";
import path from "node:path";
const dir = path.dirname(new URL(import.meta.url).pathname);
fs.writeFileSync(path.join(dir, "ran"), "ok");
fs.rmSync(path.join(dir, "refresh.lock"), { recursive: true, force: true });
`
    );
    write(path.join(runtime, "config.json"), JSON.stringify({ minIntervalMs: 120000, skillDirs: [] }));
    write(path.join(runtime, "state.json"), JSON.stringify({ lastSuccessAt: "2000-01-01T00:00:00.000Z" }));
    const env = { HOME: root, PATH: process.env.PATH || "/usr/bin:/bin", SKILL_BUTLER_HOME: runtime };
    const marker = path.join(runtime, "ran");

    let r = runNode(path.join(runtime, "refresh-launcher.mjs"), ["manual"], env);
    check(r.status === 0, "launcher failed");
    let waited = 0;
    while (!fs.existsSync(marker) && waited < 3000) {
      sleepMs(25);
      waited += 25;
    }
    check(fs.existsSync(marker), "launcher did not spawn worker");
    check(!fs.existsSync(path.join(runtime, "refresh.lock")), "worker did not release lock");

    // 刚成功过：去抖应跳过
    fs.rmSync(marker, { force: true });
    write(path.join(runtime, "state.json"), JSON.stringify({ lastSuccessAt: new Date().toISOString() }));
    r = runNode(path.join(runtime, "refresh-launcher.mjs"), ["manual"], env);
    check(r.status === 0, "debounced launcher failed");
    sleepMs(150);
    check(!fs.existsSync(marker), "debounce did not skip fresh index");

    // 已有锁：不排队、不并发
    write(path.join(runtime, "state.json"), JSON.stringify({ lastSuccessAt: "2000-01-01T00:00:00.000Z" }));
    fs.mkdirSync(path.join(runtime, "refresh.lock"));
    r = runNode(path.join(runtime, "refresh-launcher.mjs"), ["manual"], env);
    check(r.status === 0, "locked launcher failed");
    sleepMs(150);
    check(!fs.existsSync(marker), "launcher ignored existing lock");
    fs.rmSync(path.join(runtime, "refresh.lock"), { recursive: true, force: true });
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}

try {
  testWorker();
  testHooks();
  testFind();
  testStatusAndUninstall();
  testInteractiveWizard();
  testLauncher();
  console.log(`selftest ok: ${checks} checks`);
} catch (err) {
  console.error(err && err.stack ? err.stack : err);
  process.exitCode = 1;
}

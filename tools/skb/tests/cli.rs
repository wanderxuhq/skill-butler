use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};
use std::sync::atomic::{AtomicUsize, Ordering};

static COUNTER: AtomicUsize = AtomicUsize::new(0);

struct TempRoot {
    path: PathBuf,
}

impl Drop for TempRoot {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.path);
    }
}

fn temp_root(tag: &str) -> TempRoot {
    let n = COUNTER.fetch_add(1, Ordering::SeqCst);
    let path = std::env::temp_dir().join(format!("skb-test-{tag}-{}-{n}", std::process::id()));
    let _ = fs::remove_dir_all(&path);
    fs::create_dir_all(&path).unwrap();
    TempRoot { path }
}

fn write(path: &Path, text: &str) {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent).unwrap();
    }
    fs::write(path, text).unwrap();
}

fn skill(root: &Path, dir: &str, frontmatter: &str, body: &str) {
    write(
        &root.join("skills").join(dir).join("SKILL.md"),
        &format!("---\n{frontmatter}\n---\n\n{body}\n"),
    );
}

fn base_fixture() -> TempRoot {
    let t = temp_root("fixture");
    let root = &t.path;
    skill(
        root,
        "ss",
        "name: ss\ndescription: \"Route tasks to suite skills.\"\ninvocation: model\ntriggers: [ss]",
        "# ss\n",
    );
    skill(
        root,
        "alpha",
        "name: alpha\ndescription: \"Alpha skill for design reviews.\"\ninvocation: model\ntriggers: [alpha, do alpha]\naliases: [old-alpha]\nmodes: [one]",
        "# alpha\n\none mode uses `references/guide.md` and `references/shared/rule.md`.\n",
    );
    write(
        &root.join("skills/alpha/references/guide.md"),
        "See `references/shared/nested.md`.\n",
    );
    write(
        &root.join("shared/rule.md"),
        "Rule.\nSee `references/shared/nested.md`.\n",
    );
    write(&root.join("shared/nested.md"), "Nested rule.\n");
    skill(
        root,
        "beta",
        "name: beta\ndescription: \"Beta skill for release notes.\"\ninvocation: model\ntriggers: [beta]",
        "# beta\n",
    );
    t
}

fn skb(root: &Path, args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_skb"))
        .arg("--root")
        .arg(root)
        .args(args)
        .output()
        .unwrap()
}

fn stdout(o: &Output) -> String {
    String::from_utf8_lossy(&o.stdout).to_string()
}
fn stderr(o: &Output) -> String {
    String::from_utf8_lossy(&o.stderr).to_string()
}

#[test]
fn lint_ok_and_new_scaffold() {
    let t = base_fixture();
    let out = skb(&t.path, &["lint"]);
    assert!(out.status.success(), "{}", stderr(&out));
    assert!(stdout(&out).contains("lint: ok (3 skills"));

    let out = skb(
        &t.path,
        &[
            "new",
            "gamma",
            "--description",
            "Gamma skill",
            "--trigger",
            "gamma",
            "--alias",
            "old-gamma",
            "--mode",
            "fast",
        ],
    );
    assert!(out.status.success(), "{}", stderr(&out));
    let file = t.path.join("skills/gamma/SKILL.md");
    let text = fs::read_to_string(&file).unwrap();
    assert!(text.contains("name: gamma"));
    assert!(text.contains("aliases: [old-gamma]"));
    assert!(text.contains("modes: [fast]"));
    assert!(text.contains("- **fast**: TODO"));
    assert!(!text.contains("version:"));

    let out = skb(&t.path, &["lint"]);
    assert!(out.status.success(), "{}", stderr(&out));
    assert!(stdout(&out).contains("lint: ok (4 skills"));

    let again = skb(&t.path, &["new", "gamma"]);
    assert!(!again.status.success());
    assert!(stderr(&again).contains("already exists"));
}

#[test]
fn lint_reports_conflicts_missing_refs_and_orphans() {
    let t = base_fixture();
    skill(
        &t.path,
        "beta",
        "name: beta\ndescription: \"Beta skill for release notes.\"\ninvocation: model\ntriggers: [beta, alpha]\naliases: [alpha]",
        "# beta\n\nMissing `references/nope.md`.\n",
    );
    write(&t.path.join("skills/beta/references/orphan.md"), "orphan\n");
    let out = skb(&t.path, &["lint"]);
    assert!(!out.status.success());
    let err = stderr(&out);
    assert!(
        err.contains("trigger `alpha` also used by `alpha`") || err.contains("trigger `alpha`"),
        "{err}"
    );
    assert!(
        err.contains("alias `alpha` collides with skill name `alpha`"),
        "{err}"
    );
    assert!(
        err.contains("referenced file not found: references/nope.md"),
        "{err}"
    );
    assert!(err.contains("unreferenced file under references/"), "{err}");
}

#[test]
fn build_copies_shared_catalog_and_checks_drift() {
    let t = base_fixture();
    let out = skb(&t.path, &["build"]);
    assert!(out.status.success(), "{}", stderr(&out));
    assert!(stdout(&out).contains("build: ok (3 skills, 2 catalog entries)"));

    let dist = t.path.join("dist");
    assert!(dist
        .join("skills/alpha/references/shared/rule.md")
        .is_file());
    assert!(dist
        .join("skills/alpha/references/shared/nested.md")
        .is_file());
    let catalog = fs::read_to_string(dist.join("skills/ss/references/catalog.md")).unwrap();
    assert!(catalog.contains("- **alpha** — Alpha skill"));
    assert!(catalog.contains("*(aliases: old-alpha)*"));
    assert!(!catalog.contains("- **ss** —"));
    assert!(catalog.find("**alpha**").unwrap() < catalog.find("**beta**").unwrap());

    let check = skb(&t.path, &["build", "--check"]);
    assert!(check.status.success(), "{}", stderr(&check));
    assert!(stdout(&check).contains("up to date"));

    // Source change without rebuild -> drift.
    write(
        &t.path.join("skills/alpha/references/guide.md"),
        "changed\n",
    );
    let check = skb(&t.path, &["build", "--check"]);
    assert!(!check.status.success());
    assert!(stderr(&check).contains("out of date"), "{}", stderr(&check));

    // Invalid source must keep the previous dist intact.
    let old_catalog = fs::read_to_string(dist.join("skills/ss/references/catalog.md")).unwrap();
    write(
        &t.path.join("skills/beta/SKILL.md"),
        "---\nname: beta\ndescription: \"\"\ninvocation: model\ntriggers: []\n---\n",
    );
    let out = skb(&t.path, &["build"]);
    assert!(!out.status.success());
    assert_eq!(
        fs::read_to_string(dist.join("skills/ss/references/catalog.md")).unwrap(),
        old_catalog
    );
    assert!(!t
        .path
        .join(format!(".skb-dist-tmp-{}", std::process::id()))
        .exists());
}

#[test]
fn inspect_finds_overlap_candidates_and_json() {
    let t = base_fixture();
    let external = t.path.join("external-skill");
    write(
        &external.join("SKILL.md"),
        "---\nname: old-alpha\ndescription: \"Alpha helper for design reviews\"\ninvocation: model\ntriggers: [alpha, review alpha]\naliases: [old-alpha]\n---\n\n# helper\n",
    );
    write(&external.join("scripts/helper.py"), "print('x')\n");
    let out = skb(&t.path, &["inspect", external.to_str().unwrap()]);
    assert!(out.status.success(), "{}", stderr(&out));
    let text = stdout(&out);
    assert!(text.contains("Source:"), "{text}");
    assert!(text.contains("Scripts: scripts/helper.py"), "{text}");
    assert!(text.contains("1. alpha (score"), "{text}");
    assert!(text.contains("name/alias match"), "{text}");
    assert!(text.contains("shared triggers"), "{text}");

    let out = skb(&t.path, &["inspect", external.to_str().unwrap(), "--json"]);
    assert!(out.status.success(), "{}", stderr(&out));
    let json = stdout(&out);
    assert!(json.contains("\"candidates\":["), "{json}");
    assert!(json.contains("\"name\":\"alpha\""), "{json}");
}

#[test]
fn list_show_and_doctor() {
    let t = base_fixture();
    let out = skb(&t.path, &["list", "--json"]);
    assert!(out.status.success(), "{}", stderr(&out));
    assert!(stdout(&out).contains("\"dir\":\"alpha\""));
    let out = skb(&t.path, &["show", "alpha", "--json"]);
    assert!(out.status.success(), "{}", stderr(&out));
    assert!(
        stdout(&out).contains("\"references\":[\"references/guide.md\"]"),
        "{}",
        stdout(&out)
    );

    let out = skb(&t.path, &["build"]);
    assert!(out.status.success(), "{}", stderr(&out));

    let target = t.path.join("agent-skills");
    fs::create_dir_all(&target).unwrap();
    let dist_skills = t.path.join("dist/skills");
    for name in ["ss", "alpha", "beta"] {
        #[cfg(unix)]
        std::os::unix::fs::symlink(dist_skills.join(name), target.join(name)).unwrap();
    }
    let out = skb(&t.path, &["doctor", "--target", target.to_str().unwrap()]);
    assert!(out.status.success(), "{}\n{}", stdout(&out), stderr(&out));
    assert!(stdout(&out).contains("result: OK"));

    // Missing + stale links are reported.
    fs::remove_file(target.join("beta")).unwrap();
    #[cfg(unix)]
    std::os::unix::fs::symlink(
        dist_skills.join("removed-skill"),
        target.join("removed-skill"),
    )
    .unwrap();
    let out = skb(&t.path, &["doctor", "--target", target.to_str().unwrap()]);
    assert!(!out.status.success());
    let text = stdout(&out);
    assert!(text.contains("missing: beta"), "{text}");
    assert!(text.contains("stale: removed-skill"), "{text}");
}

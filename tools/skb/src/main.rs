use skb::build::{build, BuildError, BuildOutcome};
use skb::doctor::{doctor, DistState};
use skb::frontmatter::{self, Meta};
use skb::inspect::inspect;
use skb::lint::lint_report;
use skb::model::{
    default_targets, find_root, list_files_recursive, load_suite, rel, Diagnostic, Level,
};
use skb::route::match_skills;
use std::path::{Path, PathBuf};

fn jstr(s: &str) -> String {
    let mut out = String::from("\"");
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

fn jarr(items: &[String]) -> String {
    format!(
        "[{}]",
        items.iter().map(|s| jstr(s)).collect::<Vec<_>>().join(",")
    )
}

fn diag_json(d: &Diagnostic) -> String {
    let level = if d.level == Level::Error {
        "error"
    } else {
        "warning"
    };
    format!(
        "{{\"level\":{},\"path\":{},\"line\":{},\"message\":{}}}",
        jstr(level),
        jstr(&d.path),
        d.line
            .map(|n| n.to_string())
            .unwrap_or_else(|| "null".into()),
        jstr(&d.message)
    )
}

fn print_help() {
    println!(
        "skb - development CLI for the skill-butler suite\n\n\
Usage:\n  skb [--root <dir>] <command> [options]\n\n\
Commands:\n  \
new <name>         Scaffold skills/<name>/SKILL.md\n  \
lint               Validate suite sources\n  \
build [--check]    Build dist/ (or check drift with --check)\n  \
list               List skills in the suite\n  \
show <name>        Show one skill\n  \
inspect <source>   Inspect an external skill and list overlap candidates\n  \
route <text>       Show skills whose triggers match a prompt\n  \
targets            Print default Agent skill directories\n  \
doctor             Check lint, dist freshness, and installed symlinks\n  \
help               Show this help\n\n\
Global options:\n  \
--root <dir>       Repository root (default: nearest parent with skills/ and shared/)\n  \
-h, --help         Show help\n  \
-V, --version      Show version"
    );
}

fn extract_root(args: Vec<String>) -> Result<(Option<PathBuf>, Vec<String>), String> {
    let mut root = None;
    let mut out = Vec::new();
    let mut i = 0;
    while i < args.len() {
        if args[i] == "--root" {
            if i + 1 >= args.len() {
                return Err("--root needs a directory".into());
            }
            root = Some(PathBuf::from(&args[i + 1]));
            i += 2;
        } else if let Some(v) = args[i].strip_prefix("--root=") {
            root = Some(PathBuf::from(v));
            i += 1;
        } else {
            out.push(args[i].clone());
            i += 1;
        }
    }
    Ok((root, out))
}

fn resolve_root(root: &Option<PathBuf>) -> Result<PathBuf, String> {
    find_root(root.as_deref())
}

fn has_help(args: &[String]) -> bool {
    args.iter().any(|a| a == "-h" || a == "--help")
}

fn cmd_lint(root: &Option<PathBuf>, args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb [--root <dir>] lint [--strict] [--json]\n\nValidate frontmatter, references, modes, names, and triggers.");
        return 0;
    }
    let mut strict = false;
    let mut json = false;
    for a in args {
        match a.as_str() {
            "--strict" => strict = true,
            "--json" => json = true,
            other => return usage_err(&format!("lint: unknown option `{other}`")),
        }
    }
    let root = match resolve_root(root) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    let report = lint_report(&root);
    let failed = report.errors > 0 || (strict && report.warnings > 0);
    if json {
        print!(
            "{{\"skills\":{},\"errors\":{},\"warnings\":{},\"ok\":{},\"diagnostics\":[{}]}}",
            report.skills,
            report.errors,
            report.warnings,
            (!failed).to_string(),
            report
                .diagnostics
                .iter()
                .map(diag_json)
                .collect::<Vec<_>>()
                .join(",")
        );
        println!();
    } else {
        for d in &report.diagnostics {
            eprintln!("{}", d.render());
        }
        if failed {
            println!(
                "lint: failed ({} errors, {} warnings, {} skills)",
                report.errors, report.warnings, report.skills
            );
        } else {
            println!(
                "lint: ok ({} skills, {} warnings)",
                report.skills, report.warnings
            );
        }
    }
    if failed {
        1
    } else {
        0
    }
}

fn cmd_build(root: &Option<PathBuf>, args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb [--root <dir>] build [--check]\n\nValidate, copy shared dependencies, generate the catalog, and write dist/ atomically.\n--check compares without writing and exits non-zero on drift.");
        return 0;
    }
    let mut check = false;
    for a in args {
        match a.as_str() {
            "--check" => check = true,
            other => return usage_err(&format!("build: unknown option `{other}`")),
        }
    }
    let root = match resolve_root(root) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    match build(&root, check) {
        Ok(BuildOutcome::Built(r)) => {
            println!(
                "build: ok ({} skills, {} catalog entries) -> dist",
                r.skills, r.catalog_entries
            );
            0
        }
        Ok(BuildOutcome::UpToDate(r)) => {
            println!(
                "build --check: ok (dist is up to date; {} skills, {} catalog entries)",
                r.skills, r.catalog_entries
            );
            0
        }
        Ok(BuildOutcome::Drift(diffs)) => {
            eprintln!(
                "build --check: dist is out of date ({} difference(s))",
                diffs.len()
            );
            for d in diffs {
                eprintln!("  {d}");
            }
            1
        }
        Err(BuildError::Invalid(diags)) => {
            for d in diags {
                eprintln!("{}", d.render());
            }
            eprintln!("build: failed: validation errors");
            1
        }
        Err(BuildError::Io(e)) => fail(&format!("build: {e}")),
    }
}

#[derive(Default)]
struct NewOpts {
    name: Option<String>,
    description: Option<String>,
    triggers: Vec<String>,
    modes: Vec<String>,
    invocation: Option<String>,
}

fn cmd_new(root: &Option<PathBuf>, args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb [--root <dir>] new <name> [--description TEXT] [--trigger T]... [--mode M]... [--invocation model|user]\n\nCreate skills/<name>/SKILL.md with canonical frontmatter. Refuses to overwrite an existing skill.");
        return 0;
    }
    let mut o = NewOpts::default();
    let mut i = 0;
    let take = |args: &[String], i: &mut usize, flag: &str| -> Result<String, String> {
        if *i + 1 >= args.len() {
            return Err(format!("{flag} needs a value"));
        }
        *i += 1;
        Ok(args[*i].clone())
    };
    while i < args.len() {
        let a = args[i].as_str();
        let res: Result<(), String> = match a {
            "--description" => take(args, &mut i, a).map(|v| o.description = Some(v)),
            "--trigger" => take(args, &mut i, a).map(|v| o.triggers.push(v)),
            "--mode" => take(args, &mut i, a).map(|v| o.modes.push(v)),
            "--invocation" => take(args, &mut i, a).map(|v| o.invocation = Some(v)),
            _ if a.starts_with('-') => Err(format!("new: unknown option `{a}`")),
            _ if o.name.is_none() => {
                o.name = Some(a.to_string());
                Ok(())
            }
            _ => Err(format!("new: unexpected argument `{a}`")),
        };
        if let Err(e) = res {
            return usage_err(&e);
        }
        i += 1;
    }
    let Some(name) = o.name else {
        return usage_err("new: missing skill name");
    };
    if !skb::model::is_kebab(&name) {
        return usage_err(&format!("`{name}` is not lowercase kebab-case"));
    }
    let invocation = o.invocation.unwrap_or_else(|| "model".into());
    if invocation != "model" && invocation != "user" {
        return usage_err("--invocation must be `model` or `user`");
    }
    for m in &o.modes {
        if !skb::model::is_kebab(m) {
            return usage_err(&format!("mode `{m}` is not lowercase kebab-case"));
        }
    }
    let description = o
        .description
        .unwrap_or_else(|| "TODO: describe what this skill does and when to use it.".into());
    if description.contains('\n') || description.trim().is_empty() {
        return usage_err("description must be a non-empty single line");
    }
    let triggers = if o.triggers.is_empty() {
        vec![name.clone()]
    } else {
        o.triggers
    };
    if triggers.iter().any(|t| t.trim().is_empty()) {
        return usage_err("triggers must not be empty");
    }
    let root = match resolve_root(root) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    let dir = root.join("skills").join(&name);
    if dir.exists() {
        return fail(&format!("skills/{name} already exists"));
    }
    let meta = Meta {
        name: name.clone(),
        description,
        version: None,
        status: None,
        invocation: Some(invocation),
        triggers,
        modes: o.modes.clone(),
        extra: Vec::new(),
    };
    let mut body = format!(
        "# {name}\n\nTODO: describe the workflow, when to use it, and completion criteria.\n"
    );
    if !o.modes.is_empty() {
        body.push_str("\n## Modes\n");
        for m in &o.modes {
            body.push_str(&format!("\n- **{m}**: TODO\n"));
        }
    }
    if let Err(e) = std::fs::create_dir_all(&dir) {
        return fail(&format!("{}: {e}", dir.display()));
    }
    let file = dir.join("SKILL.md");
    if let Err(e) = std::fs::write(&file, format!("{}\n{}", frontmatter::render(&meta), body)) {
        return fail(&format!("{}: {e}", file.display()));
    }
    println!("created skills/{name}/SKILL.md");
    0
}

fn skill_json(skill: &skb::model::Skill, root: &Path) -> String {
    let meta = &skill.meta;
    let inv = meta.invocation_or_default();
    format!(
        "{{\"dir\":{},\"name\":{},\"description\":{},\"version\":{},\"status\":{},\"invocation\":{},\"triggers\":{},\"modes\":{},\"path\":{}}}",
        jstr(&skill.dir_name),
        jstr(&meta.name),
        jstr(&meta.description),
        meta.version.as_deref().map(jstr).unwrap_or_else(|| "null".into()),
        meta.status.as_deref().map(jstr).unwrap_or_else(|| "null".into()),
        jstr(inv),
        jarr(&meta.triggers),
        jarr(&meta.modes),
        jstr(&rel(&skill.skill_file, root))
    )
}

fn pad(s: &str, width: usize) -> String {
    let count = s.chars().count();
    if count >= width {
        s.to_string()
    } else {
        format!("{s}{}", " ".repeat(width - count))
    }
}

fn truncate(s: &str, max: usize) -> String {
    let mut out: String = s.chars().take(max).collect();
    if s.chars().count() > max {
        out.push_str("…");
    }
    out.replace('\n', " ")
}

fn cmd_list(root: &Option<PathBuf>, args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb [--root <dir>] list [--json]\n\nList skills in the suite.");
        return 0;
    }
    let mut json = false;
    for a in args {
        match a.as_str() {
            "--json" => json = true,
            other => return usage_err(&format!("list: unknown option `{other}`")),
        }
    }
    let root = match resolve_root(root) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    let suite = load_suite(&root);
    if json {
        let items: Vec<String> = suite.skills.iter().map(|s| skill_json(s, &root)).collect();
        println!("{{\"skills\":[{}]}}", items.join(","));
        return 0;
    }
    for d in suite.diagnostics.iter().filter(|d| d.level == Level::Error) {
        eprintln!("{}", d.render());
    }
    if suite.skills.is_empty() {
        eprintln!("no skills found");
        return 1;
    }
    let rows: Vec<(String, String, String)> = suite
        .skills
        .iter()
        .map(|s| {
            let modes = if s.meta.modes.is_empty() {
                "-".to_string()
            } else {
                s.meta.modes.join(", ")
            };
            (
                s.dir_name.clone(),
                modes,
                truncate(s.meta.description.trim(), 70),
            )
        })
        .collect();
    let w0 = rows
        .iter()
        .map(|r| r.0.chars().count())
        .max()
        .unwrap_or(4)
        .max(4);
    let w1 = rows
        .iter()
        .map(|r| r.1.chars().count())
        .max()
        .unwrap_or(5)
        .max(5);
    println!("{}  {}  DESCRIPTION", pad("NAME", w0), pad("MODES", w1));
    for (n, m, d) in rows {
        println!("{}  {}  {}", pad(&n, w0), pad(&m, w1), d);
    }
    0
}

fn cmd_show(root: &Option<PathBuf>, args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb [--root <dir>] show <name> [--json]\n\nShow one skill's metadata and reference files.");
        return 0;
    }
    let mut json = false;
    let mut name = None;
    for a in args {
        match a.as_str() {
            "--json" => json = true,
            s if s.starts_with('-') => return usage_err(&format!("show: unknown option `{s}`")),
            s => {
                if name.is_some() {
                    return usage_err("show: expected exactly one skill name");
                }
                name = Some(s.to_string());
            }
        }
    }
    let Some(name) = name else {
        return usage_err("show: missing skill name");
    };
    let root = match resolve_root(root) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    let suite = load_suite(&root);
    let Some(skill) = suite
        .skills
        .iter()
        .find(|s| s.dir_name == name || s.meta.name == name)
    else {
        return fail(&format!("skill not found: {name}"));
    };
    let refs_dir = skill.dir.join("references");
    let mut refs: Vec<String> = if refs_dir.is_dir() {
        list_files_recursive(&refs_dir)
            .iter()
            .map(|p| format!("references/{}", p.to_string_lossy().replace('\\', "/")))
            .collect()
    } else {
        Vec::new()
    };
    refs.sort();
    if json {
        let meta = &skill.meta;
        println!(
            "{{\"dir\":{},\"name\":{},\"description\":{},\"version\":{},\"status\":{},\"invocation\":{},\"triggers\":{},\"modes\":{},\"path\":{},\"references\":{}}}",
            jstr(&skill.dir_name),
            jstr(&meta.name),
            jstr(&meta.description),
            meta.version.as_deref().map(jstr).unwrap_or_else(|| "null".into()),
            meta.status.as_deref().map(jstr).unwrap_or_else(|| "null".into()),
            jstr(meta.invocation_or_default()),
            jarr(&meta.triggers),
            jarr(&meta.modes),
            jstr(&rel(&skill.skill_file, &root)),
            jarr(&refs)
        );
        return 0;
    }
    let meta = &skill.meta;
    println!("name: {}", meta.name);
    println!("description: {}", meta.description);
    println!("invocation: {}", meta.invocation_or_default());
    if let Some(v) = &meta.version {
        println!("version: {v}");
    }
    if let Some(v) = &meta.status {
        println!("status: {v}");
    }
    println!(
        "modes: {}",
        if meta.modes.is_empty() {
            "(none)".into()
        } else {
            meta.modes.join(", ")
        }
    );
    println!(
        "triggers: {}",
        if meta.triggers.is_empty() {
            "(none)".into()
        } else {
            meta.triggers.join(", ")
        }
    );
    println!("path: {}", rel(&skill.skill_file, &root));
    if !refs.is_empty() {
        println!("references:");
        for r in refs {
            println!("  {r}");
        }
    }
    0
}

fn cmd_inspect(root: &Option<PathBuf>, args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb [--root <dir>] inspect <skill-dir|SKILL.md|installed-name> [--limit N] [--json]\n\nRead an external skill and compare it with the suite (read-only; helps merge classification).");
        return 0;
    }
    let mut json = false;
    let mut limit = 5usize;
    let mut source = None;
    let mut i = 0;
    while i < args.len() {
        let a = args[i].as_str();
        if a == "--json" {
            json = true;
        } else if a == "--limit" {
            if i + 1 >= args.len() {
                return usage_err("inspect: --limit needs a number");
            }
            i += 1;
            match args[i].parse::<usize>() {
                Ok(n) if n > 0 => limit = n,
                _ => return usage_err("inspect: --limit must be a positive number"),
            }
        } else if let Some(v) = a.strip_prefix("--limit=") {
            match v.parse::<usize>() {
                Ok(n) if n > 0 => limit = n,
                _ => return usage_err("inspect: --limit must be a positive number"),
            }
        } else if a.starts_with('-') {
            return usage_err(&format!("inspect: unknown option `{a}`"));
        } else if source.is_none() {
            source = Some(a.to_string());
        } else {
            return usage_err("inspect: expected exactly one source");
        }
        i += 1;
    }
    let Some(source) = source else {
        return usage_err("inspect: missing source skill path or name");
    };
    let root = match resolve_root(root) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    let report = match inspect(&root, &source, limit) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    if json {
        let cands: Vec<String> = report
            .candidates
            .iter()
            .map(|c| {
                format!(
                    "{{\"name\":{},\"score\":{},\"signals\":{}}}",
                    jstr(&c.name),
                    c.score,
                    jarr(&c.signals)
                )
            })
            .collect();
        println!(
            "{{\"skill_file\":{},\"name\":{},\"description\":{},\"triggers\":{},\"modes\":{},\"references\":{},\"scripts\":{},\"candidates\":[{}]}}",
            jstr(&report.skill_file),
            jstr(&report.name),
            jstr(&report.description),
            jarr(&report.triggers),
            jarr(&report.modes),
            jarr(&report.references),
            jarr(&report.scripts),
            cands.join(",")
        );
        return 0;
    }
    println!("Source: {}", report.skill_file);
    println!("Name: {}", report.name);
    println!("Description: {}", report.description);
    println!(
        "Triggers: {}",
        if report.triggers.is_empty() {
            "(none)".into()
        } else {
            report.triggers.join(", ")
        }
    );
    println!(
        "Modes: {}",
        if report.modes.is_empty() {
            "(none)".into()
        } else {
            report.modes.join(", ")
        }
    );
    println!(
        "References: {}",
        if report.references.is_empty() {
            "(none)".into()
        } else {
            report.references.join(", ")
        }
    );
    println!(
        "Scripts: {}",
        if report.scripts.is_empty() {
            "(none)".into()
        } else {
            report.scripts.join(", ")
        }
    );
    println!("Overlap candidates:");
    if report.candidates.is_empty() {
        println!(
            "  (none found by name/trigger/term overlap; classify by deliverable with the user)"
        );
    } else {
        for (idx, c) in report.candidates.iter().enumerate() {
            println!(
                "  {}. {} (score {}) — {}",
                idx + 1,
                c.name,
                c.score,
                c.signals.join("; ")
            );
        }
    }
    0
}

fn cmd_route(root: &Option<PathBuf>, args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb [--root <dir>] route <text>\n\nShow which skills' triggers match a prompt (static routing check for trigger edits).");
        return 0;
    }
    let mut parts = Vec::new();
    for a in args {
        if a.starts_with('-') {
            return usage_err(&format!("route: unknown option `{a}`"));
        }
        parts.push(a.as_str());
    }
    if parts.is_empty() {
        return usage_err("route: missing prompt text");
    }
    let text = parts.join(" ");
    let root = match resolve_root(root) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    let suite = load_suite(&root);
    let hits = match_skills(&suite.skills, &text);
    if hits.is_empty() {
        println!("no trigger matches for: {text}");
        return 1;
    }
    println!("trigger matches for: {text}");
    for (i, hit) in hits.iter().enumerate() {
        println!(
            "{}. {} ({}): {}",
            i + 1,
            hit.name,
            hit.matched.len(),
            hit.matched.join(", ")
        );
    }
    0
}

fn cmd_targets(args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb targets\n\nPrint default Agent skill directories (one per line).");
        return 0;
    }
    if let Some(a) = args.first() {
        return usage_err(&format!("targets: unexpected argument `{a}`"));
    }
    match default_targets() {
        Ok(targets) => {
            for t in targets {
                println!("{}", t.display());
            }
            0
        }
        Err(e) => fail(&e),
    }
}

fn cmd_doctor(root: &Option<PathBuf>, args: &[String]) -> i32 {
    if has_help(args) {
        println!("Usage: skb [--root <dir>] doctor [--target DIR]... [--json]\n\nCheck lint, dist freshness, and installed symlinks (default targets: ~/.agents/skills plus existing ~/.claude/skills and ~/.cursor/skills).");
        return 0;
    }
    let mut json = false;
    let mut targets: Vec<PathBuf> = Vec::new();
    let mut i = 0;
    while i < args.len() {
        let a = args[i].as_str();
        if a == "--json" {
            json = true;
        } else if a == "--target" {
            if i + 1 >= args.len() {
                return usage_err("doctor: --target needs a directory");
            }
            i += 1;
            targets.push(PathBuf::from(&args[i]));
        } else if let Some(v) = a.strip_prefix("--target=") {
            targets.push(PathBuf::from(v));
        } else {
            return usage_err(&format!("doctor: unknown option `{a}`"));
        }
        i += 1;
    }
    let root = match resolve_root(root) {
        Ok(r) => r,
        Err(e) => return fail(&e),
    };
    if targets.is_empty() {
        match default_targets() {
            Ok(t) => targets = t,
            Err(e) => return fail(&e),
        }
    }
    let report = doctor(&root, targets);
    let ok = report.ok();
    let dist_status = match &report.dist {
        DistState::Ok => "ok".to_string(),
        DistState::Missing => "missing".to_string(),
        DistState::Drift(d) => format!("out of date ({} diffs)", d.len()),
        DistState::Skipped => "skipped (fix lint first)".to_string(),
    };
    if json {
        let targets_json: Vec<String> = report
            .targets
            .iter()
            .map(|t| {
                format!(
                    "{{\"path\":{},\"ok\":{},\"missing\":{},\"foreign\":{},\"dangling\":{},\"stale\":{}}}",
                    jstr(&t.path),
                    t.ok,
                    jarr(&t.missing),
                    jarr(&t.foreign),
                    jarr(&t.dangling),
                    jarr(&t.stale)
                )
            })
            .collect();
        let diffs: Vec<String> = match &report.dist {
            DistState::Drift(d) => d.clone(),
            _ => Vec::new(),
        };
        println!(
            "{{\"root\":{},\"skills\":{},\"ok\":{},\"lint\":{{\"errors\":{},\"warnings\":{},\"diagnostics\":[{}]}},\"dist\":{{\"status\":{},\"diffs\":{}}},\"targets\":[{}]}}",
            jstr(&root.display().to_string()),
            report.skills,
            ok.to_string(),
            report.lint_errors,
            report.lint_warnings,
            report.diagnostics.iter().map(diag_json).collect::<Vec<_>>().join(","),
            jstr(&dist_status),
            jarr(&diffs),
            targets_json.join(",")
        );
        return if ok { 0 } else { 1 };
    }
    println!("repo: {}", root.display());
    if report.lint_errors > 0 || report.lint_warnings > 0 {
        for d in &report.diagnostics {
            eprintln!("{}", d.render());
        }
    }
    println!(
        "lint: {} ({} skills, {} errors, {} warnings)",
        if report.lint_errors == 0 && report.lint_warnings == 0 {
            "ok"
        } else {
            "failed"
        },
        report.skills,
        report.lint_errors,
        report.lint_warnings
    );
    println!("dist: {dist_status}");
    if let DistState::Drift(diffs) = &report.dist {
        for d in diffs.iter().take(20) {
            println!("  {d}");
        }
        if diffs.len() > 20 {
            println!("  ... and {} more", diffs.len() - 20);
        }
    }
    println!("targets:");
    for t in &report.targets {
        println!(
            "  {}: ok={} missing={} foreign={} dangling={} stale={}",
            t.path,
            t.ok,
            t.missing.len(),
            t.foreign.len(),
            t.dangling.len(),
            t.stale.len()
        );
        for (label, list) in [
            ("missing", &t.missing),
            ("foreign", &t.foreign),
            ("dangling", &t.dangling),
            ("stale", &t.stale),
        ] {
            if !list.is_empty() {
                println!("    {label}: {}", list.join(", "));
            }
        }
    }
    println!("result: {}", if ok { "OK" } else { "problems found" });
    if ok {
        0
    } else {
        1
    }
}

fn fail(msg: &str) -> i32 {
    eprintln!("error: {msg}");
    1
}

fn usage_err(msg: &str) -> i32 {
    eprintln!("error: {msg}");
    eprintln!("run `skb --help` for usage");
    2
}

fn run() -> i32 {
    let raw: Vec<String> = std::env::args().skip(1).collect();
    let (root, args) = match extract_root(raw) {
        Ok(v) => v,
        Err(e) => return usage_err(&e),
    };
    let Some(cmd) = args.first().cloned() else {
        print_help();
        return 2;
    };
    let rest = &args[1..];
    match cmd.as_str() {
        "-h" | "--help" | "help" => {
            print_help();
            0
        }
        "-V" | "--version" | "version" => {
            println!("skb {}", env!("CARGO_PKG_VERSION"));
            0
        }
        "new" => cmd_new(&root, rest),
        "lint" => cmd_lint(&root, rest),
        "build" => cmd_build(&root, rest),
        "list" => cmd_list(&root, rest),
        "show" => cmd_show(&root, rest),
        "inspect" => cmd_inspect(&root, rest),
        "route" => cmd_route(&root, rest),
        "targets" => cmd_targets(rest),
        "doctor" => cmd_doctor(&root, rest),
        other => usage_err(&format!("unknown command `{other}`")),
    }
}

fn main() {
    std::process::exit(run());
}

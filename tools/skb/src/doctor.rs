use crate::build::{build, BuildError, BuildOutcome};
use crate::lint::lint_report;
use crate::model::Diagnostic;
use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

pub enum DistState {
    Ok,
    Missing,
    Drift(Vec<String>),
    Skipped,
}

pub struct TargetStatus {
    pub path: String,
    pub ok: usize,
    pub missing: Vec<String>,
    pub foreign: Vec<String>,
    pub dangling: Vec<String>,
    pub stale: Vec<String>,
}

pub struct DoctorReport {
    pub skills: usize,
    pub lint_errors: usize,
    pub lint_warnings: usize,
    pub diagnostics: Vec<Diagnostic>,
    pub dist: DistState,
    pub targets: Vec<TargetStatus>,
}

impl DoctorReport {
    pub fn ok(&self) -> bool {
        if self.lint_errors > 0 {
            return false;
        }
        if !matches!(self.dist, DistState::Ok) {
            return false;
        }
        self.targets.iter().all(|t| {
            t.ok == self.skills
                && t.missing.is_empty()
                && t.foreign.is_empty()
                && t.dangling.is_empty()
                && t.stale.is_empty()
        })
    }
}

pub fn default_targets() -> Result<Vec<PathBuf>, String> {
    let home = std::env::var_os("HOME")
        .map(PathBuf::from)
        .ok_or("HOME is not set")?;
    let mut out = vec![home.join(".agents/skills")];
    if home.join(".claude").is_dir() {
        out.push(home.join(".claude/skills"));
    }
    if home.join(".cursor").is_dir() {
        out.push(home.join(".cursor/skills"));
    }
    Ok(out)
}

fn classify(link: &Path, target: &Path, expected: &Path, dist_skills: &Path) -> &'static str {
    let Ok(meta) = fs::symlink_metadata(link) else {
        return "missing";
    };
    if !meta.file_type().is_symlink() {
        return "foreign";
    }
    let Ok(raw) = fs::read_link(link) else {
        return "dangling";
    };
    let raw_abs = if raw.is_absolute() {
        raw.clone()
    } else {
        target.join(&raw)
    };
    if raw_abs == expected {
        return if expected.exists() { "ok" } else { "dangling" };
    }
    // Compare canonical paths when both exist (handles /root symlinks etc.).
    if let (Ok(a), Ok(b)) = (fs::canonicalize(&raw_abs), fs::canonicalize(expected)) {
        if a == b {
            return "ok";
        }
    }
    if raw_abs.starts_with(dist_skills) {
        return "stale";
    }
    if !raw_abs.exists() {
        return "dangling";
    }
    "foreign"
}

fn check_target(target: &Path, root: &Path, skill_names: &[String]) -> TargetStatus {
    let dist_skills = root.join("dist/skills");
    let mut status = TargetStatus {
        path: target.display().to_string(),
        ok: 0,
        missing: Vec::new(),
        foreign: Vec::new(),
        dangling: Vec::new(),
        stale: Vec::new(),
    };
    for name in skill_names {
        let link = target.join(name);
        let expected = dist_skills.join(name);
        match classify(&link, target, &expected, &dist_skills) {
            "ok" => status.ok += 1,
            "missing" => status.missing.push(name.clone()),
            "foreign" => status.foreign.push(name.clone()),
            "dangling" => status.dangling.push(name.clone()),
            "stale" => status.stale.push(name.clone()),
            _ => {}
        }
    }
    // Symlinks owned by us pointing at removed dist skills.
    if let Ok(rd) = fs::read_dir(target) {
        let names: BTreeSet<&str> = skill_names.iter().map(|s| s.as_str()).collect();
        let mut extra_stale = BTreeSet::new();
        for entry in rd.flatten() {
            let p = entry.path();
            let Ok(meta) = fs::symlink_metadata(&p) else {
                continue;
            };
            if !meta.file_type().is_symlink() {
                continue;
            }
            let Some(name) = p
                .file_name()
                .and_then(|n| n.to_str())
                .map(|s| s.to_string())
            else {
                continue;
            };
            if names.contains(name.as_str()) {
                continue;
            }
            if let Ok(raw) = fs::read_link(&p) {
                let raw_abs = if raw.is_absolute() {
                    raw
                } else {
                    target.join(raw)
                };
                if raw_abs.starts_with(&dist_skills) {
                    extra_stale.insert(name);
                }
            }
        }
        for name in extra_stale {
            if !status.stale.contains(&name) {
                status.stale.push(name);
            }
        }
    }
    status.missing.sort();
    status.foreign.sort();
    status.dangling.sort();
    status.stale.sort();
    status
}

pub fn doctor(root: &Path, targets: Vec<PathBuf>) -> DoctorReport {
    let lint = lint_report(root);
    let skill_names: Vec<String> = {
        let suite = crate::model::load_suite(root);
        suite.skills.iter().map(|s| s.dir_name.clone()).collect()
    };
    let dist = if lint.errors > 0 {
        DistState::Skipped
    } else if !root.join("dist").is_dir() {
        DistState::Missing
    } else {
        match build(root, true) {
            Ok(BuildOutcome::UpToDate(_)) => DistState::Ok,
            Ok(BuildOutcome::Drift(diffs)) => DistState::Drift(diffs),
            Ok(BuildOutcome::Built(_)) => DistState::Skipped,
            Err(BuildError::Invalid(diags)) => {
                let _ = diags;
                DistState::Skipped
            }
            Err(BuildError::Io(_)) => DistState::Skipped,
        }
    };
    let targets = targets
        .into_iter()
        .map(|t| check_target(&t, root, &skill_names))
        .collect();
    DoctorReport {
        skills: lint.skills,
        lint_errors: lint.errors,
        lint_warnings: lint.warnings,
        diagnostics: lint.diagnostics,
        dist,
        targets,
    }
}

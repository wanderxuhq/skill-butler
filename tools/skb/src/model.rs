use crate::frontmatter::{self, Meta};
use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

pub const ROUTER_SKILL: &str = "ss";

/// Agent skill directories, in default order. First entry is always used;
/// later entries are used only when their parent (`~/.claude`, `~/.cursor`)
/// already exists. Keep this as the single source for doctor, inspect, and
/// the shell scripts (via `skb targets`).
pub const AGENT_SKILL_DIRS: &[&str] = &[".agents/skills", ".claude/skills", ".cursor/skills"];

pub fn default_targets() -> Result<Vec<PathBuf>, String> {
    let home = std::env::var_os("HOME")
        .map(PathBuf::from)
        .ok_or("HOME is not set")?;
    let mut out = Vec::new();
    for (i, rel) in AGENT_SKILL_DIRS.iter().enumerate() {
        let candidate = home.join(rel);
        let parent_exists = candidate
            .parent()
            .map(|p| p.is_dir())
            .unwrap_or(false);
        if i == 0 || parent_exists {
            out.push(candidate);
        }
    }
    Ok(out)
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Level {
    Error,
    Warning,
}

#[derive(Debug, Clone)]
pub struct Diagnostic {
    pub level: Level,
    pub path: String,
    pub line: Option<usize>,
    pub message: String,
}

impl Diagnostic {
    pub fn error(path: impl Into<String>, line: Option<usize>, message: impl Into<String>) -> Self {
        Self {
            level: Level::Error,
            path: path.into(),
            line,
            message: message.into(),
        }
    }
    pub fn warning(
        path: impl Into<String>,
        line: Option<usize>,
        message: impl Into<String>,
    ) -> Self {
        Self {
            level: Level::Warning,
            path: path.into(),
            line,
            message: message.into(),
        }
    }
    pub fn render(&self) -> String {
        let tag = match self.level {
            Level::Error => "error",
            Level::Warning => "warning",
        };
        match self.line {
            Some(n) => format!("{}:{}: {}: {}", self.path, n, tag, self.message),
            None => format!("{}: {}: {}", self.path, tag, self.message),
        }
    }
}

#[derive(Debug, Clone)]
pub struct Skill {
    pub dir_name: String,
    pub dir: PathBuf,
    pub skill_file: PathBuf,
    pub meta: Meta,
    pub body: String,
}

#[derive(Debug, Clone)]
pub struct LoadedSuite {
    pub root: PathBuf,
    pub skills: Vec<Skill>,
    pub diagnostics: Vec<Diagnostic>,
}

pub fn rel(path: &Path, root: &Path) -> String {
    path.strip_prefix(root)
        .unwrap_or(path)
        .display()
        .to_string()
        .replace('\\', "/")
}

pub fn is_kebab(s: &str) -> bool {
    if s.is_empty() || s.starts_with('-') || s.ends_with('-') || s.contains("--") {
        return false;
    }
    s.bytes()
        .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
}

pub fn find_root(explicit: Option<&Path>) -> Result<PathBuf, String> {
    if let Some(p) = explicit {
        let c = fs::canonicalize(p).map_err(|e| format!("--root {}: {e}", p.display()))?;
        if c.join("skills").is_dir() {
            return Ok(c);
        }
        return Err(format!(
            "{} is not a skill-butler repo root (missing skills/)",
            c.display()
        ));
    }
    let mut cur =
        std::env::current_dir().map_err(|e| format!("cannot read current directory: {e}"))?;
    loop {
        if cur.join("skills").is_dir() && cur.join("shared").is_dir() {
            return fs::canonicalize(&cur).map_err(|e| format!("{}: {e}", cur.display()));
        }
        if !cur.pop() {
            break;
        }
    }
    Err("not inside a skill-butler repo (no skills/ and shared/ found); run from the repo or pass --root <dir>".into())
}

/// Extract `references/...` paths from one line. Paths are ASCII-ish; trailing
/// punctuation is trimmed and placeholders ending in `/` are ignored.
pub fn extract_refs_line(line: &str) -> Vec<String> {
    let mut out = Vec::new();
    for (start, _) in line.match_indices("references/") {
        let bytes = line.as_bytes();
        let mut end = start + "references/".len();
        while end < bytes.len() {
            let b = bytes[end];
            if b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'-' | b'/') {
                end += 1;
            } else {
                break;
            }
        }
        let mut r = &line[start..end];
        while r.ends_with(['.', ',', ';', ':', ')', ']']) {
            r = &r[..r.len() - 1];
        }
        if r == "references/" || r.ends_with('/') || r == "references/catalog.md" {
            continue;
        }
        if !out.iter().any(|x| x == r) {
            out.push(r.to_string());
        }
    }
    out
}

pub fn extract_refs(text: &str) -> Vec<(String, usize)> {
    let mut out = Vec::new();
    for (i, line) in text.lines().enumerate() {
        for r in extract_refs_line(line) {
            out.push((r, i + 1));
        }
    }
    out
}

pub fn shared_ref_rel(r: &str) -> Option<&str> {
    r.strip_prefix("references/shared/")
        .filter(|s| !s.is_empty())
}

pub fn collect_md_files(dir: &Path) -> Vec<PathBuf> {
    let mut out = Vec::new();
    fn walk(dir: &Path, out: &mut Vec<PathBuf>) {
        let Ok(rd) = fs::read_dir(dir) else { return };
        let mut entries: Vec<_> = rd.flatten().collect();
        entries.sort_by_key(|e| e.file_name());
        for entry in entries {
            let p = entry.path();
            let Ok(ft) = entry.file_type() else { continue };
            if ft.is_dir() {
                walk(&p, out);
            } else if ft.is_file() && p.extension().map(|e| e == "md").unwrap_or(false) {
                out.push(p);
            }
        }
    }
    walk(dir, &mut out);
    out
}

pub fn load_suite(root: &Path) -> LoadedSuite {
    let mut diagnostics = Vec::new();
    let skills_dir = root.join("skills");
    let mut skills = Vec::new();

    let rd = match fs::read_dir(&skills_dir) {
        Ok(rd) => rd,
        Err(e) => {
            diagnostics.push(Diagnostic::error(
                rel(&skills_dir, root),
                None,
                format!("cannot read skills/: {e}"),
            ));
            return LoadedSuite {
                root: root.to_path_buf(),
                skills,
                diagnostics,
            };
        }
    };
    let mut dirs: Vec<String> = rd
        .flatten()
        .filter_map(|e| {
            let ft = e.file_type().ok()?;
            let name = e.file_name().to_string_lossy().to_string();
            (ft.is_dir() && !name.starts_with('.')).then_some(name)
        })
        .collect();
    dirs.sort();

    for dir_name in dirs {
        let dir = skills_dir.join(&dir_name);
        let skill_file = dir.join("SKILL.md");
        let rel_path = rel(&skill_file, root);
        if !skill_file.is_file() {
            diagnostics.push(Diagnostic::error(rel(&dir, root), None, "missing SKILL.md"));
            continue;
        }
        let text = match fs::read_to_string(&skill_file) {
            Ok(t) => t,
            Err(e) => {
                diagnostics.push(Diagnostic::error(
                    rel_path,
                    None,
                    format!("cannot read file: {e}"),
                ));
                continue;
            }
        };
        match frontmatter::parse(&text) {
            Ok((meta, body)) => skills.push(Skill {
                dir_name,
                dir,
                skill_file,
                meta,
                body,
            }),
            Err((line, msg)) => diagnostics.push(Diagnostic::error(rel_path, line, msg)),
        }
    }
    LoadedSuite {
        root: root.to_path_buf(),
        skills,
        diagnostics,
    }
}

/// Recursively collect files under a directory (relative paths, sorted).
pub fn list_files_recursive(dir: &Path) -> Vec<PathBuf> {
    let mut out = Vec::new();
    fn walk(base: &Path, dir: &Path, out: &mut Vec<PathBuf>) {
        let Ok(rd) = fs::read_dir(dir) else { return };
        let mut entries: Vec<_> = rd.flatten().collect();
        entries.sort_by_key(|e| e.file_name());
        for entry in entries {
            let p = entry.path();
            let Ok(ft) = entry.file_type() else { continue };
            if ft.is_dir() {
                walk(base, &p, out);
            } else if ft.is_file() {
                if let Ok(r) = p.strip_prefix(base) {
                    out.push(r.to_path_buf());
                }
            }
        }
    }
    walk(dir, dir, &mut out);
    out
}

fn push_shared_refs(text: &str, queue: &mut Vec<String>) {
    for (r, _) in extract_refs(text) {
        if let Some(rel) = shared_ref_rel(&r) {
            queue.push(rel.to_string());
        }
    }
}

/// Unique shared reference files reachable from a skill's markdown files and
/// recursively from the shared files themselves.
pub fn collect_shared_refs(root: &Path, skill_dir: &Path) -> Result<BTreeSet<String>, String> {
    let mut seen: BTreeSet<String> = BTreeSet::new();
    let mut queue: Vec<String> = Vec::new();
    for file in collect_md_files(skill_dir) {
        if let Ok(text) = fs::read_to_string(&file) {
            push_shared_refs(&text, &mut queue);
        }
    }
    while let Some(rel) = queue.pop() {
        if !seen.insert(rel.clone()) {
            continue;
        }
        let src = root.join("shared").join(&rel);
        if !src.is_file() {
            return Err(format!(
                "missing shared file shared/{rel} (referenced by a skill)"
            ));
        }
        let text = fs::read_to_string(&src).map_err(|e| format!("shared/{rel}: {e}"))?;
        push_shared_refs(&text, &mut queue);
    }
    Ok(seen)
}

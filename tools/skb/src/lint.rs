use crate::model::{
    extract_refs, is_kebab, list_files_recursive, load_suite, rel, shared_ref_rel, Diagnostic,
    Level, LoadedSuite, Skill, ROUTER_SKILL,
};
use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::fs;
use std::path::Path;

pub struct LintReport {
    pub skills: usize,
    pub diagnostics: Vec<Diagnostic>,
    pub errors: usize,
    pub warnings: usize,
}

impl LintReport {
    pub fn ok(&self) -> bool {
        self.errors == 0
    }
}

fn validate_refs(root: &Path, skill: &Skill, skill_path: &str, diags: &mut Vec<Diagnostic>) {
    let skill_dir = &skill.dir;
    let mut reachable: BTreeSet<String> = BTreeSet::new();
    let mut shared_seen: BTreeSet<String> = BTreeSet::new();
    let mut queue: VecDeque<(String, String)> = VecDeque::new();
    queue.push_back((skill.body.clone(), skill_path.to_string()));

    while let Some((text, source)) = queue.pop_front() {
        for (r, line) in extract_refs(&text) {
            if let Some(shared) = shared_ref_rel(&r) {
                let target = root.join("shared").join(shared);
                if !target.is_file() {
                    diags.push(Diagnostic::error(
                        source.clone(),
                        Some(line),
                        format!("shared reference not found: shared/{shared}"),
                    ));
                    continue;
                }
                if shared_seen.insert(shared.to_string()) {
                    if let Ok(t) = fs::read_to_string(&target) {
                        queue.push_back((t, format!("shared/{shared}")));
                    }
                }
            } else {
                let target = skill_dir.join(&r);
                if !target.is_file() {
                    diags.push(Diagnostic::error(
                        source.clone(),
                        Some(line),
                        format!("referenced file not found: {r}"),
                    ));
                    continue;
                }
                if reachable.insert(r.clone()) {
                    if let Ok(t) = fs::read_to_string(&target) {
                        queue.push_back((t, rel(&target, root)));
                    }
                }
            }
        }
    }

    // Orphan files under references/ (except generated/shared copies).
    let refs_dir = skill_dir.join("references");
    if refs_dir.is_dir() {
        for rel_file in list_files_recursive(&refs_dir) {
            let rel_str = rel_file.to_string_lossy().replace('\\', "/");
            if rel_str.starts_with("shared/") {
                continue;
            }
            let reference = format!("references/{rel_str}");
            if !reachable.contains(&reference) {
                let path = rel(&refs_dir.join(&rel_file), root);
                diags.push(Diagnostic::warning(
                    path,
                    None,
                    "unreferenced file under references/ (orphan)",
                ));
            }
        }
    }
}

fn validate_skill(root: &Path, skill: &Skill, diags: &mut Vec<Diagnostic>) {
    let path = rel(&skill.skill_file, root);
    let meta = &skill.meta;

    if !is_kebab(&skill.dir_name) {
        diags.push(Diagnostic::error(
            &path,
            None,
            format!(
                "directory name `{}` must be lowercase kebab-case",
                skill.dir_name
            ),
        ));
    }
    if meta.name.trim().is_empty() {
        diags.push(Diagnostic::error(&path, None, "missing frontmatter `name`"));
    } else if !is_kebab(&meta.name) {
        diags.push(Diagnostic::error(
            &path,
            None,
            format!("name `{}` must be lowercase kebab-case", meta.name),
        ));
    } else if meta.name != skill.dir_name {
        diags.push(Diagnostic::error(
            &path,
            None,
            format!(
                "name `{}` does not match directory `{}`",
                meta.name, skill.dir_name
            ),
        ));
    }

    let desc = meta.description.trim();
    if desc.is_empty() {
        diags.push(Diagnostic::error(
            &path,
            None,
            "frontmatter `description` is required",
        ));
    } else if desc.chars().count() > 1024 {
        diags.push(Diagnostic::error(
            &path,
            None,
            "description exceeds 1024 characters",
        ));
    }

    let invocation = meta.invocation_or_default();
    if invocation != "model" && invocation != "user" {
        diags.push(Diagnostic::error(
            &path,
            None,
            format!("invocation must be `model` or `user`, got `{invocation}`"),
        ));
    }
    if let Some(status) = &meta.status {
        if !matches!(status.as_str(), "stable" | "experimental" | "deprecated") {
            diags.push(Diagnostic::warning(
                &path,
                None,
                format!("unknown status `{status}` (expected stable/experimental/deprecated)"),
            ));
        }
    }
    for (key, _) in &meta.extra {
        diags.push(Diagnostic::warning(
            &path,
            None,
            format!("unknown frontmatter key `{key}` (ignored)"),
        ));
    }

    if invocation == "model" && meta.triggers.is_empty() {
        diags.push(Diagnostic::error(
            &path,
            None,
            "model-invoked skills need a non-empty `triggers` array",
        ));
    }
    let mut seen_triggers = BTreeSet::new();
    for t in &meta.triggers {
        let norm = t.trim().to_lowercase();
        if norm.is_empty() {
            diags.push(Diagnostic::error(&path, None, "empty trigger"));
        } else if !seen_triggers.insert(norm) {
            diags.push(Diagnostic::error(
                &path,
                None,
                format!("duplicate trigger `{t}` in this skill"),
            ));
        }
    }

    let mut seen_aliases = BTreeSet::new();
    for a in &meta.aliases {
        let norm = a.trim().to_lowercase();
        if !is_kebab(&norm) {
            diags.push(Diagnostic::error(
                &path,
                None,
                format!("alias `{a}` must be lowercase kebab-case"),
            ));
        } else if !seen_aliases.insert(norm.clone()) {
            diags.push(Diagnostic::error(
                &path,
                None,
                format!("duplicate alias `{a}` in this skill"),
            ));
        } else if norm == meta.name.to_lowercase() {
            diags.push(Diagnostic::error(
                &path,
                None,
                format!("alias `{a}` repeats the skill name"),
            ));
        }
    }

    let mut seen_modes = BTreeSet::new();
    let body_lower = skill.body.to_lowercase();
    for m in &meta.modes {
        let norm = m.trim().to_lowercase();
        if !is_kebab(&norm) {
            diags.push(Diagnostic::error(
                &path,
                None,
                format!("mode `{m}` must be lowercase kebab-case"),
            ));
        } else if !seen_modes.insert(norm.clone()) {
            diags.push(Diagnostic::error(
                &path,
                None,
                format!("duplicate mode `{m}` in this skill"),
            ));
        } else if !body_lower.contains(&norm) {
            diags.push(Diagnostic::warning(
                &path,
                None,
                format!("mode `{m}` is declared but never mentioned in SKILL.md"),
            ));
        }
    }

    validate_refs(root, skill, &path, diags);
}

pub fn lint_suite(suite: &LoadedSuite) -> Vec<Diagnostic> {
    let mut diags = suite.diagnostics.clone();
    if suite.skills.is_empty() {
        diags.push(Diagnostic::error(
            "skills",
            None,
            "no readable skills found",
        ));
    }
    if !suite.skills.iter().any(|s| s.dir_name == ROUTER_SKILL) {
        diags.push(Diagnostic::error(
            format!("skills/{ROUTER_SKILL}"),
            None,
            format!("missing required {ROUTER_SKILL} router skill"),
        ));
    }
    for skill in &suite.skills {
        validate_skill(&suite.root, skill, &mut diags);
    }

    // Cross-skill checks: names, aliases, triggers.
    let mut name_owner: BTreeMap<String, String> = BTreeMap::new();
    let mut alias_owner: BTreeMap<String, (String, String)> = BTreeMap::new(); // alias -> (owner, original)
    for skill in &suite.skills {
        let n = skill.meta.name.trim().to_lowercase();
        if !n.is_empty() {
            if let Some(prev) = name_owner.insert(n.clone(), skill.dir_name.clone()) {
                diags.push(Diagnostic::error(
                    rel(&skill.skill_file, &suite.root),
                    None,
                    format!("skill name `{n}` also used by `{prev}`"),
                ));
            }
        }
        for alias in &skill.meta.aliases {
            let a = alias.trim().to_lowercase();
            if a.is_empty() {
                continue;
            }
            if let Some((prev, _)) = alias_owner.get(&a) {
                if prev != &skill.dir_name {
                    diags.push(Diagnostic::error(
                        rel(&skill.skill_file, &suite.root),
                        None,
                        format!("alias `{alias}` also used by `{prev}`"),
                    ));
                }
            } else {
                alias_owner.insert(a, (skill.dir_name.clone(), alias.clone()));
            }
        }
    }
    for (alias, (owner, _)) in &alias_owner {
        if let Some(name_owner_of) = name_owner.get(alias) {
            if name_owner_of != owner {
                diags.push(Diagnostic::error(
                    format!("skills/{owner}/SKILL.md"),
                    None,
                    format!("alias `{alias}` collides with skill name `{name_owner_of}`"),
                ));
            }
        }
    }
    let mut trigger_owner: BTreeMap<String, (String, String)> = BTreeMap::new();
    for skill in &suite.skills {
        if skill.meta.invocation_or_default() != "model" {
            continue;
        }
        let path = rel(&skill.skill_file, &suite.root);
        for t in &skill.meta.triggers {
            let norm = t.trim().to_lowercase();
            if norm.is_empty() {
                continue;
            }
            if let Some((prev, _)) = trigger_owner.get(&norm) {
                if prev != &skill.dir_name {
                    diags.push(Diagnostic::error(
                        &path,
                        None,
                        format!("trigger `{t}` also used by `{prev}`"),
                    ));
                }
            } else {
                trigger_owner.insert(norm.clone(), (skill.dir_name.clone(), t.clone()));
            }
            if let Some((owner, original)) = alias_owner.get(&norm) {
                if owner != &skill.dir_name {
                    diags.push(Diagnostic::error(
                        &path,
                        None,
                        format!("trigger `{t}` collides with alias `{original}` of `{owner}`"),
                    ));
                }
            }
        }
    }

    diags
}

pub fn lint_report(root: &Path) -> LintReport {
    let suite = load_suite(root);
    let diagnostics = lint_suite(&suite);
    let errors = diagnostics
        .iter()
        .filter(|d| d.level == Level::Error)
        .count();
    let warnings = diagnostics
        .iter()
        .filter(|d| d.level == Level::Warning)
        .count();
    LintReport {
        skills: suite.skills.len(),
        diagnostics,
        errors,
        warnings,
    }
}

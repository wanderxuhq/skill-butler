use crate::frontmatter;
use crate::model::{extract_refs, list_files_recursive, load_suite, ROUTER_SKILL};
use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

pub struct Candidate {
    pub name: String,
    pub score: i32,
    pub signals: Vec<String>,
}

pub struct InspectReport {
    pub skill_file: String,
    pub name: String,
    pub description: String,
    pub triggers: Vec<String>,
    pub aliases: Vec<String>,
    pub modes: Vec<String>,
    pub references: Vec<String>,
    pub scripts: Vec<String>,
    pub candidates: Vec<Candidate>,
}

pub fn resolve_source(arg: &str) -> Result<PathBuf, String> {
    let p = PathBuf::from(arg);
    if p.is_file() {
        return Ok(p);
    }
    if p.is_dir() && p.join("SKILL.md").is_file() {
        return Ok(p.join("SKILL.md"));
    }
    if let Ok(home) = std::env::var("HOME") {
        for base in [".agents/skills", ".claude/skills"] {
            let candidate = PathBuf::from(&home).join(base).join(arg).join("SKILL.md");
            if candidate.is_file() {
                return Ok(candidate);
            }
        }
    }
    Err(format!("source skill not found: {arg} (expected a directory with SKILL.md, a SKILL.md path, or an installed skill name)"))
}

fn tokens(text: &str) -> BTreeSet<String> {
    let lower = text.to_lowercase();
    let mut out = BTreeSet::new();
    const STOP: &[&str] = &[
        "the", "and", "for", "with", "use", "when", "this", "that", "from", "into", "your", "you",
        "are", "not", "but", "its", "has", "have", "can", "will", "all", "one", "any", "out",
        "per", "run", "only", "like", "how", "what", "skill", "skills",
    ];
    let mut word = String::new();
    let is_word_char = |c: char| c.is_ascii_alphanumeric() || c == '_' || c == '-';
    for ch in lower.chars() {
        if is_word_char(ch) {
            word.push(ch);
        } else {
            if word.len() >= 3 && !STOP.contains(&word.as_str()) {
                out.insert(std::mem::take(&mut word));
            } else {
                word.clear();
            }
        }
    }
    if word.len() >= 3 && !STOP.contains(&word.as_str()) {
        out.insert(word);
    }
    // CJK bigrams for Chinese prompts/descriptions.
    let chars: Vec<char> = lower.chars().collect();
    for i in 0..chars.len().saturating_sub(1) {
        if chars[i].is_alphabetic()
            && !chars[i].is_ascii()
            && chars[i + 1].is_alphabetic()
            && !chars[i + 1].is_ascii()
        {
            let mut bg = String::new();
            bg.push(chars[i]);
            bg.push(chars[i + 1]);
            if !STOP.contains(&bg.as_str()) {
                out.insert(bg);
            }
        }
    }
    out
}

fn lower_set(items: &[String]) -> BTreeSet<String> {
    items
        .iter()
        .map(|s| s.trim().to_lowercase())
        .filter(|s| !s.is_empty())
        .collect()
}

pub fn inspect(root: &Path, source_arg: &str, limit: usize) -> Result<InspectReport, String> {
    let skill_file = resolve_source(source_arg)?;
    let text =
        fs::read_to_string(&skill_file).map_err(|e| format!("{}: {e}", skill_file.display()))?;
    let (meta, body) = frontmatter::parse(&text).map_err(|(line, msg)| match line {
        Some(l) => format!("{}:{}: {msg}", skill_file.display(), l),
        None => format!("{}: {msg}", skill_file.display()),
    })?;
    let skill_dir = skill_file.parent().unwrap_or_else(|| Path::new("."));
    let mut scripts = Vec::new();
    let mut references = Vec::new();
    for (r, _) in extract_refs(&body) {
        if !references.contains(&r) {
            references.push(r);
        }
    }
    for f in list_files_recursive(skill_dir) {
        let s = f.to_string_lossy().replace('\\', "/");
        let ext = f.extension().and_then(|e| e.to_str()).unwrap_or("");
        if matches!(
            ext,
            "sh" | "bash" | "js" | "mjs" | "ts" | "py" | "rb" | "go" | "rs"
        ) {
            scripts.push(s);
        }
    }

    let suite = load_suite(root);
    let s_triggers = lower_set(&meta.triggers);
    let mut s_name_list = vec![meta.name.clone()];
    s_name_list.extend(meta.aliases.clone());
    let s_names = lower_set(&s_name_list);
    let s_tokens = tokens(&format!(
        "{} {} {}",
        meta.description,
        meta.triggers.join(" "),
        meta.aliases.join(" ")
    ));
    let mut candidates = Vec::new();
    for skill in &suite.skills {
        if skill.dir_name == ROUTER_SKILL {
            continue;
        }
        let mut score = 0i32;
        let mut signals = Vec::new();
        let mut t_name_list = vec![skill.dir_name.clone(), skill.meta.name.clone()];
        t_name_list.extend(skill.meta.aliases.clone());
        let t_names = lower_set(&t_name_list);
        let name_hits: Vec<&String> = s_names.intersection(&t_names).collect();
        if !name_hits.is_empty() {
            score += 10 * name_hits.len() as i32;
            signals.push(format!(
                "name/alias match: {}",
                name_hits
                    .iter()
                    .map(|s| format!("`{s}`"))
                    .collect::<Vec<_>>()
                    .join(", ")
            ));
        }
        let t_triggers = lower_set(&skill.meta.triggers);
        let trigger_hits: Vec<&String> = s_triggers.intersection(&t_triggers).collect();
        if !trigger_hits.is_empty() {
            score += 4 * trigger_hits.len() as i32;
            signals.push(format!(
                "shared triggers: {}",
                trigger_hits
                    .iter()
                    .take(6)
                    .map(|s| format!("`{s}`"))
                    .collect::<Vec<_>>()
                    .join(", ")
            ));
        }
        let t_tokens = tokens(&format!(
            "{} {}",
            skill.meta.description,
            skill.meta.triggers.join(" ")
        ));
        let token_hits: Vec<&String> = s_tokens.intersection(&t_tokens).collect();
        if !token_hits.is_empty() {
            score += token_hits.len() as i32;
            signals.push(format!(
                "shared terms: {}",
                token_hits
                    .iter()
                    .take(6)
                    .map(|s| format!("`{s}`"))
                    .collect::<Vec<_>>()
                    .join(", ")
            ));
        }
        if score > 0 {
            candidates.push(Candidate {
                name: skill.dir_name.clone(),
                score,
                signals,
            });
        }
    }
    candidates.sort_by(|a, b| b.score.cmp(&a.score).then_with(|| a.name.cmp(&b.name)));
    candidates.truncate(limit);

    Ok(InspectReport {
        skill_file: skill_file.display().to_string(),
        name: meta.name,
        description: meta.description,
        triggers: meta.triggers,
        aliases: meta.aliases,
        modes: meta.modes,
        references,
        scripts,
        candidates,
    })
}

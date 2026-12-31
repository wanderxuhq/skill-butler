use crate::model::{Skill, ROUTER_SKILL};

pub struct RouteHit {
    pub name: String,
    pub matched: Vec<String>,
}

fn contains_trigger(text: &str, trigger: &str) -> bool {
    if !trigger.is_ascii() {
        return text.contains(trigger);
    }
    let mut start = 0;
    while let Some(rel) = text[start..].find(trigger) {
        let idx = start + rel;
        let end = idx + trigger.len();
        let before_ok = text[..idx]
            .chars()
            .next_back()
            .map(|c| !c.is_ascii_alphanumeric())
            .unwrap_or(true);
        let after_ok = text[end..]
            .chars()
            .next()
            .map(|c| !c.is_ascii_alphanumeric())
            .unwrap_or(true);
        if before_ok && after_ok {
            return true;
        }
        start = idx + 1;
    }
    false
}

/// Match a prompt against model-invoked skills' trigger phrases. This is a
/// static check for trigger ownership and coverage, not a replacement for the
/// model's own routing.
pub fn match_skills(skills: &[Skill], text: &str) -> Vec<RouteHit> {
    let lower = text.to_lowercase();
    let mut hits = Vec::new();
    for skill in skills {
        if skill.dir_name == ROUTER_SKILL || skill.meta.invocation_or_default() != "model" {
            continue;
        }
        let mut matched = Vec::new();
        for trigger in &skill.meta.triggers {
            let norm = trigger.trim().to_lowercase();
            if norm.is_empty() {
                continue;
            }
            if contains_trigger(&lower, &norm) {
                matched.push(trigger.trim().to_string());
            }
        }
        if !matched.is_empty() {
            hits.push(RouteHit {
                name: skill.dir_name.clone(),
                matched,
            });
        }
    }
    hits.sort_by(|a, b| {
        b.matched
            .len()
            .cmp(&a.matched.len())
            .then_with(|| a.name.cmp(&b.name))
    });
    hits
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::Skill;
    use crate::frontmatter::Meta;
    use std::path::PathBuf;

    fn skill(dir: &str, triggers: &[&str]) -> Skill {
        Skill {
            dir_name: dir.into(),
            dir: PathBuf::new(),
            skill_file: PathBuf::new(),
            meta: Meta {
                name: dir.into(),
                description: String::new(),
                invocation: Some("model".into()),
                triggers: triggers.iter().map(|s| s.to_string()).collect(),
                ..Default::default()
            },
            body: String::new(),
        }
    }

    #[test]
    fn ascii_triggers_need_word_boundaries() {
        assert!(!contains_trigger("explain this", "plan"));
        assert!(contains_trigger("write a plan", "plan"));
        assert!(contains_trigger("中文plan测试", "plan"));
        assert!(contains_trigger("帮我拆解任务", "拆解"));
    }

    #[test]
    fn ranks_by_matched_trigger_count() {
        let skills = vec![
            skill("alpha", &["one"]),
            skill("beta", &["two", "two words"]),
        ];
        let hits = match_skills(&skills, "do two words");
        assert_eq!(hits.len(), 1);
        assert_eq!(hits[0].name, "beta");
        assert_eq!(hits[0].matched.len(), 2);
    }
}

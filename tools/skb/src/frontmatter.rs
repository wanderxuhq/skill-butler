//! Strict parser/serializer for the flat frontmatter subset used by SKILL.md.
//!
//! Supported: single-line `key: value`, double/single quoted strings, inline
//! arrays `[a, b, c]`. Nested YAML and multi-line values are rejected with a
//! line-numbered error instead of being misread.

#[derive(Debug, Clone, Default)]
pub struct Meta {
    pub name: String,
    pub description: String,
    pub version: Option<String>,
    pub status: Option<String>,
    pub invocation: Option<String>,
    pub triggers: Vec<String>,
    pub aliases: Vec<String>,
    pub modes: Vec<String>,
    pub extra: Vec<(String, String)>,
}

impl Meta {
    pub fn invocation_or_default(&self) -> &str {
        self.invocation.as_deref().unwrap_or("model")
    }
}

fn parse_array(raw: &str, line: usize) -> Result<Vec<String>, (Option<usize>, String)> {
    let inner = raw[1..raw.len() - 1].trim();
    if inner.is_empty() {
        return Ok(Vec::new());
    }
    let mut out = Vec::new();
    for part in inner.split(',') {
        let item = parse_scalar(part.trim(), line)?;
        if item.is_empty() {
            return Err((Some(line), "empty item in array".into()));
        }
        out.push(item);
    }
    Ok(out)
}

fn parse_scalar(raw: &str, line: usize) -> Result<String, (Option<usize>, String)> {
    let raw = raw.trim();
    if raw.is_empty() {
        return Ok(String::new());
    }
    if raw.starts_with('"') {
        let mut chars = raw[1..].chars();
        let mut out = String::new();
        let mut closed = false;
        while let Some(c) = chars.next() {
            match c {
                '\\' => match chars.next() {
                    Some('"') => out.push('"'),
                    Some('\\') => out.push('\\'),
                    Some('n') => out.push('\n'),
                    Some('t') => out.push('\t'),
                    Some(other) => {
                        return Err((
                            Some(line),
                            format!("unsupported escape \\{other} in quoted value"),
                        ));
                    }
                    None => return Err((Some(line), "unterminated escape in quoted value".into())),
                },
                '"' => {
                    closed = true;
                    break;
                }
                other => out.push(other),
            }
        }
        if !closed {
            return Err((Some(line), "unterminated double-quoted value".into()));
        }
        if !chars.as_str().trim().is_empty() {
            return Err((
                Some(line),
                "unexpected characters after closing quote".into(),
            ));
        }
        return Ok(out);
    }
    if raw.starts_with('\'') {
        if raw.len() < 2 || !raw.ends_with('\'') {
            return Err((Some(line), "unterminated single-quoted value".into()));
        }
        let inner = &raw[1..raw.len() - 1];
        return Ok(inner.replace("''", "'"));
    }
    Ok(raw.to_string())
}

/// Parse a full SKILL.md document. Returns metadata and the body after frontmatter.
pub fn parse(text: &str) -> Result<(Meta, String), (Option<usize>, String)> {
    let cleaned = text.strip_prefix('\u{feff}').unwrap_or(text);
    let lines: Vec<&str> = cleaned
        .split('\n')
        .map(|l| l.strip_suffix('\r').unwrap_or(l))
        .collect();
    if lines.first().map(|l| l.trim()) != Some("---") {
        return Err((
            Some(1),
            "missing opening frontmatter delimiter `---`".into(),
        ));
    }
    let mut end = None;
    for (i, line) in lines.iter().enumerate().skip(1) {
        if line.trim() == "---" {
            end = Some(i);
            break;
        }
    }
    let Some(end) = end else {
        return Err((
            Some(1),
            "missing closing frontmatter delimiter `---`".into(),
        ));
    };

    let mut meta = Meta::default();
    let mut seen = std::collections::BTreeSet::new();
    for (idx, line) in lines.iter().enumerate().take(end).skip(1) {
        let lineno = idx + 1;
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') {
            continue;
        }
        if line.starts_with(' ') || line.starts_with('\t') {
            return Err((
                Some(lineno),
                "indented/multiline YAML values are not supported; keep each field on one line"
                    .into(),
            ));
        }
        let Some(colon) = line.find(':') else {
            return Err((
                Some(lineno),
                format!("expected `key: value`, got `{trimmed}`"),
            ));
        };
        let key = line[..colon].trim();
        if key.is_empty()
            || !key
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-')
        {
            return Err((Some(lineno), format!("invalid frontmatter key `{key}`")));
        }
        if !seen.insert(key.to_string()) {
            return Err((Some(lineno), format!("duplicate frontmatter key `{key}`")));
        }
        let raw_value = line[colon + 1..].trim();
        if raw_value.is_empty() {
            return Err((
                Some(lineno),
                format!("empty value for `{key}` (multi-line values are not supported)"),
            ));
        }
        let value = raw_value;

        match key {
            "name" | "description" | "version" | "status" | "invocation" => {
                let parsed = parse_scalar(value, lineno)?;
                match key {
                    "name" => meta.name = parsed,
                    "description" => meta.description = parsed,
                    "version" => meta.version = Some(parsed),
                    "status" => meta.status = Some(parsed),
                    "invocation" => meta.invocation = Some(parsed),
                    _ => {}
                }
            }
            "triggers" | "aliases" | "modes" => {
                if !value.starts_with('[') || !value.ends_with(']') {
                    return Err((
                        Some(lineno),
                        format!("`{key}` must be an inline array like [a, b]"),
                    ));
                }
                let parsed = parse_array(value, lineno)?;
                match key {
                    "triggers" => meta.triggers = parsed,
                    "aliases" => meta.aliases = parsed,
                    "modes" => meta.modes = parsed,
                    _ => {}
                }
            }
            _ => {
                let parsed = if value.starts_with('[') && value.ends_with(']') {
                    parse_array(value, lineno)?.join(", ")
                } else {
                    parse_scalar(value, lineno)?
                };
                meta.extra.push((key.to_string(), parsed));
            }
        }
    }

    let body = lines[end + 1..].join("\n");
    Ok((meta, body))
}

fn quote(value: &str) -> String {
    let mut out = String::with_capacity(value.len() + 2);
    out.push('"');
    for c in value.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\t' => out.push_str("\\t"),
            other => out.push(other),
        }
    }
    out.push('"');
    out
}

fn array_item(value: &str) -> String {
    if value.contains(',')
        || value.contains('[')
        || value.contains(']')
        || value.starts_with(' ')
        || value.ends_with(' ')
    {
        quote(value)
    } else {
        value.to_string()
    }
}

pub fn render(meta: &Meta) -> String {
    let mut out = String::from("---\n");
    out.push_str(&format!("name: {}\n", meta.name));
    out.push_str(&format!("description: {}\n", quote(&meta.description)));
    if let Some(v) = &meta.version {
        out.push_str(&format!("version: {v}\n"));
    }
    if let Some(v) = &meta.status {
        out.push_str(&format!("status: {v}\n"));
    }
    out.push_str(&format!("invocation: {}\n", meta.invocation_or_default()));
    if !meta.triggers.is_empty() {
        out.push_str(&format!(
            "triggers: [{}]\n",
            meta.triggers
                .iter()
                .map(|s| array_item(s))
                .collect::<Vec<_>>()
                .join(", ")
        ));
    }
    if !meta.aliases.is_empty() {
        out.push_str(&format!(
            "aliases: [{}]\n",
            meta.aliases
                .iter()
                .map(|s| array_item(s))
                .collect::<Vec<_>>()
                .join(", ")
        ));
    }
    if !meta.modes.is_empty() {
        out.push_str(&format!(
            "modes: [{}]\n",
            meta.modes
                .iter()
                .map(|s| array_item(s))
                .collect::<Vec<_>>()
                .join(", ")
        ));
    }
    out.push_str("---\n");
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_flat_frontmatter() {
        let text = "---\nname: demo\ndescription: \"Hello: world\"\ninvocation: model\ntriggers: [  a , b c , 用例 ]\naliases: [old-name]\nmodes: [one, two]\n---\n\n# Demo\n";
        let (meta, body) = parse(text).unwrap();
        assert_eq!(meta.name, "demo");
        assert_eq!(meta.description, "Hello: world");
        assert_eq!(meta.triggers, vec!["a", "b c", "用例"]);
        assert_eq!(meta.aliases, vec!["old-name"]);
        assert_eq!(meta.modes, vec!["one", "two"]);
        assert!(body.contains("# Demo"));
    }

    #[test]
    fn rejects_multiline_and_duplicates() {
        assert!(parse("---\nname: a\ndescription: >\n  hi\n---\n").is_err());
        assert!(parse("---\nname: a\nname: b\ndescription: hi\n---\n").is_err());
        assert!(parse("no frontmatter").is_err());
    }

    #[test]
    fn round_trips_render() {
        let meta = Meta {
            name: "x".into(),
            description: "has \"quotes\" and: colons".into(),
            invocation: Some("model".into()),
            triggers: vec!["a".into(), "two words".into()],
            aliases: vec!["old".into()],
            modes: vec!["m".into()],
            ..Default::default()
        };
        let rendered = render(&meta);
        let (parsed, _) = parse(&format!("{rendered}\n")).unwrap();
        assert_eq!(parsed.description, meta.description);
        assert_eq!(parsed.triggers, meta.triggers);
        assert_eq!(parsed.aliases, meta.aliases);
        assert_eq!(parsed.modes, meta.modes);
    }
}

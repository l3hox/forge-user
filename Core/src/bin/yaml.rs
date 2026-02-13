//! YAML CLI — query arbitrary YAML files from shell scripts.
//!
//! Replaces Core/lib/parser.sh with a compiled binary.
//! Output format matches parser.sh exactly for drop-in replacement.
//!
//! Usage:
//!   yaml value  <file> <key> [default]
//!   yaml list   <file> <key>
//!   yaml map    <file> <key>
//!   yaml nested <file> <parent> <child> [default]

use serde_yaml::{Mapping, Value};
use std::{env, fs, process};

fn load(path: &str) -> Value {
    let Ok(content) = fs::read_to_string(path) else {
        return Value::Mapping(Mapping::default());
    };
    serde_yaml::from_str(&content).unwrap_or(Value::Mapping(Mapping::default()))
}

fn as_str(v: &Value) -> String {
    match v {
        Value::String(s) => s.clone(),
        Value::Number(n) => n.to_string(),
        Value::Bool(b) => b.to_string(),
        Value::Null => String::new(),
        _ => format!("{v:?}"),
    }
}

/// Strip surrounding quotes from a string value.
fn strip_quotes(s: &str) -> &str {
    let s = s.trim();
    if (s.starts_with('"') && s.ends_with('"'))
        || (s.starts_with('\'') && s.ends_with('\''))
    {
        &s[1..s.len() - 1]
    } else {
        s
    }
}

fn cmd_value(args: &[String]) {
    if args.len() < 2 {
        eprintln!("Usage: yaml value <file> <key> [default]");
        process::exit(1);
    }
    let doc = load(&args[0]);
    let default = args.get(2).map_or("", |s| s.as_str());

    match doc.get(&args[1]) {
        Some(Value::String(_) | Value::Number(_) | Value::Bool(_)) => {
            let s = as_str(doc.get(&args[1]).unwrap());
            println!("{}", strip_quotes(&s));
        }
        _ => println!("{default}"),
    }
}

fn cmd_list(args: &[String]) {
    if args.len() < 2 {
        eprintln!("Usage: yaml list <file> <key>");
        process::exit(1);
    }
    let doc = load(&args[0]);

    if let Some(Value::Sequence(items)) = doc.get(&args[1]) {
        for item in items {
            let s = as_str(item);
            let s = strip_quotes(&s);
            if !s.is_empty() {
                println!("{s}");
            }
        }
    }
}

fn cmd_map(args: &[String]) {
    if args.len() < 2 {
        eprintln!("Usage: yaml map <file> <key>");
        process::exit(1);
    }
    let doc = load(&args[0]);

    if let Some(Value::Mapping(map)) = doc.get(&args[1]) {
        for (k, v) in map {
            let key = as_str(k);
            if let Value::Sequence(items) = v {
                // List value: emit one row per item with same key
                for item in items {
                    let val = as_str(item);
                    let val = strip_quotes(&val);
                    if !val.is_empty() {
                        println!("{key}\t{val}");
                    }
                }
            } else {
                let val = as_str(v);
                let val = strip_quotes(&val);
                if !key.is_empty() && !val.is_empty() {
                    println!("{key}\t{val}");
                }
            }
        }
    }
}

fn cmd_nested(args: &[String]) {
    if args.len() < 3 {
        eprintln!("Usage: yaml nested <file> <parent> <child> [default]");
        process::exit(1);
    }
    let doc = load(&args[0]);
    let default = args.get(3).map_or("", |s| s.as_str());

    if let Some(Value::Mapping(map)) = doc.get(&args[1]) {
        for (k, v) in map {
            if as_str(k) == args[2] {
                let s = as_str(v);
                let s = strip_quotes(&s);
                if !s.is_empty() {
                    println!("{s}");
                    return;
                }
            }
        }
    }
    println!("{default}");
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 2 {
        eprintln!("Usage: yaml <value|list|map|nested> <file> <key> [...]");
        process::exit(1);
    }

    let cmd = args[1].as_str();
    let rest = &args[2..];

    match cmd {
        "value" => cmd_value(rest),
        "list" => cmd_list(rest),
        "map" => cmd_map(rest),
        "nested" => cmd_nested(rest),
        _ => {
            eprintln!("Unknown command: {cmd}");
            eprintln!("Commands: value, list, map, nested");
            process::exit(1);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write as IoWrite;

    fn temp_yaml(content: &str) -> tempfile::NamedTempFile {
        let mut f = tempfile::NamedTempFile::new().unwrap();
        f.write_all(content.as_bytes()).unwrap();
        f.flush().unwrap();
        f
    }

    #[test]
    fn value_scalar() {
        let f = temp_yaml("name: forge-test\nversion: 0.1.0\n");
        let doc = load(f.path().to_str().unwrap());
        assert_eq!(as_str(doc.get("name").unwrap()), "forge-test");
        assert_eq!(as_str(doc.get("version").unwrap()), "0.1.0");
    }

    #[test]
    fn value_missing_returns_null() {
        let f = temp_yaml("name: test\n");
        let doc = load(f.path().to_str().unwrap());
        assert!(doc.get("missing").is_none());
    }

    #[test]
    fn list_block_syntax() {
        let f = temp_yaml("modules:\n  - alpha\n  - beta\n  - gamma\n");
        let doc = load(f.path().to_str().unwrap());
        if let Some(Value::Sequence(items)) = doc.get("modules") {
            let strs: Vec<String> = items.iter().map(as_str).collect();
            assert_eq!(strs, vec!["alpha", "beta", "gamma"]);
        } else {
            panic!("expected sequence");
        }
    }

    #[test]
    fn list_flow_syntax() {
        let f = temp_yaml("events: [SessionStart, PreToolUse]\n");
        let doc = load(f.path().to_str().unwrap());
        if let Some(Value::Sequence(items)) = doc.get("events") {
            let strs: Vec<String> = items.iter().map(as_str).collect();
            assert_eq!(strs, vec!["SessionStart", "PreToolUse"]);
        } else {
            panic!("expected sequence");
        }
    }

    #[test]
    fn map_scalar_values() {
        let f = temp_yaml("user:\n  root: Vaults/Personal\n  name: test\n");
        let doc = load(f.path().to_str().unwrap());
        if let Some(Value::Mapping(map)) = doc.get("user") {
            assert_eq!(as_str(map.get("root").unwrap()), "Vaults/Personal");
            assert_eq!(as_str(map.get("name").unwrap()), "test");
        } else {
            panic!("expected mapping");
        }
    }

    #[test]
    fn map_list_values() {
        let f = temp_yaml("commands:\n  hooks: [pre, post]\n  run: test\n");
        let doc = load(f.path().to_str().unwrap());
        if let Some(Value::Mapping(map)) = doc.get("commands") {
            match map.get("hooks").unwrap() {
                Value::Sequence(items) => {
                    assert_eq!(items.len(), 2);
                    assert_eq!(as_str(&items[0]), "pre");
                }
                _ => panic!("expected sequence"),
            }
        } else {
            panic!("expected mapping");
        }
    }

    #[test]
    fn nested_extraction() {
        let f = temp_yaml("user:\n  root: Vaults/Personal\n  name: test\n");
        let doc = load(f.path().to_str().unwrap());
        if let Some(Value::Mapping(map)) = doc.get("user") {
            assert_eq!(as_str(map.get("root").unwrap()), "Vaults/Personal");
        } else {
            panic!("expected mapping");
        }
    }

    #[test]
    fn missing_file_returns_empty_mapping() {
        let doc = load("/nonexistent/path.yaml");
        assert!(doc.is_mapping());
        assert!(doc.as_mapping().unwrap().is_empty());
    }

    #[test]
    fn quoted_values_stripped() {
        assert_eq!(strip_quotes("\"hello\""), "hello");
        assert_eq!(strip_quotes("'world'"), "world");
        assert_eq!(strip_quotes("plain"), "plain");
    }
}

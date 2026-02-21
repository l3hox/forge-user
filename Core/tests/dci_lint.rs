//! Skill lint — validates SKILL.md files:
//! 1. DCI `!` backtick lines don't use `${...}` variable expansion
//! 2. DCI lines follow the `dispatch skill-load` pattern
//! 3. Bash code blocks in operational skills don't use `CLAUDE_PLUGIN_ROOT`
//!
//! Runs as part of `cargo test` / `make test`. Catches regressions from
//! any source — human edits, Claude Code, Gemini CLI, Codex, `OpenCode`.

use std::fs;
use std::path::{Path, PathBuf};

/// Project root is one level above `CARGO_MANIFEST_DIR` (Core/).
fn project_root() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .unwrap()
        .to_path_buf()
}

/// Walk `skills/*/SKILL.md` under a given directory.
fn find_skill_files(dir: &Path) -> Vec<PathBuf> {
    let mut results = Vec::new();
    let Ok(entries) = fs::read_dir(dir) else {
        return results;
    };
    for entry in entries.flatten() {
        let skill_md = entry.path().join("SKILL.md");
        if skill_md.exists() {
            results.push(skill_md);
        }
    }
    results
}

/// Collect all SKILL.md files from Core/skills/ and Modules/*/skills/.
fn collect_all_skill_files() -> Vec<PathBuf> {
    let root = project_root();
    let mut all = Vec::new();

    // Core skills
    all.extend(find_skill_files(&root.join("Core/skills")));

    // Module skills
    let modules_dir = root.join("Modules");
    if let Ok(entries) = fs::read_dir(modules_dir) {
        for entry in entries.flatten() {
            if entry.path().is_dir() {
                all.extend(find_skill_files(&entry.path().join("skills")));
            }
        }
    }

    all
}

/// Extract DCI lines from a SKILL.md file, skipping lines inside code fences.
/// Returns `(line_number, line_content)` pairs.
fn extract_dci_lines(content: &str) -> Vec<(usize, &str)> {
    let mut in_code_fence = false;
    let mut dci_lines = Vec::new();

    for (i, line) in content.lines().enumerate() {
        if line.starts_with("```") {
            in_code_fence = !in_code_fence;
            continue;
        }
        if !in_code_fence && line.starts_with("!`") {
            dci_lines.push((i + 1, line));
        }
    }

    dci_lines
}

#[test]
fn at_least_one_skill_file_found() {
    let skills = collect_all_skill_files();
    assert!(
        !skills.is_empty(),
        "No SKILL.md files found — test setup broken"
    );
}

#[test]
fn dci_lines_no_variable_expansion() {
    let skills = collect_all_skill_files();
    let mut violations = Vec::new();

    for path in &skills {
        let content = fs::read_to_string(path).unwrap();
        for (line_num, line) in extract_dci_lines(&content) {
            if line.contains("${") {
                violations.push(format!("{}:{}: {}", path.display(), line_num, line));
            }
        }
    }

    assert!(
        violations.is_empty(),
        "DCI lines must not use ${{}} variable expansion \
         (breaks Claude Code permission checks):\n{}",
        violations.join("\n")
    );
}

#[test]
fn dci_lines_no_multiple_operations() {
    let skills = collect_all_skill_files();
    let mut violations = Vec::new();

    for path in &skills {
        let content = fs::read_to_string(path).unwrap();
        for (line_num, line) in extract_dci_lines(&content) {
            if line.contains("||") || line.contains("&&") || line.contains(";") {
                violations.push(format!("{}:{}: {}", path.display(), line_num, line));
            }
        }
    }

    assert!(
        violations.is_empty(),
        "DCI lines must be single commands — no ||, &&, or ; \
         (Claude Code blocks multi-operation commands):\n{}",
        violations.join("\n")
    );
}

#[test]
fn dci_lines_use_dispatch_pattern() {
    let skills = collect_all_skill_files();
    let mut non_conforming = Vec::new();

    for path in &skills {
        let content = fs::read_to_string(path).unwrap();
        for (line_num, line) in extract_dci_lines(&content) {
            if !line.contains("dispatch skill-load") {
                non_conforming.push(format!("{}:{}: {}", path.display(), line_num, line));
            }
        }
    }

    assert!(
        non_conforming.is_empty(),
        "DCI lines should use `dispatch skill-load <module>` pattern:\n{}",
        non_conforming.join("\n")
    );
}

/// Extract lines inside bash code fences from a SKILL.md file.
/// Returns `(line_number, line_content)` pairs.
fn extract_bash_block_lines(content: &str) -> Vec<(usize, &str)> {
    let mut in_bash = false;
    let mut lines = Vec::new();

    for (i, line) in content.lines().enumerate() {
        if line.starts_with("```bash") || line.starts_with("```sh") {
            in_bash = true;
            continue;
        }
        if in_bash && line.starts_with("```") {
            in_bash = false;
            continue;
        }
        if in_bash {
            lines.push((i + 1, line));
        }
    }

    lines
}

/// Guide skills that document hook/script patterns — their bash blocks
/// are examples, not executed by the AI directly.
const GUIDE_SKILLS: &[&str] = &[
    "OpenCodeModule",
    "GeminiModule",
    "CodexModule",
    "CreateSkill",
    "ModuleArchitect",
    "ExampleConventions",
    "BuildHooks",
];

fn is_guide_skill(path: &Path) -> bool {
    path.components().any(|c| {
        GUIDE_SKILLS
            .iter()
            .any(|g| c.as_os_str() == std::ffi::OsStr::new(g))
    })
}

/// Operational skill bash blocks must not reference `CLAUDE_PLUGIN_ROOT`.
/// This variable can't be expanded by Claude Code's permission system and
/// causes silent failures. Use `Modules/<name>` with fallback instead.
#[test]
fn skill_body_no_claude_plugin_root() {
    let skills = collect_all_skill_files();
    let mut violations = Vec::new();

    for path in &skills {
        if is_guide_skill(path) {
            continue;
        }
        let content = fs::read_to_string(path).unwrap();
        for (line_num, line) in extract_bash_block_lines(&content) {
            if line.contains("CLAUDE_PLUGIN_ROOT") {
                violations.push(format!("{}:{}: {}", path.display(), line_num, line));
            }
        }
    }

    assert!(
        violations.is_empty(),
        "Skill bash blocks must not reference CLAUDE_PLUGIN_ROOT \
         (use hardcoded Modules/<name> with fallback):\n{}",
        violations.join("\n")
    );
}

// -- Unit tests for helpers --

#[test]
fn extract_dci_skips_code_fences() {
    let content = "\
## Example

```markdown
!`broken ${VAR} pattern`
```

!`dispatch skill-load forge-test`
";
    let dci = extract_dci_lines(content);
    assert_eq!(dci.len(), 1);
    assert!(dci[0].1.contains("dispatch skill-load"));
}

#[test]
fn extract_dci_handles_no_dci_lines() {
    let content = "# Just a skill\n\nNo DCI here.\n";
    let dci = extract_dci_lines(content);
    assert!(dci.is_empty());
}

#[test]
fn extract_dci_handles_multiple_lines() {
    let content = "!`first`\n!`second`\n";
    let dci = extract_dci_lines(content);
    assert_eq!(dci.len(), 2);
    assert_eq!(dci[0].0, 1);
    assert_eq!(dci[1].0, 2);
}

#[test]
fn extract_bash_blocks_basic() {
    let content = "\
# Step 1

```bash
echo hello
MODULE=\"Modules/forge-test\"
```

Regular text.

```python
print('not bash')
```
";
    let lines = extract_bash_block_lines(content);
    assert_eq!(lines.len(), 2);
    assert!(lines[0].1.contains("echo hello"));
    assert!(lines[1].1.contains("MODULE="));
}

#[test]
fn extract_bash_blocks_skips_non_bash() {
    let content = "\
```rust
let x = \"${not_bash}\";
```
```markdown
!`also not bash`
```
";
    let lines = extract_bash_block_lines(content);
    assert!(lines.is_empty());
}

#[test]
fn guide_skill_detection() {
    assert!(is_guide_skill(Path::new(
        "Core/skills/OpenCodeModule/SKILL.md"
    )));
    assert!(is_guide_skill(Path::new(
        "Modules/forge-module/skills/ExampleConventions/SKILL.md"
    )));
    assert!(!is_guide_skill(Path::new(
        "Modules/forge-reflect/skills/SessionReflect/SKILL.md"
    )));
    assert!(!is_guide_skill(Path::new(
        "Modules/forge-journals/skills/Log/SKILL.md"
    )));
}

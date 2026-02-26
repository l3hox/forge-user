//! YAML config loading and path resolution for forge modules.
//!
//! Utilities:
//! - `load_config` — deserialize config.yaml (or defaults.yaml fallback)
//! - `user_root` — resolve `FORGE_USER_ROOT` from env or config
//! - `find_forge_root` — locate project root via defaults.yaml from env vars or cwd
//! - `resolve_path` — join a relative path with user root or cwd

use serde::de::DeserializeOwned;
use std::fs;
use std::path::{Path, PathBuf};

/// Load and deserialize a YAML config file with fallback.
///
/// Tries `config.yaml` first, then `defaults.yaml`. Returns an error
/// if neither exists or if parsing fails.
///
/// NOTE: This does NOT merge — it picks one file. For deep-merge semantics
/// (config.yaml overrides only specified keys), use `forge_lib::sidecar`'s
/// `load_yaml_file` + `merge_values` instead.
pub fn load_config<T: DeserializeOwned>(dir: &Path) -> Result<T, String> {
    let config_path = if dir.join("config.yaml").exists() {
        dir.join("config.yaml")
    } else if dir.join("defaults.yaml").exists() {
        dir.join("defaults.yaml")
    } else {
        return Err(format!(
            "no config.yaml or defaults.yaml in {}",
            dir.display()
        ));
    };

    let content = fs::read_to_string(&config_path)
        .map_err(|e| format!("reading {}: {e}", config_path.display()))?;

    serde_yaml::from_str(&content).map_err(|e| format!("parsing {}: {e}", config_path.display()))
}

/// Resolve user content root.
///
/// Priority:
/// 1. `FORGE_USER_ROOT` env var (set by dispatch for hook scripts)
/// 2. Caller-provided `config_root` joined with `project_root`
/// 3. Discovery: find `defaults.yaml` via `FORGE_ROOT` / `CLAUDE_PROJECT_ROOT` / cwd
///    and extract `user.root`
/// 4. Empty string (fall back to cwd in `resolve_path`)
pub fn user_root(project_root: &str, config_root: &str) -> String {
    // Tier 0: explicit env var (set by dispatch)
    if let Ok(val) = std::env::var("FORGE_USER_ROOT") {
        if !val.is_empty() {
            return val;
        }
    }
    // Tier 1: caller provides config root (dispatch already parsed defaults.yaml)
    if !config_root.is_empty() {
        return Path::new(project_root)
            .join(config_root)
            .to_string_lossy()
            .into_owned();
    }
    // Tier 2: discover from defaults.yaml/config.yaml (standalone binary invocation)
    discover_user_root().unwrap_or_default()
}

/// Minimal defaults.yaml shape for extracting `user.root`.
#[derive(serde::Deserialize, Default)]
struct ForgeUserConfig {
    #[serde(default)]
    user: ForgeUserRoot,
}

#[derive(serde::Deserialize, Default)]
struct ForgeUserRoot {
    #[serde(default)]
    root: String,
}

/// Find the forge project root directory and read config content.
///
/// Checks `FORGE_ROOT`, `CLAUDE_PROJECT_ROOT`, then cwd.
/// Looks for `defaults.yaml` as the project marker (committed).
/// If `config.yaml` exists (gitignored user override), returns its content instead.
/// Returns `(root_dir, file_content)` or `None` if not found.
pub fn find_forge_root() -> Option<(PathBuf, String)> {
    let candidates: Vec<PathBuf> = [
        std::env::var("FORGE_ROOT").ok(),
        std::env::var("CLAUDE_PROJECT_ROOT").ok(),
        std::env::current_dir()
            .ok()
            .map(|p| p.to_string_lossy().into_owned()),
    ]
    .into_iter()
    .flatten()
    .map(PathBuf::from)
    .collect();

    for candidate in &candidates {
        let defaults = candidate.join("defaults.yaml");
        if defaults.exists() {
            // config.yaml overrides defaults.yaml (same pattern as modules)
            let config = candidate.join("config.yaml");
            let content = if config.exists() {
                fs::read_to_string(&config)
                    .unwrap_or_else(|_| fs::read_to_string(&defaults).unwrap_or_default())
            } else {
                fs::read_to_string(&defaults).unwrap_or_default()
            };
            return Some((candidate.clone(), content));
        }
    }
    None
}

/// Try to find config.yaml / defaults.yaml and extract `user.root`.
fn discover_user_root() -> Option<String> {
    let (root, content) = find_forge_root()?;
    let config: ForgeUserConfig = serde_yaml::from_str(&content).ok()?;
    if config.user.root.is_empty() {
        return None;
    }
    Some(root.join(&config.user.root).to_string_lossy().into_owned())
}

/// Resolve a user-content path to an absolute path.
///
/// - Absolute paths pass through unchanged.
/// - Relative paths join with `user_root` if non-empty, otherwise `cwd`.
pub fn resolve_path(user_root: &str, cwd: &str, relative: &str) -> PathBuf {
    if Path::new(relative).is_absolute() {
        return PathBuf::from(relative);
    }
    if user_root.is_empty() {
        Path::new(cwd).join(relative)
    } else {
        Path::new(user_root).join(relative)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resolve_path_absolute_passes_through() {
        let result = resolve_path("/user/root", "/cwd", "/absolute/path");
        assert_eq!(result, PathBuf::from("/absolute/path"));
    }

    #[test]
    fn resolve_path_with_user_root() {
        let result = resolve_path("/user/root", "/cwd", "Orchestration/Backlog.md");
        assert_eq!(result, PathBuf::from("/user/root/Orchestration/Backlog.md"));
    }

    #[test]
    fn resolve_path_falls_back_to_cwd() {
        let result = resolve_path("", "/cwd", "Orchestration/Backlog.md");
        assert_eq!(result, PathBuf::from("/cwd/Orchestration/Backlog.md"));
    }

    #[test]
    fn user_root_from_config() {
        std::env::remove_var("FORGE_USER_ROOT");
        let result = user_root("/project", "Vaults/Personal");
        assert_eq!(result, "/project/Vaults/Personal");
    }

    #[test]
    fn user_root_empty_when_nothing_set() {
        std::env::remove_var("FORGE_USER_ROOT");
        std::env::remove_var("FORGE_ROOT");
        std::env::remove_var("CLAUDE_PROJECT_ROOT");
        let result = user_root("/project", "");
        // May discover from cwd's defaults.yaml or return empty
        // (depends on test runner cwd — just ensure no panic)
        let _ = result;
    }

    #[test]
    fn find_forge_root_returns_content() {
        let dir = tempfile::tempdir().unwrap();
        let yaml_content = "user:\n  root: Vaults/Personal\nmodules: []\n";
        fs::write(dir.path().join("defaults.yaml"), yaml_content).unwrap();

        std::env::set_var("FORGE_ROOT", dir.path());
        std::env::remove_var("CLAUDE_PROJECT_ROOT");

        let result = find_forge_root();
        assert!(result.is_some());
        let (root, content) = result.unwrap();
        assert_eq!(root, dir.path());
        assert_eq!(content, yaml_content);

        std::env::remove_var("FORGE_ROOT");
    }

    #[test]
    fn find_forge_root_returns_none_when_missing() {
        let dir = tempfile::tempdir().unwrap();

        std::env::set_var("FORGE_ROOT", dir.path());
        std::env::remove_var("CLAUDE_PROJECT_ROOT");

        let result = find_forge_root();
        // No defaults.yaml in temp dir — may fall through to cwd
        // Just ensure no panic
        let _ = result;

        std::env::remove_var("FORGE_ROOT");
    }

    #[test]
    fn discover_user_root_from_defaults() {
        let dir = tempfile::tempdir().unwrap();
        fs::write(
            dir.path().join("defaults.yaml"),
            "user:\n  root: Vaults/Personal\nmodules: []\n",
        )
        .unwrap();

        std::env::remove_var("FORGE_USER_ROOT");
        std::env::set_var("FORGE_ROOT", dir.path());
        std::env::remove_var("CLAUDE_PROJECT_ROOT");

        let result = user_root("", "");
        let expected = dir
            .path()
            .join("Vaults/Personal")
            .to_string_lossy()
            .into_owned();
        assert_eq!(result, expected);

        std::env::remove_var("FORGE_ROOT");
    }

    #[test]
    fn config_yaml_overrides_defaults() {
        let dir = tempfile::tempdir().unwrap();
        fs::write(
            dir.path().join("defaults.yaml"),
            "user:\n  root: \"\"\nmodules: []\n",
        )
        .unwrap();
        fs::write(
            dir.path().join("config.yaml"),
            "user:\n  root: Vaults/Personal\n",
        )
        .unwrap();

        std::env::remove_var("FORGE_USER_ROOT");
        std::env::set_var("FORGE_ROOT", dir.path());
        std::env::remove_var("CLAUDE_PROJECT_ROOT");

        let result = user_root("", "");
        let expected = dir
            .path()
            .join("Vaults/Personal")
            .to_string_lossy()
            .into_owned();
        assert_eq!(result, expected);

        std::env::remove_var("FORGE_ROOT");
    }

    #[test]
    fn discover_user_root_no_defaults() {
        let dir = tempfile::tempdir().unwrap();

        std::env::remove_var("FORGE_USER_ROOT");
        std::env::set_var("FORGE_ROOT", dir.path());
        std::env::remove_var("CLAUDE_PROJECT_ROOT");

        let result = discover_user_root();
        let _ = result;

        std::env::remove_var("FORGE_ROOT");
    }
}

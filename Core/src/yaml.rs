//! YAML config loading and path resolution for forge modules.
//!
//! Three utilities:
//! - `load_config` — deserialize config.yaml (or defaults.yaml fallback)
//! - `user_root` — resolve `FORGE_USER_ROOT` from env or config
//! - `resolve_path` — join a relative path with user root or cwd

use serde::de::DeserializeOwned;
use std::fs;
use std::path::{Path, PathBuf};

/// Load and deserialize a YAML config file with fallback.
///
/// Tries `config.yaml` first, then `defaults.yaml`. Returns an error
/// if neither exists or if parsing fails.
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
/// Priority: `FORGE_USER_ROOT` env var > `config_root` field > empty string.
/// When using `config_root`, joins it with `project_root` to form an absolute path.
pub fn user_root(project_root: &str, config_root: &str) -> String {
    if let Ok(val) = std::env::var("FORGE_USER_ROOT") {
        if !val.is_empty() {
            return val;
        }
    }
    if !config_root.is_empty() {
        return Path::new(project_root)
            .join(config_root)
            .to_string_lossy()
            .into_owned();
    }
    String::new()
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
        let result = user_root("/project", "");
        assert_eq!(result, "");
    }
}

//! Project-level shared configuration from `defaults.yaml` / `config.yaml`.
//!
//! Provides vault topology values (content paths, tool paths) that multiple
//! modules need. Module-specific behavior config stays in module `defaults.yaml`.

use serde::Deserialize;

/// Project-wide shared configuration from `defaults.yaml`'s `shared:` section.
#[derive(Debug, Clone, Deserialize)]
#[serde(default)]
pub struct ProjectConfig {
    pub commands: SharedCommands,
    pub journal: SharedJournal,
    pub backlog: String,
    pub memory: SharedMemory,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(default)]
pub struct SharedCommands {
    pub safe_read: String,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(default)]
pub struct SharedJournal {
    pub daily: String,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(default)]
pub struct SharedMemory {
    pub imperatives: String,
    pub insights: String,
    pub ideas: String,
}

impl Default for ProjectConfig {
    fn default() -> Self {
        Self {
            commands: SharedCommands::default(),
            journal: SharedJournal::default(),
            backlog: "Orchestration/Backlog.md".to_string(),
            memory: SharedMemory::default(),
        }
    }
}

impl Default for SharedCommands {
    fn default() -> Self {
        Self {
            safe_read: "Modules/forge-tlp/bin/safe-read".to_string(),
        }
    }
}

impl Default for SharedJournal {
    fn default() -> Self {
        Self {
            daily: "Resources/Journals/Daily/YYYY/MM/YYYY-MM-DD.md".to_string(),
        }
    }
}

impl Default for SharedMemory {
    fn default() -> Self {
        Self {
            imperatives: "Orchestration/Memory/Imperatives".to_string(),
            insights: "Orchestration/Memory/Insights".to_string(),
            ideas: "Orchestration/Memory/Ideas".to_string(),
        }
    }
}

/// Internal: full defaults.yaml / config.yaml shape for shared config extraction.
#[derive(Deserialize, Default)]
struct ForgeYaml {
    #[serde(default)]
    shared: ProjectConfig,
}

impl ProjectConfig {
    /// Load from `defaults.yaml` / `config.yaml` discovered via env vars or cwd.
    /// Returns compiled defaults if neither file is found or has no `shared:` key.
    pub fn load() -> Self {
        let Some((_, content)) = crate::yaml::find_forge_root() else {
            return Self::default();
        };
        let forge: ForgeYaml = serde_yaml::from_str(&content).unwrap_or_default();
        forge.shared
    }
}

/// Replace `target` with `project_value` if `target` still equals its compiled default.
/// Used by module `Config::load()` to overlay shared values onto unset fields.
pub fn apply_if_default(target: &mut String, compiled_default: &str, project_value: &str) {
    if *target == compiled_default && !project_value.is_empty() {
        *target = project_value.to_string();
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    #[test]
    fn defaults_match_expected_values() {
        let config = ProjectConfig::default();
        assert_eq!(config.backlog, "Orchestration/Backlog.md");
        assert_eq!(config.commands.safe_read, "Modules/forge-tlp/bin/safe-read");
        assert_eq!(
            config.journal.daily,
            "Resources/Journals/Daily/YYYY/MM/YYYY-MM-DD.md"
        );
        assert_eq!(
            config.memory.imperatives,
            "Orchestration/Memory/Imperatives"
        );
        assert_eq!(config.memory.insights, "Orchestration/Memory/Insights");
        assert_eq!(config.memory.ideas, "Orchestration/Memory/Ideas");
    }

    #[test]
    fn load_from_forge_yaml_with_shared() {
        let dir = tempfile::tempdir().unwrap();
        fs::write(
            dir.path().join("defaults.yaml"),
            concat!(
                "user:\n  root: Vaults/Personal\n",
                "shared:\n",
                "  commands:\n    safe_read: custom/safe-read\n",
                "  backlog: Custom/Backlog.md\n",
                "  journal:\n    daily: Custom/Daily/YYYY-MM-DD.md\n",
                "  memory:\n",
                "    imperatives: Custom/Imperatives\n",
                "    insights: Custom/Insights\n",
                "    ideas: Custom/Ideas\n",
                "modules: []\n",
            ),
        )
        .unwrap();

        std::env::set_var("FORGE_ROOT", dir.path());

        let config = ProjectConfig::load();
        assert_eq!(config.commands.safe_read, "custom/safe-read");
        assert_eq!(config.backlog, "Custom/Backlog.md");
        assert_eq!(config.journal.daily, "Custom/Daily/YYYY-MM-DD.md");
        assert_eq!(config.memory.imperatives, "Custom/Imperatives");
        assert_eq!(config.memory.insights, "Custom/Insights");
        assert_eq!(config.memory.ideas, "Custom/Ideas");

        std::env::remove_var("FORGE_ROOT");
    }

    #[test]
    fn load_without_shared_section_returns_defaults() {
        let dir = tempfile::tempdir().unwrap();
        fs::write(
            dir.path().join("defaults.yaml"),
            "user:\n  root: Vaults/Personal\nmodules: []\n",
        )
        .unwrap();

        std::env::set_var("FORGE_ROOT", dir.path());

        let config = ProjectConfig::load();
        assert_eq!(config.backlog, "Orchestration/Backlog.md");
        assert_eq!(config.commands.safe_read, "Modules/forge-tlp/bin/safe-read");

        std::env::remove_var("FORGE_ROOT");
    }

    #[test]
    fn partial_shared_fills_defaults() {
        let dir = tempfile::tempdir().unwrap();
        fs::write(
            dir.path().join("defaults.yaml"),
            "shared:\n  backlog: Custom/Backlog.md\nmodules: []\n",
        )
        .unwrap();

        std::env::set_var("FORGE_ROOT", dir.path());

        let config = ProjectConfig::load();
        assert_eq!(config.backlog, "Custom/Backlog.md");
        // Others should be defaults
        assert_eq!(config.commands.safe_read, "Modules/forge-tlp/bin/safe-read");
        assert_eq!(config.memory.ideas, "Orchestration/Memory/Ideas");

        std::env::remove_var("FORGE_ROOT");
    }

    #[test]
    fn apply_if_default_overwrites_default() {
        let mut target = "Orchestration/Backlog.md".to_string();
        apply_if_default(&mut target, "Orchestration/Backlog.md", "Custom/Backlog.md");
        assert_eq!(target, "Custom/Backlog.md");
    }

    #[test]
    fn apply_if_default_preserves_override() {
        let mut target = "My/Override.md".to_string();
        apply_if_default(&mut target, "Orchestration/Backlog.md", "Custom/Backlog.md");
        assert_eq!(target, "My/Override.md");
    }

    #[test]
    fn apply_if_default_ignores_empty_project_value() {
        let mut target = "Orchestration/Backlog.md".to_string();
        apply_if_default(&mut target, "Orchestration/Backlog.md", "");
        assert_eq!(target, "Orchestration/Backlog.md");
    }
}

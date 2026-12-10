# dotfiles

Personal machine setup and dotfiles, managed with [mise](https://mise.jdx.dev) (`mise bootstrap` + `[dotfiles]`), with secrets and SSH keys served by [1Password](https://1password.com).

[![CI](https://github.com/gperdomor/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/gperdomor/dotfiles/actions/workflows/ci.yml)
[![1Password](https://img.shields.io/badge/1Password-CLI%20Integration-0099cc?logo=1password)](https://1password.com/downloads/command-line/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

## Quick start

On a fresh macOS (or Linux) machine:

```bash
curl -fsSL https://raw.githubusercontent.com/gperdomor/dotfiles/main/install.sh | bash
```

The script is interactive and safe to re-run. It:

1. Installs build prerequisites (Linux only: apt, dnf or pacman).
2. Installs [Homebrew](https://brew.sh), which also installs the Xcode Command Line Tools on macOS.
3. Asks you to sign in to the Mac App Store (macOS only), so `mas` apps can install.
4. Installs the 1Password app and CLI, then waits until you enable **Settings → Developer → Integrate with 1Password CLI** and **Use the SSH Agent**. On macOS, also enable **Data shared by 1Password Browser Helper and affiliated apps** for your terminal app in **System Settings → Privacy & Security → Files and Folders**. Templates read keys with `op read`, so this must work before bootstrap.
5. Installs mise with the official installer.
6. Runs `mise bootstrap`, which clones this repo to `~/.dotfiles`, links `~/.config/mise` to `~/.dotfiles/config/mise`, asks for the [variables](#variables) and applies everything.

## What bootstrap applies

All of it is declared in [config/mise/](config/mise/):

| Part | Where | What |
| --- | --- | --- |
| Tools | `config.toml` `[tools]` | `gh`, `go`, `node` (and global npm CLIs installed after Node) |
| Packages | `config.toml`, `config.macos.toml` `[bootstrap.packages]` | Homebrew formulae everywhere; casks, fonts and Mac App Store apps on macOS only |
| Command Line Tools | `config.macos.toml` `[bootstrap.macos]` | Xcode CLT without the GUI dialog |
| Repositories | `config.toml` `[bootstrap.repos]` | Personal repos cloned under `repos_dir` |
| SSH | `config.toml` `[bootstrap.ssh]` | Host entries for GitHub/GitLab using the 1Password SSH agent |
| Shell activation | `config.toml` `[bootstrap.mise_shell_activate]` | `mise activate` blocks in the zsh files |
| Dotfiles | `config.toml` `[dotfiles]` | See below |

`config.macos.toml` is loaded only on macOS because [miserc.toml](config/mise/miserc.toml) sets `auto_env = true`.

### Dotfiles

| Target | Source | Mode |
| --- | --- | --- |
| `~/.zshenv`, `~/.zprofile` | [home/](home/) `*.tera` | template |
| `~/.zshrc` | [home/zshrc](home/zshrc) | symlink |
| `~/.npmrc` | [home/npmrc.tera](home/npmrc.tera) | template |
| `~/.config/git/config` | [config/git/config.tera](config/git/config.tera) | template |
| `~/.config/git/ignore` | [config/git/ignore](config/git/ignore) | symlink |
| `~/.config/ghostty/config.ghostty` | [config/ghostty/](config/ghostty/) | symlink |
| `~/.config/starship/config.toml` | [config/starship/](config/starship/) | symlink |
| `~/.allowed_signers`, `~/.ssh/{github,gitlab}.pub` | [config/ssh/](config/ssh/) `*.tera` | template (keys read from 1Password) |
| `~/.config/1Password/ssh/agent.toml` | inline block | adds the `Engineering` vault to the SSH agent |

Symlinked files can be edited in place; changes land in the repo. Templates must be edited in the repo and re-rendered with `mise dot apply`.

### Git highlights

- Commits signed with an SSH key through 1Password (`op-ssh-sign`), verified against `~/.allowed_signers`.
- `delta` as pager, `zdiff3` conflicts, `histogram` diffs, rebase on pull, `rerere`, auto-setup of remotes.
- `https://github.com/` and `https://gitlab.com/` rewritten to SSH.

## Variables

Prompted once by `--prompt-vars` and saved in mise's state directory, not in the repo:

| Variable | Default | Used by |
| --- | --- | --- |
| `name` | (required) | git, npm |
| `email` | (required) | git, npm |
| `github_profile` | `https://github.com/gperdomor` | npm `init-author-url` |
| `repos_dir` | `~/Developer` | `[bootstrap.repos]` |

## 1Password items

Templates expect these items in a vault named `Engineering`:

| Item | Fields |
| --- | --- |
| `Commit Signing Key` | `public_key`, `title` |
| `GitHub SSH Key` | `public_key` |
| `GitLab SSH Key` | `public_key` |
| `GitHub` | `username` |
| `GitLab` | `username` |

Only public keys and usernames are read; private keys never leave 1Password.

## Day-to-day

```bash
mise bootstrap status          # state of every bootstrap part
mise bootstrap plan            # what applying would change
mise bootstrap --update        # pull this repo, refresh packages, apply
mise dot diff                  # what `mise dot apply` would change
mise dot apply                 # re-render templates and fix links
mise bootstrap packages use brew:<name>   # add and install a package
```

Rendering templates runs `op read`, so keep 1Password unlocked.

## Layout

```
.
├── .github/                # CI (shellcheck, tombi) and Dependabot
├── config/
│   ├── mise/               # linked to ~/.config/mise
│   │   ├── config.toml         # tools, packages, repos, ssh, dotfiles, vars
│   │   ├── config.macos.toml   # macOS-only packages and settings
│   │   └── miserc.toml         # enables platform config files
│   ├── git/                # git config template and global ignore
│   ├── ssh/                # public key and allowed signers templates
│   ├── ghostty/            # terminal config
│   └── starship/           # prompt config
├── home/                   # zsh and npm files for $HOME
└── install.sh              # bootstrap script for a fresh machine
```

## Platform support

macOS is the primary target. Linux runs the installer and the cross-platform parts (tools, formulae, git, shell); casks, fonts and App Store apps are skipped. The 1Password app may need a manual install on Linux.

## License

This project is released under the **[MIT License](LICENSE)**.

---

<div align="center">

**⭐ If this helped you, consider giving it a star!**

Made with ❤️ by [Gustavo Perdomo](https://github.com/gperdomor)

</div>

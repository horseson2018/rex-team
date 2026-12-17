<div align="center">

<img src="./assets/logo.png" alt="Rex-Team Logo" width="112" />

<h1>rex-team</h1>

<p>
  <strong>
    Orchestrate a lively, multi-agent engineering team inside a single <a href="https://www.superlogical.com/rex">Rex</a> tab — with zero-intrusion Rex-native communication, balanced 2×2 / 3×3 pane grids, dynamic recruiting &amp; firing, and dev-server lifecycle management.
  </strong>
</p>

<p>
  <img src="https://img.shields.io/badge/Rex-CLI%20%2B%20OSC%207501-8B5CF6?style=flat-square" alt="Rex CLI + OSC 7501" />
  <img src="https://img.shields.io/badge/Shell%20%2B%20Python3-Zero%20Deps-3776AB?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Agent%20Skill-npx%20skills-16A34A?style=flat-square" alt="Agent Skill" />
</p>

<p>
  <strong>English</strong> · <a href="./README.zh-CN.md">简体中文</a>
</p>

</div>

---

## Overview

With a single sentence inside any Rex terminal pane, your AI coding agent becomes the **Team Manager**, checks your Rex environment and locally installed coding CLIs (`agy`, `claude`, `codex`, `gemini`, `opencode`, `aider`, etc.), proposes a themed engineering roster, and spawns all workers into a clean grid **inside the same Rex tab**.

All team communication runs **100% natively on Rex** — without hijacking the Manager pane's input box while you are typing.

## Key Features

- **One-Sentence Team Assembly**: Reads `rex __internal skill`, verifies `$REX_BLOCK`, discovers installed CLI agents, and confirms the initial roster (`designer`, `researcher`, `developer`, `tester` — `0–2` each, default `1` each).
- **Autonomous CLI, Model & Effort Assignment**: The Manager selects the CLI tool, model, and reasoning effort per role and launches workers in auto-approve mode for uninterrupted collaboration.
- **Zero-Intrusion Dual-Channel Rex Communication**:
  - **Manager → Worker / Worker ↔ Worker** ([`rex-msg.sh`](./scripts/rex-msg.sh)): Single-line normalized `rex send` + `rex send-key enter` with a **per-target lock** (prevents interleaved messages) and a **hard guard** blocking workers from typing into `$REX_TEAM_MANAGER_BLOCK`.
  - **Worker → Manager** ([`rex-report.sh`](./scripts/rex-report.sh) + [`rex-wait.sh`](./scripts/rex-wait.sh)): Uses Rex's native **OSC 7501 Program Status Protocol** (`id=rex-team`) and `rex events` so workers report status (`done`, `working`, `blocked`, `error`) without ever touching the Manager's input box.
- **Balanced 2×2 / 3×2 / 3×3 Grid Layout**: Automatically builds near-square grids (avoiding skinny `1×4` / `4×1` strips) and preserves grid balance during dynamic recruitment.
- **15+ Diverse Dev-Flavored Team Themes**: Supports vivid, clearly engineering-focused personas — including medieval code crusaders, construction crew, ER code-rescue squad, MMO raid party, military unit, Michelin kitchen, film crew, starship crew, pirate crew, xianxia sect, detective agency, F1 racing crew, fire-rescue squad, secret-agent bureau, and rock band — renaming the Rex tab, Manager leadership pane, worker panes, and `[TeamName]-<role>` agent sessions consistently.
- **Dynamic Recruiting & Firing**: Add or dismiss workers mid-task with automatic onboarding and roster broadcasts.
- **Dev Server Discovery, Restart & Takeover**: Autonomously locates and safely restarts the project's dev server within the same Rex tab or session, or asks the user before taking over an externally managed dev server.

## Installation

### Via `skills` CLI (Recommended)

```bash
npx skills add horseson2018/rex-team
```

### Manual Clone

```bash
git clone https://github.com/horseson2018/rex-team.git ~/.agents/skills/rex-team
```

> **Requirements**: `rex` CLI (with OSC 7501 `program_status` & `rex events` support), `jq`, `bash`, and Python 3 (stdlib only).

## Usage

Inside an AI agent running in a Rex terminal pane, simply say:

- `"Start rex-team"` / `"用 rex-team 组建一个研发团队"`
- `"Use rex-team to assemble a raid party / construction crew / ER squad"` / `"用 rex-team 拉一支打本团 / 施工队 / 代码急诊团"`

The Manager will inspect your environment, propose a team name, theme, and roster (defaulting to 1 `designer`, 1 `researcher`, 1 `developer`, 1 `tester`), and wait for your quick confirmation (`"OK"` / `"默认"`).

## Scripts

| Script | Direction | Purpose |
| --- | --- | --- |
| [`scripts/rex-msg.sh`](./scripts/rex-msg.sh) | Manager → Worker / Peer ↔ Peer | Serialized (per-pane locked) single-line `rex send` + `enter` with self-send and Manager-pane protection. |
| [`scripts/rex-report.sh`](./scripts/rex-report.sh) | Worker → Manager | Zero-intrusion status & report delivery via Rex native OSC 7501 (`id=rex-team`). |
| [`scripts/rex-wait.sh`](./scripts/rex-wait.sh) | Manager (receiver) | Background listener (`rex events`) and instant `--snapshot` roll-call for worker reports. |

<div align="center">

<img src="./assets/logo.png" alt="Rex-Team Logo" width="112" />

<h1>rex-team</h1>

<p>
  <strong>
    在同一个 <a href="https://www.superlogical.com/rex">Rex</a> Tab 内拉起一支百变主题的多 Agent 研发协作天团 —— 基于 Rex 原生零打扰双通道通讯、2×2 / 3×3 类正方形网格排布、动态招人与裁员，以及开发环境巡检与重启托管。
  </strong>
</p>

<p>
  <img src="https://img.shields.io/badge/Rex-CLI%20%2B%20OSC%207501-8B5CF6?style=flat-square" alt="Rex CLI + OSC 7501" />
  <img src="https://img.shields.io/badge/Shell%20%2B%20Python3-Zero%20Deps-3776AB?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Agent%20Skill-npx%20skills-16A34A?style=flat-square" alt="Agent Skill" />
</p>

<p>
  <a href="./README.md">English</a> · <strong>简体中文</strong>
</p>

</div>

---

## 简介

在任意 Rex 终端窗格的 AI Agent 中只需一句话，当前 Agent 就会化身 **团队老大（Manager）**：自动读取 Rex 使用说明、核验自身处于 Rex 环境、扫描本机已安装的常用 CLI Agent（`agy`、`claude`、`codex`、`gemini`、`opencode`、`aider` 等），向你确认招募编制后，在**同一个 Rex Tab** 内铺开网格并拉起全体成员待命。

全队交流**完全走 Rex 原生能力**，并且绝不会在你往 Manager 输入框打字时把草稿冲掉或提前提交。

## 核心特性

- **一句话自动组队**：自动执行 `rex __internal skill`、校验 `$REX_BLOCK`、探测本机可用 Agent，开局默认推荐 `designer`、`researcher`、`developer`、`tester` 各 `1` 人（每个岗位支持 `0–2` 人）。
- **自主配装与免确认协作**：Manager 自主为每个岗位决定所用 CLI、模型与思考强度，并以自动审批/免确认模式启动成员减少卡壳。
- **零打扰防撞车纯 Rex 双通道通讯**：
  - **Manager → 员工 / 员工 ↔ 员工**（[`rex-msg.sh`](./scripts/rex-msg.sh)）：单行清洗 + `rex send` + `enter`，内置**每窗格排队锁**防止并发发消息乱码，并**硬拦截**员工误向 Manager 窗格敲字。
  - **员工 → Manager**（[`rex-report.sh`](./scripts/rex-report.sh) + [`rex-wait.sh`](./scripts/rex-wait.sh)）：走 Rex 原生 **OSC 7501 Program Status 协议**（`id=rex-team`）与 `rex events`，员工汇报 `done` / `working` / `blocked` / `error` 时**完全不碰 Manager 输入框**。
- **2×2 / 3×2 / 3×3 类正方形窗格布局**：彻底告别 `1×4` / `4×1` 细长条，默认 4 名员工自动排成「左侧 Manager 主控 + 右侧标准 2×2」，8 名员工排成「标准 3×3」，动态扩编自动维持网格比例。
- **15+ 百变研发主题与统一挂牌**：内置中世纪代码十字军、施工队、代码急诊团、研发打本团、特种研发编队、架构后厨、交付剧组、星际研发舰队、代码海盗团、赛博修仙宗门、贝克街侦探社、F1 极速车队、生产消防队、特工局、摇滚巡演团等 15 种画风（并支持即兴原创）；自动重命名当前 Tab（团队名）、Manager 领导 Pane、员工 Pane 标签以及 `[团队名]-<role>` Agent 会话名，名字兼顾幽默有梗与研发辨识度。
- **动态招募与开除**：任务过程中随时加人（自动入职引导 + 广播新花名册）或撤岗关窗。
- **开发环境巡检、重启与接管**：改动需重启开发服务时，Manager 自主在同 Tab → 同 Rex Session 内搜寻并安全重启；找不到时绝不盲杀外部进程，而是主动询问用户是否手动停止外部服务并交由团队统一接管。

## 安装

### 通过 `skills` CLI（推荐）

```bash
npx skills add horseson2018/rex-team
```

### 手动克隆

```bash
git clone https://github.com/horseson2018/rex-team.git ~/.agents/skills/rex-team
```

> **依赖**：已安装 `rex` CLI（支持 OSC 7501 `program_status` 与 `rex events`）、`jq`、`bash` 及 Python 3（仅标准库）。

## 使用方式

在 Rex 终端内的 Agent 对话中直接说一句即可触发：

- `用 rex-team 组建一个研发团队`
- `启动 rex-team，拉一支打本团 / 施工队 / 代码急诊团`

Manager 会先汇报探测到的可用 Agent、拟定画风与团队名及推荐编制，回复 `默认` / `OK` 即可一键集结。

## 内置脚本一览

| 脚本 | 方向 | 作用 |
| --- | --- | --- |
| [`scripts/rex-msg.sh`](./scripts/rex-msg.sh) | Manager → 员工 / 队友互聊 | 带每窗格排队锁、单行清洗、自发与 Manager 窗格硬保护的 `rex send` + `enter` 封装。 |
| [`scripts/rex-report.sh`](./scripts/rex-report.sh) | 员工 → Manager | 基于 Rex 原生 OSC 7501（`id=rex-team`）的零打扰汇报，绝不触碰 Manager 输入框。 |
| [`scripts/rex-wait.sh`](./scripts/rex-wait.sh) | Manager 收报 | 基于 `rex events` 的后台静默监听，以及 `--snapshot` 一键点名查看全队最新战报。 |

# firstgame（Orbital Line / 轨道防线）— 项目上下文

> **给后续大模型 / 新协作者**：本文档与 `README.md`、`.cursor/rules/` 一起，构成项目的「设计记忆」。改代码前请先读本文 + README 对应章节。

---

## 1. 项目身份

| 项 | 值 |
|---|---|
| 仓库名 | `firstgame` |
| 游戏名（英） | Orbital Line |
| 游戏名（中） | 轨道防线 |
| 类型 | Godot 4.7 竖屏塔防 + Roguelike 元进度 |
| 引擎 | Godot **4.7.x**（开发用 4.7.1） |
| 设计分辨率 | **640×1136**（竖屏） |
| 主场景 | `res://scenes/main_menu.tscn` |
| Bundle ID（iOS） | `com.zjw.orbitalline` |
| 存档路径 | `user://orbital_line_save.json` |

**一句话**：玩家在 8×10 格网格上建塔，抵御沿正交路径前进的敌人波次；过关得合金点科技树，三星得建筑碎片换星骸塔。

---

## 2. 目录结构

```
firstgame/
├── project.godot          # 引擎配置、Autoload、stretch=expand
├── README.md              # 玩法/数值/工具链（权威参考）
├── PROJECT_CONTEXT.md     # 本文件：架构与设计约束
├── .cursor/rules/         # Cursor 永久规则（战斗 UI 勿动、UI 用贴图）
├── .cursor/skills/        # UI/UX 与 Godot Control 技能文档
├── scenes/                # 场景树（菜单、选关、战斗）
├── scripts/               # GDScript（battle / ui / combat / visual / autoload）
├── data/                  # JSON 数据（关卡、数值、文案）
├── assets/                # PNG 贴图、字体、VFX、UI 九宫格
├── addons/                # combat_balance_sync 编辑器插件
├── tools/                 # Python/GDScript 工具（关卡生成、导出、模拟）
├── export_presets.cfg     # Godot iOS 导出预设（含 Team ID，非 Xcode 工程）
└── ios_export/            # 【不上传 Git】Xcode 导出产物，见 .gitignore
```

---

## 3. 场景与流程

```
主菜单 (main_menu.tscn)
  ├─ 开始 → 选章 (chapter_select.tscn)
  │           └─ 选关 (level_select.tscn)
  │                 └─ 战斗 (battle.tscn)
  ├─ 科技树 (tech_tree.tscn)
  ├─ 星骸商店 (relic_shop.tscn) — 建筑碎片兑换 ossuary/arcanist/wyrm/lich
  ├─ 图鉴 (codex.tscn)
  └─ 商店 (shop.tscn) — IAP 占位
```

**Autoload 单例**（`project.godot`）：

| 名称 | 脚本 | 职责 |
|------|------|------|
| `FontSetup` | `scripts/autoload/font_setup.gd` | 中文字体（Noto Sans SC） |
| `GameData` | `scripts/autoload/game_data.gd` | 加载全部 JSON，查询关卡/塔/怪 |
| `SaveManager` | `scripts/autoload/save_manager.gd` | 持久化：合金、科技、星级、解锁、碎片 |
| `RunState` | `scripts/autoload/run_state.gd` | 单局战斗状态（能量、船体、已建塔） |

---

## 4. 核心设计约束（必须遵守）

### 4.1 战斗界面勿动

改**选章、选关、主菜单、商店、图鉴**等非战斗 UI 时，**禁止**顺带改战斗布局。

**禁止改动**（除非用户明确要求改战斗 UI）：

- `scripts/battle/**`（尤其 `battle_scene.gd` 的 `_layout_bottom_ui` / `_apply_battle_map_shift`）
- `map_layout.gd` 的 `GRID_ORIGIN`（固定 `(0, 136)`）
- `map_visuals.gd`、`scenes/battle/**`
- `hud_controller.gd`、`tower_build_card.gd`、`tower_inspect_panel.gd`

战斗场景用 `_canvas_safe_insets()`，**不要**改成调用 `UiChrome.safe_insets()`。

原因：`stretch/aspect=expand` 下，战斗网格上移、HUD 贴顶、建造栏空隙是单独处理的布局，与菜单屏 safe area 逻辑不同。

### 4.2 UI 以贴图为准

- 按钮、面板、边框、HUD 装饰 → `assets/ui/` PNG + `TextureRect` / 九宫格 / `StyleBoxTexture`
- **禁止**用 `_draw()`、`StyleBoxFlat`、`PixelIcons`、纯色 `ColorRect` 充当界面外观
- 脚本只做布局、逻辑、文案；缺图先补 PNG

### 4.3 数值单一数据源

| 文件 | 用途 | 不要用来 |
|------|------|----------|
| `data/combat_balance.json` | 塔/怪战斗数字、关卡 hp_scale/开局能量 | — |
| `data/levels.json` | 路径路点、波次出怪表 | 改 HP（会被 balance 覆盖） |
| `data/towers.json` / `enemies.json` | 中文名、图鉴描述 | 写 HP/造价 |
| `data/tech_tree.json` | 永久科技 | — |
| `data/content_unlock.json` | 塔解锁关、怪首次出现关 | — |
| `data/game_config.json` | 船体、同屏上限、卖塔折扣、配色 | 单关开局能量 |
| `data/chapters.json` | 章节/星球文案与关卡映射 | — |
| `data/ui_strings.json` | UI 文案键值 | — |

改关卡曲线 → 跑 `python3 tools/generate_30_levels.py`（会写 levels、combat_balance.levels、content_unlock，并输出 `tools/level_curve_report.md`）。

---

## 5. 战场布局（MapLayout）

- 网格：**8 列 × 10 行**，每格 **80px**
- 可建塔：行 0–8（第 9 行是出怪口）
- 原点：`GRID_ORIGIN = Vector2(0, 136)` — **不要为迁就别的 UI 修改**
- 基地格：`(3.5, 0.5)`，所有路径汇入
- 路径规则：正交（先横后竖）、不折返、不无效绕圈、三路分带（左 0–1 / 中 3–4 / 右 6–7）
- 建造栏必须低于出怪口：`MapLayout.min_dock_top_y()`

长屏垂直偏移在 `battle_scene._apply_battle_map_shift`，不在 `GRID_ORIGIN`。

---

## 6. 玩法与经济

### 6.1 核心循环

1. 选关 → 备战摆塔 → 开始波次
2. 击杀得能量；清波得能量；漏怪扣船体（上限 10）
3. 清完全部波次胜利 → 按剩余船体评星 → 发合金/碎片

### 6.2 星级

- ★：通关
- ★★：剩余船体 ≥ 7
- ★★★：剩余船体 10（零漏）
- Boss 关：Boss 漏进终点 = **失败 0 星**；小怪漏只扣船体

### 6.3 合金（科技点）

| | ★ | ★★ | ★★★ | 再通 |
|--|--|--|--|--|
| 普通 | 5 | 8 | 12 | 1 |
| 噩梦 | 6 | 10 | 16 | 1 |

首次按最高星累计，提高星级只补差额。

### 6.4 噩梦模式

通关该章全部关卡后解锁。独立更绕三路、血量 ×1.28、移速 ×1.10（Boss 血 ×1.35、移速 ×1.06）。

### 6.5 资源

- **能量**：造塔/升塔（击杀 + 清波）
- **合金**：科技树（跨关永久）
- **船体**：开局与上限均为 10
- **建筑碎片**：普通/噩梦首次三星 1/2 个 → 星骸商店兑换塔

### 6.6 上限

- `max_towers_per_run`: 12
- `max_enemies_on_screen`: 50

---

## 7. 塔与怪（概要）

### 塔（11 普通 + 4 星骸，各 2 升级分支）

初始：pulse / hammer / prism。第 4/7/9 关解锁 gravity / mine / relay。星骸：ossuary / arcanist / wyrm / lich（碎片兑换）。

升级：1 级 → 选分支 2 级 → 同分支 3 级。

**硬编码**：邻塔加成/加射程判定距离 **2.2 格**（`tower_unit.gd`，非 json 的 `buff_range`）。

### 怪（25 种，无隐身）

scout, skitter, armor, shield, splitter, hornet, moth, bulwark, bomber, boss。

飞行单位 `is_flying: true` — 大炮/炸弹打不到。索敌用 `get_progress_ratio()`。

### 内容扩展（2026-08）

新增普通怪：`volt_mite`、`razorback`、`crystal_guard`、`broodling`、`phase_wisp`、`sunskipper`、`null_drone`、`siege_crawler`、`repair_beetle`、`mirror_hydra`。其中分裂怪通过 `split_id` 指定分身类型；Boss 通过 `is_boss` 统一接入阶段、漏怪即败和噩梦倍率。

新增 Boss：`boss_warden`、`boss_siren`、`boss_colossus`、`boss_swarmcore`、`boss_singularity`，分别在第 5/10/15/20/25（第 30 关复用终焉首领）关登场。

新增后期普通塔：`arc`（11 关）、`bastion`（14 关）、`tempest`（17 关）、`frostline`（20 关）、`chrono`（23 关）。每座塔都有两个分支和 1/2/3 级 PNG 头部贴图，数值仍只写在 `data/combat_balance.json`。

---

## 8. 关键脚本索引

| 职责 | 路径 |
|------|------|
| 战斗主场景 / 输入 / 底部 UI | `scripts/battle/battle_scene.gd` |
| 出怪与波次 | `scripts/battle/wave_manager.gd` |
| 塔攻击 / 分支 | `scripts/battle/tower_unit.gd` |
| 怪移动 / 飞行 | `scripts/battle/enemy_unit.gd` |
| 数值入口 | `scripts/combat/combat_stats.gd` |
| 星级规则 | `scripts/combat/star_rules.gd` |
| 网格与路径 | `scripts/battle/map_layout.gd` |
| 贴图加载 | `scripts/visual/game_art.gd` |
| 非战斗 UI 壳 | `scripts/ui/ui_chrome.gd` |
| 主题样式 | `scripts/ui/style_b_theme.gd` |
| 选章/选关 | `scripts/ui/chapter_select.gd`, `level_select.gd` |

---

## 9. 美术资源约定

```
assets/towers/{id}.png, {id}_head.png, {id}_head_l2.png, {id}_head_l3.png
assets/towers/{id}_silhouette.png   # 图鉴未解锁
assets/enemies/{id}.png, {id}_silhouette.png
assets/map/                         # 地图格、路径、基地
assets/ui/                          # 界面贴图、九宫格、背景、行星图标
assets/ui/planets/                  # 选关行星
assets/ui/frames/                   # 9-slice 按钮/面板
assets/fonts/                       # Noto Sans SC（iOS 中文）
assets/vfx/                         # 战斗特效贴图
```

`PixelIcons` / `scripts/visual/pixel_icons.gd` 仅作缺图回退，**新 UI 不要扩展**。

---

## 10. 工具链

| 命令 | 用途 |
|------|------|
| `python3 tools/generate_30_levels.py` | 重生成 30 关 + balance + unlock |
| `python3 tools/generate_silhouettes.py` | 图鉴剪影 |
| `python3 tools/sync_combat_balance.py` | Excel → combat_balance.json |
| `./tools/export_ios.sh` | Godot → ios_export Xcode 工程 |
| Godot F5 | 本地运行 |

**iOS 真机**：改代码/资源后必须重新 `./tools/export_ios.sh`，再 Xcode Run。只点 Xcode ▶ 不会更新 Godot 改动。

`ios_export/` 是导出产物，**不入 Git**；在其他电脑 clone 后需本地重新导出。

---

## 11. 开发环境

- Godot 路径（本机）：`~/Applications/Godot/Godot.app`
- GDScript：`warnings_as_errors` 风格 — Variant 推断的 `:=` 需写显式类型
- 渲染：`mobile` renderer，ETC2/ASTC 压缩
- Display：`stretch/mode=canvas_items`, `stretch/aspect=expand`

---

## 12. 已知陷阱

1. 图鉴文案在 `towers.json` / `enemies.json`；**数字以 `combat_balance.json` 为准**。
2. 邻塔 buff 距离 2.2 格写死在 `tower_unit.gd`。
3. Godot 无头模式在部分沙盒可能因 Metal 崩溃；本机用 App 包运行。
4. `export_presets.cfg` 含 Apple Team ID，非密钥但属个人开发者信息。
5. 战斗 UI 与菜单 UI 的 safe area 是两套逻辑，勿混用。

---

## 13. 章节结构（6 章 × 5 关 = 30 关）

见 `data/chapters.json`：内太阳系 → 木星王国 → 土星环带 → 天王星冰域 → 海王星深空 → 柯伊伯终章。每章第 5 关为 Boss。

---

## 14. 给 AI 的工作方式建议

1. 先读 `README.md` 与本文件，再读 `.cursor/rules/`。
2. 改数值 → 确认改哪个 JSON，是否需要跑生成器。
3. 改 UI → 确认是否战斗屏；非战斗才动 `ui_chrome.gd` / 选关脚本。
4. 改布局 → 用锚点 + Container，不用绝对像素。
5. 小步提交，一次只做一类改动，避免战斗与菜单 UI 交叉影响。

---

*文档版本：2026-08-14，与首次 GitHub 上传同步。*

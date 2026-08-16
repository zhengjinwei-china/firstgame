# Orbital Line（轨道防线）

Godot 4.7 竖屏塔防。主流程：主菜单 → 选关 → 战斗。

设计分辨率 **640×1136**，格子 **8 列 × 10 行**（前 9 行可建塔，第 9 行是出怪口），每格 80px，地图原点 `(0, 136)`。

---

## 开发环境

- Godot **4.7.x**（本项目用 4.7.1）
- 默认 Godot 路径：`~/Applications/Godot/Godot.app`
- 警告当错误开着：GDScript 里从 Variant 推断的 `:=` 必须写成显式类型

## 在电脑上运行

用 Godot 打开项目根目录，按 **F5** 运行主场景即可。

## 装到 iPhone（iOS 真机）

### 重要

**每次改完游戏代码/资源后，必须先重新导出 iOS 工程，再在 Xcode 里 Run。**

只点 Xcode 的 ▶ Run **不会**自动更新 Godot 里的改动；手机跑的是 `ios_export/OrbitalLine.pck` 里的旧包。

### 一键导出

```bash
./tools/export_ios.sh
```

脚本会：

1. 写入 Team ID / Bundle ID（`com.zjw.orbitalline`）
2. 用 Godot 导出到 `ios_export/OrbitalLine.xcodeproj`
3. 自动打开 Xcode

首次使用若提示缺少 Team ID：

```bash
TEAM_ID=你的10位TeamID ./tools/export_ios.sh
```

Team ID 可在 **Xcode → Settings → Accounts** 里查看。

### Xcode 安装到手机

1. 顶部设备选你的 iPhone
2. **Signing & Capabilities** → 勾选 **Automatically manage signing** → 选你的 Team
3. 建议先 **Product → Clean Build Folder**（`Shift + Cmd + K`）
4. 点 **▶ Run**
5. 若无法打开：手机 **设置 → 通用 → VPN 与设备管理** → 信任开发者

### 日常流程（改代码后）

```bash
# 1. 改 Godot 工程里的脚本/场景/数据
# 2. 重新导出
./tools/export_ios.sh
# 3. Xcode：Clean Build Folder → Run
```

---

## UI 以贴图为准（必读）

**后续所有 UI 尽量用图片实现，不要用代码画。**

- 按钮、面板、底板、边框、图标、血条底、建造栏、弹窗、HUD 装饰：用 `assets/ui/`（及现有 `assets/ui/frames/`）里的 PNG，用 `TextureRect` / 九宫格 / `StyleBoxTexture` 铺上。
- **禁止**用 `_draw()`、`draw_rect` / `draw_circle`、代码拼 `StyleBoxFlat`、`PixelIcons`、纯色 `ColorRect` 去充当界面外观。
- 脚本只负责：锚点与容器布局、点击逻辑、改数字/文案、显隐切换。看起来长什么样，以贴图为准。
- 缺图时先补 PNG（或说明缺哪张），不要用代码图形凑合。新 UI 图放到 `assets/ui/`，命名清楚，不要散落在脚本里生成。

---

## 数据以谁为准（必读）

战斗数值 **只认** `data/combat_balance.json`（可由 `combat_balance.xlsx` 保存后同步）。

| 文件 | 用途 | 不要用来 |
|------|------|----------|
| `data/combat_balance.json` | 塔攻速/伤害/分支、怪 HP/速度/护盾/飞行、关卡 hp_scale/开局能量 | — |
| `data/levels.json` | 路径路点、波次出怪表 | 改 HP（会被 balance 覆盖） |
| `data/towers.json` / `data/enemies.json` | 中文名、短提示、图鉴描述（无战斗数字） | 不要往这里写 HP/造价 |
| `data/tech_tree.json` | 永久科技与过关奖励 | — |
| `data/content_unlock.json` | 塔解锁关、怪首次出现关 | — |
| `data/game_config.json` | 船体、同屏上限、卖塔折扣、配色 | 单关开局能量（关卡表会覆盖） |

改完关卡生成器后必须重跑：

```bash
python3 tools/generate_30_levels.py
```

会同时写 `data/levels.json`、`combat_balance.json` 的 `levels[]`、`content_unlock.json`，并输出 `tools/level_curve_report.md`。

图鉴剪影：

```bash
python3 tools/generate_silhouettes.py
```

---

## 核心循环

1. 选关进入备战：看路径、摆初始塔。
2. 点开始：按波出怪。每波有主题（快潮 / 装甲墙 / 护盾墙 / 分裂潮 / 空袭 / Boss）。地面怪沿正交路径走，飞行怪走空中折线飞向基地。
3. 击杀给能量；清波给能量。漏怪扣船体。
4. 船体归零失败；清完全部波次胜利，按剩余船体评星。Boss 关：Boss 漏进终点即失败，1 星都不给。
5. 过关按星级给合金（科技点），科技树是跨关永久成长。普通三星给 1 个建筑碎片；通关本章后解锁噩梦。噩梦三星给 2 个。碎片在主菜单 **星骸** 里兑换更强的塔。

星级（船体开局 / 上限 10）：

- ★：通关
- ★★：剩余船体 ≥ 7
- ★★★：剩余船体 10（零漏）
- Boss 关：Boss 漏进终点 = 失败（0 星，不算通关）。小怪漏仍只扣船体。

合金（首次按最高星累计，提高星级只补差额）：

| | ★ | ★★ | ★★★ | 再通 |
|--|--|--|--|--|
| 普通 | 5 | 8 | 12 | 1 |
| 噩梦 | 6 | 10 | 16 | 1 |

噩梦：通关该章全部关卡后解锁。独立更绕的三路路径、更多怪物，再叠血量 ×1.28、移速 ×1.10（Boss 血 ×1.35、移速 ×1.06）。每章第 1 关噩梦难于本章第 5 关普通。

资源：

- **能量**：造塔和升塔（击杀 + 清波；波次表里的 `clear_reward_alloy` 已并入能量）
- **合金**：点科技树，按过关星级发放
- **船体**：开局与上限都是 **10**（`game_config.hull_hp_start` / `hull_hp_max`）
- **建筑碎片**：普通/噩梦首次三星给 1/2，主菜单「星骸」兑换 `ossuary` / `arcanist` / `wyrm` / `lich`（8/12/16/20）

上限（战斗已执行）：

- `max_towers_per_run`: 12
- `max_enemies_on_screen`: 50

---

## 地图与路径规则

- 网格：`scripts/battle/map_layout.gd`
- 路径必须正交（先横后竖），所有路汇入同一基地格 `(3.5, 0.5)`
- 路径格不可建塔
- 生成器约束（`tools/generate_30_levels.py`）：
  - **不折返**：不走回头路、不重复踩格
  - **不无效绕圈**：不能围出中间没法建塔的死洞（单格中空可以）
  - **少并列**：三路分带——左 0–1 列、中 3–4 列、右 6–7 列
  - 单路长度约 12–16 格；入口可在左/右/底，不限于底部三门
  - **噩梦路径**：三路分带、从出生行起多一折（8/6/4/2），备战阶段三路全开；仍不折返、不并列、汇入同一基地

建造栏必须低于出怪口：`MapLayout.min_dock_top_y()`。

---

## 塔（11 种普通 + 4 种星骸，各 2 个升级分支）

初始：机枪 `pulse`、大炮 `hammer`、激光 `prism`。  
第 4 关后减速 `gravity`，第 7 关炸弹 `mine`，第 9 关助攻 `relay`。  
星骸塔用建筑碎片兑换，1 级就强于对应基础塔，造价也更高。

| ID | 定位 | 1 级造价 | 对空 |
|----|------|----------|------|
| pulse | 清小怪 | 80 | 能打，优先打飞的 |
| hammer | 打地面厚皮 | 155 | 不能 |
| prism | 破盾 | 100 | 能打，优先打飞的；`shield_pierce` 会打穿护盾溢伤 |
| gravity | 减速 | 110 | 能打；减速科技只加强这座塔 |
| mine | 炸地面 | 160 | 不能 |
| relay | 给邻塔加成 | 120 | 自己不打 |
| arc | 连锁电弧 | 185 | 能打，优先打飞的 |
| bastion | 重击厚甲 | 225 | 不能 |
| tempest | 范围雷暴 | 215 | 能打，优先打飞的 |
| frostline | 穿透减速 | 195 | 能打 |
| chrono | 时序支援 | 205 | 自己不打 |
| ossuary | 星骸·单体斩杀 | 140 | 能打；低血斩杀 |
| arcanist | 星骸·连锁破盾 | 150 | 能打，优先打飞的 |
| wyrm | 星骸·扇形灼烧 | 180 | 能打 |
| lich | 星骸·助攻+诅咒 | 160 | 能打；邻塔加成且自己输出 |

升级：1 级 → 选分支升 2 级 → 同分支升 3 级。邻塔加成/加射程的判定距离是 **2.2 格**（写死在 `tower_unit.gd`，不是 json 的 `buff_range`）。

---

## 怪（25 种，无隐身）

| ID | 首次关 | 特点 |
|----|--------|------|
| scout | 1 | 快脆 |
| skitter | 1 | 更快更脆，潮 |
| armor | 2 | 厚皮 |
| shield | 3 | 护盾；打穿后余伤进血条 |
| splitter | 4 | 死后变 2 只更弱 scout（`split_hp_ratio` 0.3） |
| hornet | 4 | 飞行，空中折线 |
| moth | 7 | 飞行骚扰 |
| bulwark | 8 | 超甲 |
| bomber | 12 | 飞行，漏 2 点 |
| boss | 5/10/15… | 70% 血召 4 小怪；35% 补盾并减速；15% 加速并再召 6 小怪 |

飞行单位：`is_flying: true`。大炮/炸弹打不到。索敌用 `get_progress_ratio()`（0–1），空地可比。

### 后期内容扩展

第 6 关起会逐步加入电弧蚁、刃甲兽、晶盾卫、孵化体、相位幽灵、日帆艇、湮灭无人机、攻城爬兽、修复甲虫、镜像多头兽；五个章节首领为轨道监守者、虚空歌姬、恒星巨像、群巢核心、奇点王座。

第 11/14/17/20/23 关后依次解锁弧光线圈、堡垒炮、风暴塔、冻结棱枪、时序中继。它们和基础塔一样支持两个升级分支，1/2/3 级分别使用独立 PNG 头部贴图。

---

## 科技树

三支：火力 / 暴击 / 压制。满配约：攻击力 +36%、攻速 +14%、暴击率 +16%、暴击伤害 +50%、减速 +20%。花费每支 15/30/50/75/100（满树 810）。奖励和经济类节点暂未加入。

过关合金见 `game_config.json` → `stars`（普通 5/8/12，噩梦 6/10/16，再通 1）。提高星级只补差额。

---

## 难度曲线约定

生成器目标：

- 前 8 关无科技可过
- 15 关后无科技应失败
- 满科技应全程可过

推演结果见 `tools/level_curve_report.md`（当前三项主校验均 PASS：前 8 关无科技可过、15 关后无科技应失败、满科技全程可过）。调难度请改生成器再跑脚本，不要手改 30 关 json。

---

## 关键脚本

| 职责 | 路径 |
|------|------|
| 战斗主场景 / 输入 / 底部 UI | `scripts/battle/battle_scene.gd` |
| 出怪与波次结算 | `scripts/battle/wave_manager.gd` |
| 塔攻击 | `scripts/battle/tower_unit.gd` |
| 怪移动 / 飞行 | `scripts/battle/enemy_unit.gd` |
| 数值入口 | `scripts/combat/combat_stats.gd` |
| 网格与路径栅格化 | `scripts/battle/map_layout.gd` |
| 贴图加载 | `scripts/visual/game_art.gd` |
| 程序化图标（仅缺图回退，新 UI 不要再扩） | `scripts/visual/pixel_icons.gd` |

美术资源约定路径：

- `assets/towers/{id}.png`、`{id}_head.png`、`tower_pad.png`
- `assets/enemies/{id}.png`
- `assets/map/`
- `assets/ui/`：界面贴图（优先用图，不要用代码画 UI）

---

## 已知设计陷阱（改玩法之前先看）

1. **图鉴文案在 `towers.json` / `enemies.json`，数字以 `combat_balance.json` 为准**。未解锁条目用 `*_silhouette.png`。
2. 邻塔加成/加射程的判定距离是 **2.2 格**（写死在 `tower_unit.gd`）。
3. Godot 无头模式在沙盒里可能因 Metal/日志路径崩溃；本机用 App 包路径跑即可。

---

## 中文字体（真机）

iOS 已打包 **Noto Sans SC**（`assets/fonts/`），避免真机中文乱码。改 UI 字体相关代码后同样需要重新导出 iOS。

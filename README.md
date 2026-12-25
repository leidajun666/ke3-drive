# 科目三 · 道路驾驶模拟（ke3-drive）

> 用 **Godot 4.7** 做的 3D 科目三（道路驾驶技能考试）模拟游戏：**自由练习** + **模拟考试** 两种模式，
> 完整 14 个道路驾驶项目、上车准备与模拟夜间灯光考试，全程语音播报式提示与智能评判。
> 全部场景与车辆由代码程序化生成，**零外部素材、零插件**，克隆即跑。

![主菜单](docs/shots/01_menu.png)

## 直接玩（Windows 免安装）

到 [Releases](https://github.com/leidajun666/ke3-drive/releases/latest) 下载 **`ke3-drive.exe`**（约 105 MB，单文件已内嵌资源包），双击即可运行，不需要安装 Godot。

> 首次启动会由显卡驱动编译管线缓存，可能比之后慢几秒；需要支持 Vulkan 的显卡（Forward+ 渲染）。Windows 10/11 x64。

## 画面

| 模拟夜间灯光考试 | 行驶中 HUD |
| --- | --- |
| ![灯光考试](docs/shots/03_lights_quiz.png) | ![加减档](docs/shots/05_gear.png) |
| **路口左转（含信号灯）** | **靠边停车** |
| ![左转](docs/shots/08_left_turn.png) | ![靠边停车](docs/shots/10_park.png) |
| **超车** | **成绩单** |
| ![超车](docs/shots/06_overtake.png) | ![成绩单](docs/shots/11_result.png) |

## 玩法

| 模式 | 内容 |
| --- | --- |
| **模拟考试** | 上车准备 → 模拟夜间灯光（5 题）→ 14 个道路驾驶项目 → 成绩单。满分 100，**90 分合格**；出现不合格项立即结束并说明原因。 |
| **自由练习** | 不限时、不判分，在考场道路网里随意练车。按 `P` 打开「教练演示」：自动驾驶按考试路线跑完全程，可随时接管。 |

考试路线（一圈约 1.5 km，正常 4 分钟左右）：

```
东大街南端起点停车带 → 起步 → 直线行驶 → 加减档(2→3→4→2) → 路口 A 直行(信号灯)
→ 变更车道(右→左) → 驶回右道 → 超车(超越慢速厢式车) → 公共汽车站 → 学校区域 → 人行横道
→ 会车(对向来车) → 变道至左道 → 掉头 → 南行回程 → 路口 A 左转(信号灯)
→ 南街东行 → 路口 B 右转(信号灯) → 东远路靠边停车(车身距路缘 ≤ 30cm，拉紧手刹)
```

### 操作（手动挡）

| 按键 | 功能 | 按键 | 功能 |
| --- | --- | --- | --- |
| `W` / `↑` | 油门 | `1` `2` `3` `4` `5` | 挂对应前进档 |
| `S` / `↓` | 制动 | `R` / `N` | 倒档 / 空档 |
| `A` `D` / `←` `→` | 转向 | `空格` | 驻车制动（手刹） |
| `Q` / `E` | 左 / 右转向灯 | `H` | 危险报警闪光灯（双闪） |
| `L` | 灯光循环：关 → 示廓 → 近光 → 远光 | `I` | 熄火后重新点火 |
| `C` | 切换视角（追尾 / 车头 / 远景） | `Esc` | 暂停 / 继续 |
| `P` | 自由模式：教练演示（自动驾驶） | `Backspace` | 自由模式：回到起点 |

### 评判规则（摘要）

- **一般扣分（−10）**：熄火一次、档位与速度不匹配（高挡低速/低挡高速）、转向灯开启不足 3 秒即转向、未开转向灯、转向灯长时间不关、手刹拖行、轧路边缘线、超速（未达 50%）、靠边停车距路缘 30–50cm、停车后未拉手刹、起步未开左灯、加减档跳档/未完成、直线行驶速度过低、超车后未驶回原车道、灯光题答错。
- **不合格（−100，立即结束）**：限速区（公交站 / 学校 / 人行横道 / 会车路段 / 路口）超速未减速、闯红灯、轧中心实线/逆向、驶出路面、与车辆碰撞、超速 50% 以上、直线行驶方向失控、不按指令/路线行驶、未完成变更车道/超车/掉头/转弯、靠边停车距路缘 > 50cm。
- 完整规则表见 `sim/exam_rules.gd`；设计细节与设计取舍见 [`docs/PLAN.md`](docs/PLAN.md)。

## 运行

需要 **Godot 4.7 及以上**（标准版即可，无需 .NET、无需任何插件或素材包）。

```bash
# 方式一：命令行直接运行
godot --path ke3-drive

# 方式二：打开 Godot 编辑器 → 导入 → 选择 ke3-drive/project.godot → F5
```

首次用编辑器打开时 Godot 会自动补全类缓存；命令行若提示找不到类，先执行一次：

```bash
godot --headless --path ke3-drive --import
```

### 回归测试（无头，约 10 秒）

自动驾驶会按考试流程（含灯光题、红灯等待、超车、掉头、靠边停车）完整跑完考试，断言 **100 分 / 合格 / 14 项全过**：

```bash
godot --headless --path ke3-drive -s tests/exam_autopilot_test.gd
# 可选：输出播报/扣分明细与轨迹调试
godot --headless --path ke3-drive -s tests/exam_autopilot_test.gd -- --log
# 给信号灯时钟加偏移（测试红灯停车等待），如 22 秒
godot --headless --path ke3-drive -s tests/exam_autopilot_test.gd -- --offset=22
```

### 截图模式

按脚本自动走一遍：菜单 → 上车准备 → 灯光考试 → 教练演示 8 倍速跑完整场考试 → 成绩单 → 自由模式，截图保存到指定目录：

```bash
godot --path ke3-drive -- --shot=ke3-drive/docs/shots
```

## 工程结构

```
ke3-drive/
├── project.godot
├── main.gd                  总调度：菜单/上车准备/灯光考试/驾驶/暂停/成绩单 + 截图模式
├── scenes/main.tscn         仅一个挂载 main.gd 的空节点，其余全部运行时构建
├── sim/                     ── 纯逻辑层（RefCounted，不依赖节点与渲染，可无头测试）
│   ├── course_data.gd       路网几何、路口、限速区、信号灯相位、坐标换算与定位
│   ├── route_plan.gd        考试路线关键点 → Chaikin 平滑 → 0.5m 重采样 → 速度曲线
│   ├── vehicle_model.gd     手动挡车辆模型（单车模型 + 档位/转速/熄火/转向灯/手刹）
│   ├── exam_rules.gd        扣分规则表
│   ├── exam_session.gd      考试状态机与全部项目判定、全程通用规则
│   ├── autopilot.gd         教练演示 / 回归测试用自动驾驶（纯追踪 + 红绿灯停车 + 自动换挡/打灯）
│   └── traffic_actor.gd     超车慢车、会车对向车
├── view/                    ── 3D 表现层
│   ├── course_builder.gd    程序化考场：天空/光照/地面/道路/标线/楼群/树/路灯/站牌/信号灯/围挡
│   ├── car_view.gd          程序化考试车：车身、车轮转向滚动、转向灯/刹车灯/大灯、悬挂俯仰侧倾
│   ├── traffic_view.gd      交通车外观（厢式货车 / 轿车）
│   ├── camera_rig.gd        追尾 / 车头 / 远景三种机位
│   ├── mesh_buf.gd          网格合并工具（把大量方块/条带合成一个 ArrayMesh）
│   └── mat_util.gd          材质工厂
├── ui/                      ── 界面层（暖纸 · 墨色 · 朱砂，宋体标题）
│   ├── ui_theme.gd          色板、系统字体回退（思源宋体/微软雅黑等）、样式工厂
│   ├── menu.gd / hud.gd / preflight.gd / lights_quiz.gd / pause.gd / result.gd
├── tests/exam_autopilot_test.gd   无头回归测试
├── assets/models/           可选：放入下载的 CC0 模型替换程序化车辆（见其 README）
└── docs/PLAN.md · docs/shots/
```

### 设计要点

- **逻辑与表现分离**：`sim/` 里没有任何节点/渲染依赖，`--headless` 下几秒就能跑完整场考试；`main.gd` 只做输入、驱动与视图同步。
- **不依赖物理引擎**：车辆是解析的单车模型（`yaw_rate = v·tanδ/L`，受最大侧向加速度约束）；压线、越界、闯红灯、碰撞都用几何/事件判定，结果完全确定、可回归。
- **红绿灯真实参与评判**：`东大街 / 南街` 两相位循环（44s 周期），闯红灯立即不合格；自动驾驶会像学员一样在停止线前等待绿灯。
- **车辆模型有驾校味道**：档位比 1:5.67 … 5:1.21，`rpm = |v|·ratio·116.4`；2 档及以上转速低于 620 持续 0.3 秒会熄火（按 `I` 重新点火）；高挡低速/低挡高速会被扣分；换挡有 0.22 秒离合。
- **程序化美术**：路面/标线/人行道用 `MeshBuf` 合并为少量网格；楼群、行道树、路灯用 `MultiMesh` 实例化；无需任何贴图和模型文件。

## 二次开发

- **改规则**：`sim/exam_rules.gd` 增删扣分项；判定逻辑在 `sim/exam_session.gd` 的 `_tick_item` / `_tick_globals`。
- **改路线/考场**：`sim/route_plan.gd` 的 `KEYS`（关键点：位置、目标速度、转向灯、信号灯轴），以及 `sim/course_data.gd` 的道路、路口、限速区定义，`view/course_builder.gd` 会自动按数据重建路面与标线。
- **换模型**：把下载的 CC0 模型（如 Kenney Car Kit 的 `.glb`）放进 `assets/models/`，在 `CarView` 中实例化即可替换程序化车身（详见 `assets/models/README.md`）。
- **打 exe 包**：仓库已带 `export_presets.cfg`（Windows Desktop，x86_64，内嵌 pck）。装好 4.7.2 导出模板后：

  ```bash
  godot --headless --path ke3-drive --export-release "Windows Desktop" build/windows/ke3-drive.exe
  ```

  Linux / Web 包同样在 Godot 的「项目 → 导出」里加预设即可。

## 已知限制

- 暂无音效/语音（播报以文字横幅呈现）。
- 路线为自定考场，并非某一真实车管所的官方路线；灯光题库与扣分细则在真实标准基础上做了游戏化精简（如灯光题答错扣 10 分）。
- 无手柄支持；倒车、侧方停车等场地项目不在范围内。
- 仅在 Windows 11 + NVIDIA RTX 5070（Vulkan / Forward+）实机验证；其它平台理论上兼容但未实测。

## 协议

[MIT](LICENSE) © 2026 leidajun666

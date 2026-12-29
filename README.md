# 苔光防线 · Lin Tower

用 [Lin](https://github.com/linlang-dev/lin) 0.22.0-beta.3 编写的 Windows x64 原生塔防游戏。给守卫选位置、升级、放星落，挡住通往树屋的 8 波史莱姆。战斗途中可以换掉攻击与奖励公式，接着打完同一局。

![第 4 波，加载花期补丁、查看热更报告并回滚](docs/demo.gif)

[下载 Windows x64 便携包](https://github.com/mogud/tower/releases/latest/download/tower-windows-x64.zip) · [查看原尺寸战场](docs/preview.png) · [热更实现与实测记录](docs/hot-update.md)

## 跑起来

在 Windows 10/11 x64 上安装 Git 和 [just](https://github.com/casey/just)，用 PowerShell 进入项目目录。首次安装工具链需要联网。

```powershell
git clone https://github.com/mogud/tower.git
cd tower
just setup
just run
```

`just setup` 下载并校验官方 Lin 0.22.0-beta.3 发布包，工具链只写入项目的 `.lin/` 目录。已有相同版本的 `lin` 和配套标准库时也可以直接构建。图形、输入和音效使用 Windows 系统接口。

**按 F2 看自动演示**，或直接执行 `just demo`。守卫会自动建造、升级和施放技能。第一波约在演示开始 5.4 秒时加载补丁，8.9 秒时回滚。点击战场或按 Esc 就能接手这局游戏。

## 试试热更

开局按空格，观察风羽枭的伤害和掉落金币。按 **F5** 或点击下方规则栏，守卫身边会绽放花朵。等下一颗光球命中，按 **H** 查看补丁编号、实际替换的函数数量和最近一次伤害与奖励。按 **F6** 回滚。

| 观察项 | 原生 | 花期补丁 | 回滚后 |
| --- | ---: | ---: | ---: |
| 一星风羽枭单次伤害 | 12 | 18 | 12 |
| 普通史莱姆奖励 | 6 | 9 | 6 |

波次、怪物位置和血量、已建守卫、金币及技能冷却都留在当前对局内。已经飞出的光球按出手时的数值结算。

开发时可以在第一个终端执行 `just watch`，开波后按 F5。在第二个终端执行 `just patch-alt`，观察数值跳到 **25 和 12**，再执行 `just patch` 换回花期公式。也可以编辑 [补丁源码](patches/bloom.lin.in) 后执行 `just patch`。详见[进程启动后再编译补丁](docs/hot-update.md)。

## 怎么玩

开局有一只一星风羽枭和 180 枚金币。点击守卫卡牌再点空地基，或直接把卡牌拖上去。点击已有守卫可查看范围、升级或出售。树屋有 12 点生命，第 4 波和第 8 波有首领。首领进屋会扣 5 点生命。

| 守卫 | 价格 | 特点 |
| --- | ---: | --- |
| 风羽枭 | 60 | 出手快，适合盯住跑在前面的目标 |
| 霜花灵 | 80 | 减速，让其他守卫有更多出手机会 |
| 焰尾狸 | 100 | 命中后波及周围的怪物，适合弯道和密集队伍 |

| 操作 | 快捷键 |
| --- | --- |
| 选择守卫 | 1 / 2 / 3 |
| 升级 / 出售选中的守卫 | U / S |
| 开始下一波，战斗中释放星落 | 空格 |
| 1×、2×、3× 切换 | X |
| 暂停 / 开关音效 | P / M |
| 取消选择或关闭面板 | 右键 / Esc |
| 帮助 / 开局自动演示 | F1 / F2 |
| 加载补丁 / 回滚 / 查看热更报告 | F5 / F6 / H |

## 工程结构

| 目录 | 职责 |
| --- | --- |
| [rules](rules) · [patches](patches) | 独立热更包和候选函数实现 |
| [src/field](src/field) · [src/game](src/game) | 曲线路径、地基、60 Hz 定步长模拟、交易、波次和技能 |
| [src/live](src/live) · [src/client](src/client) | 补丁装载、会话、逻辑坐标、输入和自动演示 |
| [src/art](src/art) · [src/view](src/view) | 角色、地形、粒子、战场和界面绘制 |
| [src/graphics](src/graphics) | Direct2D、DirectWrite、WIC 和静态场景缓存 |
| [src/platform](src/platform) · [src/windows](src/windows) | Unicode 路径、Win32 消息循环、窗口和合成音效 |
| [src/validation](src/validation) · [scripts](scripts) · [tests](tests) | 整局模拟、补丁测试、截图、构建脚本与第二份测试公式 |

所有图形都由 Lin 代码绘制。地形按渲染目标缓存，角色、技能和界面逐帧更新。窗口重建不会丢失对局。

## 构建与验证

| 命令 | 用途 |
| --- | --- |
| `just build` | 编译原生客户端、基线元数据和配套补丁 |
| `just package` | 通过热更测试后生成 `.lin/tower-windows-x64.zip` |
| `just test` | 运行各模块测试，可指定 `just test src/game -v --no-cache` |
| `just hot-test` | 核对真实命中、金币结算、回滚、再次加载与飞行中光球 |
| `just live-test` | 在游戏启动后依次编译两份补丁，核对同一进程中的结算和程序哈希 |
| `just simulate` · `just demo-test` | 分别跑原生战役和带热更、重开及接管的自动演示 |
| `just smoke` | 在隐藏的原生窗口中测试绘制、缩放、拖放和操作 |
| `just verify` | 一次完成严格检查、单元测试和上述运行验证 |
| `just preview` | 从真实战斗生成战场与热更面板 PNG |
| `just fmt` | 使用 Lin 格式化源码 |

便携包解压后双击 `tower.exe` 即可。让 `bloom.lbc` 与它留在同一目录。发布给玩家时无需附带编译器或 `.linmeta`。

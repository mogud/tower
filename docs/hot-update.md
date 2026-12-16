# 在同一场战斗里替换规则

![花期补丁生效后的报告](hot-update.png)

## 先看战场

执行 `just demo`。第一波可以直接看见一星风羽枭先打出 **12**，花期生效后打出 **18**，回滚后继续打出 **12**。普通史莱姆的奖励分别是 **+6、+9、+6**。花瓣和光圈提示当前补丁状态，数字来自实际的战斗规则。

按 Esc 可以接管演示。按 H 暂停并检查热更报告。面板上两行对照值始终取一星风羽枭和普通史莱姆，底下的战场记录则来自实际命中和实际奖励。如果最后出手的是其他守卫，或者刚击败了一只重甲怪物，两处的当前数字可能不同。

## 进程启动后再编译补丁

在项目根目录打开两个 PowerShell 终端。先在第一个终端运行游戏。

```powershell
just watch
```

该模式会记住现有 `bloom.lbc` 的内容指纹，以原生规则开局。按空格开波，按 F5 加载花期。保持窗口打开，在第二个终端执行下面的命令。

```powershell
just patch-alt
```

这条命令把[另一份 Lin 源码](../tests/alternate.lin.in)编译为补丁 #2。客户端约每 350 毫秒检查一次补丁内容。新文件出现后，下一次出手使用 `base * 2 + 1`，下一次奖励使用 `base * 2`。查看下方规则栏，一星风羽枭伤害应变为 25，普通怪奖励应变为 12。

接着在第二个终端运行 `just patch`，数值应回到 18 和 9。按 F6 切回原生实现，数值变为 12 和 6。文件内容没有再次改变时，监听器不会重新装上已回滚的补丁。

也可以在 [patches/bloom.lin.in](../patches/bloom.lin.in) 中修改函数体，保存后执行 `just patch`。保留现有签名。使用普通 `just run` 模式时，手动按 F5 即可加载刚编好的文件。只加载自己构建或信任的本地补丁。

## 实现边界

1. [rules/lin.toml](../rules/lin.toml) 单独开启 `hot_update = true`。主包依赖这个本地包。[rules/balance.lin](../rules/balance.lin) 只提供 `Power(I64) -> I64` 和 `Bounty(I64) -> I64`，原生实现直接返回输入值。
2. [src/game/guard.lin](../src/game/guard.lin) 根据守卫类型和等级算出基础威力，再调用 `rules.Power`。奖励同样按怪物种类调用 `rules.Bounty`。演示补丁把前者提高一半并向下取整，把后者增加 3 枚金币。
3. [src/game/combat.lin](../src/game/combat.lin) 在出手时将本次伤害存入光球，击败怪物时才查询奖励。飞行中的光球不会被追溯修改，已经入账的金币不会因回滚被扣掉。
4. [src/live/patch.lin](../src/live/patch.lin) 在启动时注册一次 `std.hot.OnReload`。客户端在两个模拟步之间调用 `std.hot.LoadPatchFile`，核对报告与 `ActivePatchId()`。载入成功后才显示花期效果。F6 调用 `std.hot.RevertAll()`，保留累计回调次数。
5. [src/client/session.lin](../src/client/session.lin) 持有当前对局。热更不会创建新战斗、重置时钟或重建图形设备。窗口缩放和绘制目标重建也不影响这个对象。

本例验证同签名函数体替换。对局状态保留在原生客户端中，不涉及对象布局迁移、存档升级或网络分发。

## 基线和产物

`just build` 先用下面的命令生成原生基线。

```powershell
./.lin/bin/lin.exe build --hot-update --emit-meta .lin/bin/tower.linmeta -o .lin/bin/tower.exe
```

[scripts/make-patch.ps1](../scripts/make-patch.ps1) 在 `.lin/tmp` 中准备隔离的源码副本，将选定的补丁源码覆盖到副本的 `rules/balance.lin`，调用 `lin patch --baseline <tower.linmeta> --patch-id <编号> -o <临时输出>`。编译成功后才把结果移到目标目录。仓库中的原生规则文件始终不变。

| 文件 | 使用方 |
| --- | --- |
| `.lin/bin/tower.exe` | 运行客户端，内含原生基线 |
| `.lin/bin/tower.linmeta` | 由开发者留存，用于生成与本次构建匹配的补丁 |
| `.lin/bin/bloom.lbc` | 客户端实际读取的本地补丁 |

更改主程序或函数签名后，退出旧进程并重新执行 `just build`。演示运行期间只执行 `just patch` 或 `just patch-alt`，可保持进程和基线不变。

## 独立探测

建项前，在临时目录用 Lin 0.9.1 验证了一个只有 `Reward(level)` 的小程序。先让程序进入等待状态，再把函数体从 `level * 2 + 3` 改为 `level * 5 + 7`，生成编号为 91 的补丁。通过 `std.hot.LoadPatchFile` 加载后回滚，输入 4 的返回值依次为 11、27、11，累计余额依次为 111、138、149。进程和原生程序文件都没有更换。

## 可重复验证

执行 `just live-test`。脚本启动游戏，等游戏完成首次击败并发出就绪信号，再依次编译两份公式。每一份都写到该次测试专用的空目录。第一次加载后第二份直接覆盖当前补丁。脚本检查子进程退出状态，并在前后计算程序的 SHA-256。

Lin 0.9.1 和 0.10.0 在 Windows x64 上的实测结果一致。全程只用开局自带的一星风羽枭，4 次击败都来自第 1 波。

| 战斗帧 | 当前规则 | 命中伤害 | 本次奖励 | 累计金币 |
| ---: | --- | ---: | ---: | ---: |
| 191 | 原生 | 12 | 6 | 186 |
| 249 | 花期 #1 | 18 | 9 | 195 |
| 307 | 第二份公式 #2 | 25 | 12 | 207 |
| 394 | F6 回滚 | 12 | 6 | 213 |

[进程内断言](../src/validation/disk.lin)检查每次回调是否替换了两个函数、金币和战斗帧在切换瞬间是否不变，以及下一次击败的实际收支。[普通热更测试](../src/validation/hot.lin)还会核对怪物编号、位置、血量、再次加载、飞行中的伤害以及补丁缺失时的行为。

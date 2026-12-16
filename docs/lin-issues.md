# Lin 在 Windows 上的路径编码

**0.10.0 已修复。** 2026-12-16 对照官方 0.9.1 和 [0.10.0](https://github.com/mogud/lin/releases/tag/0.10.0)。命令行参数和文件路径分别验证，复测时保留相同的系统代码页。

## 复现环境

Windows x64，系统 ANSI 代码页为 936。两个版本的 `lin.exe` SHA-256 前 16 位依次为 `1c49bffad9de1204` 和 `cbf0427986ff2367`。

0.9.1 在有中文的目录中启动时，`std.os.Args()` 返回的字节与源文件中的 UTF-8 字面量不一致。把参数交给按 UTF-8 解码的 WIC 截图路径转换函数会生成错误的文件名。目录中包含当前代码页无法表示的字符时，按启动参数查找 `bloom.lbc` 也会失败。

## 最小复现

在空目录中保存下面的 `main.lin`。文件使用 UTF-8 编码。

```lin
import std.fs
import std.os

pub fun Main() -> I64 {
	let a = os.Args()[1]
	Println("len=" + I64ToString(a.Len()))
	for i in 0..a.Len() {
		Println(I64ToString(a.ByteAt(i) as I64))
	}
	Println("equal=" + I64ToString((a == "中") as I64))
	Println("UTF8 filename=" + I64ToString(fs.Exists("中.txt") as I64))
	Println("argv filename=" + I64ToString(fs.Exists(a + ".txt") as I64))
	0
}
```

在 PowerShell 中运行下列命令，假设 `lin` 已位于 PATH 中。

```powershell
Set-Content -LiteralPath '中.txt','🍄.txt' -Value 'test'
lin build main.lin -o args.exe
./args.exe '中'
./args.exe '🍄'
```

| 检查 | 0.9.1 | 0.10.0 |
| --- | --- | --- |
| “中”的参数字节 | 214、208 | 228、184、173 |
| 参数与源码中的“中”相等 | 0 | 1 |
| `fs.Exists("中.txt")` | 0 | 1 |
| `fs.Exists(a + ".txt")`，传“中” | 1 | 1 |
| “🍄”的参数字节 | 63、63 | 240、159、141、132 |
| `fs.Exists(a + ".txt")`，传“🍄” | 0 | 1 |

旧版里“中”的参数查找成功时，参数本身已是代码页 936 的字节。用源码字面量和超出该代码页的字符可以独立检查路径编码。

## 项目中的验证

- [入口](../src/main.lin) 已改用 `std.os.Args()`。保留 [GetModuleFileNameW](../src/platform/text.lin) 取得 EXE 的实际位置，即使从其他工作目录启动也能找到同目录补丁。
- [热更逻辑](../src/live/patch.lin) 用 `std.fs.ReadText` 计算文件指纹，由 `std.hot.LoadPatchFile` 加载补丁。已移除手写的 Windows 命令行解析与补丁读取代码。
- [`just live-test`](../scripts/live-test.ps1) 在含中文、空格和 🍄 的新目录内投递两份补丁。原生、补丁 1、补丁 2 和回滚后的实测伤害依次为 12、18、25、12。另从不同工作目录启动含 Unicode 路径的程序，`--hot-test`、`--demo-test`、`--smoke` 和 `--snapshot` 均通过。

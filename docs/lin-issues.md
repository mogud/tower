# Lin 0.9.1 在 Windows 上的路径编码

## 复现环境

Windows x64，系统 ANSI 代码页为 936。使用官方发布的 Lin 0.9.1，`lin.exe` 的 SHA-256 为 `1c49bffad9de12047b30fc2131334c22e3990cdb76b84f846082844877af1c5c`。

在有中文的目录中启动时，`std.os.Args()` 返回的字节与源文件中的 UTF-8 字面量不一致。把参数交给按 UTF-8 解码的 WIC 截图路径转换函数会生成错误的文件名。目录中包含当前代码页无法表示的字符时，按启动参数查找 `bloom.lbc` 也会失败。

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
Set-Content -LiteralPath '中.txt' -Value 'test'
lin build main.lin -o args.exe
./args.exe '中'
./args.exe '🍄'
```

| 检查 | 预期 | 实测 |
| --- | --- | --- |
| “中”的参数字节 | UTF-8，228、184、173 | 214、208 |
| 参数与源码中的“中”相等 | 1 | 0 |
| `fs.Exists("中.txt")` | 1 | 0 |
| `fs.Exists(a + ".txt")` | 1 | 1 |
| “🍄”的参数字节 | UTF-8，240、159、141、132 | 63、63 |

这组现象与当前进程使用窄字符参数和文件路径一致。其他系统代码页上的结果可能不同。

## 本项目的处理

- [src/platform/text.lin](../src/platform/text.lin) 通过 `GetCommandLineW`、`CommandLineToArgvW` 和 `GetModuleFileNameW` 读取 Unicode 参数和可执行文件位置，在边界统一转换为 UTF-8。
- [src/platform/files.lin](../src/platform/files.lin) 使用 `CreateFileW` 与 `ReadFile` 按原始字节读取补丁。[src/live/patch.lin](../src/live/patch.lin) 将字节提交给 `std.hot.LoadPatch`，沿用 Lin 的基线检查与函数替换。
- [src/platform/text_test.lin](../src/platform/text_test.lin) 验证中文、空格和代理对的往返转换。把便携包解压到含“苔光 🍄 游戏”的目录后，从另一个工作目录运行 `--hot-test`、`--demo-test`、`--smoke` 和中文路径的 `--snapshot` 均通过。

本项目只在客户端处理路径，不改动 Lin 源码或发布文件。其他已知的图形开发问题可参见 [UI 示例的问题记录](https://github.com/mogud/ui/blob/main/docs/lin-issues.md)。

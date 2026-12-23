set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-Command"]

version := "0.20.2"
sha256 := "b29138ff63e0eac49ac943854169b624d8acdbabae996ff02a15f6b72a025c7b"
local_lin := "./.lin/bin/lin.exe"
lin := if path_exists(local_lin) == "true" { local_lin } else { "lin" }
app := "./.lin/bin/tower.exe"

default:
    @just --list

# 安装官方 Windows x64 工具链到本项目，不改系统 PATH
[windows]
setup:
    @$ErrorActionPreference = 'Stop'; \
    $pkg = 'lin-{{version}}-windows-x86_64'; \
    $zip = ".lin/tmp/$pkg.zip"; $stage = ".lin/tmp/sdk/$pkg"; \
    New-Item -ItemType Directory -Force -Path .lin/bin,.lin/tmp/sdk | Out-Null; \
    $sha = [System.Security.Cryptography.SHA256]::Create(); \
    $digest = { [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $zip).Path))).Replace('-', '') }; \
    if (!(Test-Path -LiteralPath $zip) -or (& $digest) -ne '{{sha256}}') { \
        $url = "https://github.com/linlang-dev/lin/releases/download/{{version}}/$pkg.zip"; \
        curl.exe -fSL --retry 2 -o $zip $url; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } \
    }; \
    if ((& $digest) -ne '{{sha256}}') { throw 'Lin release SHA-256 mismatch' }; \
    $sha.Dispose(); tar.exe -xf $zip -C .lin/tmp/sdk; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; \
    foreach ($dir in @('core', 'std', 'runtime')) { Copy-Item -LiteralPath "$stage/$dir" -Destination .lin -Recurse -Force }; \
    Copy-Item -LiteralPath "$stage/bin/lin.exe" -Destination .lin/bin/lin.exe -Force; \
    & './.lin/bin/lin.exe' version

# 按 Lin 官方格式整理全部模块
[windows]
fmt:
    @Get-ChildItem -LiteralPath src,rules -File -Recurse -Filter '*.lin' | ForEach-Object { & '{{lin}}' fmt -w $_.FullName; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }

check:
    {{lin}} check --deny-warnings

test *args="src/...":
    {{lin}} test {{args}}

# 编译原生程序并写入对应的热更基线
baseline:
    @New-Item -ItemType Directory -Force -Path .lin/bin | Out-Null
    {{lin}} build --hot-update --emit-meta .lin/bin/tower.linmeta -o {{app}}

# 从副本生成演示补丁，工作目录的规则始终保持原样
patch:
    @& ./scripts/make-patch.ps1 -Compiler '{{lin}}'

# 配合 watch 使用，换成另一份公式，直接从第一份补丁切到第二份
patch-alt:
    @& ./scripts/make-patch.ps1 -Compiler '{{lin}}' -Source './tests/alternate.lin.in' -PatchId 2

build: baseline patch

run: build
    {{app}}

demo: build
    {{app}} --demo

# 启动时记住现有补丁，后续仅加载改动过的文件
watch: build
    {{app}} --watch

# 记录同一场战斗中的命中、结算、回滚和再次加载
hot-test: build
    {{app}} --hot-test

# 待游戏进程发出就绪信号，分别编译并依次投递两种公式
live-test: baseline
    @& ./scripts/live-test.ps1 -Compiler '{{lin}}'

demo-test: build
    {{app}} --demo-test

simulate: build
    {{app}} --simulate

smoke: build
    {{app}} --smoke

preview: build
    @New-Item -ItemType Directory -Force -Path docs | Out-Null
    {{app}} --snapshot docs/preview.png bloom
    {{app}} --snapshot docs/hot-update.png patch

# 便携包只包含彼此匹配的原生程序和花期补丁
[windows]
package: hot-test
    tar.exe -a -cf .lin/tower-windows-x64.zip -C .lin/bin tower.exe bloom.lbc

verify: check test hot-test live-test simulate demo-test smoke

# Warcraft3-Linux

面向 **Linux 桌面、无头云服务器与 Docker/K8s 容器**的开源《魔兽争霸 III》(1.20e–1.27b) 运行时与自动化测试启动器套件（MIT 开源协议，**零闭源游戏资产**，采用 BYOC 自带客户端一键挂载架构，原生联动 [`YDWE-Linux`](https://github.com/linqi88/YDWE-Linux)）。

## 为什么需要 `Warcraft3-Linux`？

在 Linux（尤其是纯 64 位云服务器与受限 Docker/K8s 容器）上直接运行 32 位 `War3.exe` 1.27a 会遇到四大经典阻断问题，本仓库已在用户态将其全部自动化打穿：

1. **云容器 32 位 `SYS_socketcall` `seccomp` 拦截**：传统多架构 `wine32:i386` 依赖 32 位 `IA-32` 系统调用，在云沙盒/容器中初始化 Winsock 时即触发 `EPERM` 崩溃。`./war3-linux setup --install-wow64` 一键部署便携版 **Wine 11.23 New WoW64 (`amd64-wow64`)**，通过用户态 `wow64cpu.dll` 段切换将 32 位 PE 指令全部转为 **100% 纯 64 位 Linux 系统调用**，无需任何 `:i386` 系统包或特权容器。
2. **首次启动 `Movies\TutorialIn.mpq` DirectShow 空指针崩溃 (`0xC0000005`)**：自动注入 `HKCU\...\Warcraft III\Misc\seenintromovie = 1`，直接进入 3D 主菜单或目标测试地图。
3. **简中版 1.27a 在英文 / `C.UTF-8` Linux 服务器弹出“特定语言版本 Windows”模态框阻塞**：自动向 Wine 注册表写入 `CP936 / LCID 0804` 区域键值并软链宿主机 CJK 中文字体。
4. **魔兽 `-loadfile` 54 字符路径缓冲区硬上限与后台 `wineserver` 管道挂起**：`./war3-linux run <任意深层/中文/空格路径地图.w3x>` 自动暂存至 `Maps\Test\WorldEditTestMap.w3x`（仅 30 字符），支持无头 `Xvfb` OpenGL 3D 渲染、`--screenshot` 实时帧截图抓取，并在 `--timeout` 到期后自动回收 `wineserver`。

## 快速开始

### 1. 安装 Linux 基础运行依赖（Ubuntu / Debian）

```bash
make install-deps
```

### 2. 部署 Wine 11.23 New WoW64 运行环境与兼容性注册表

```bash
./war3-linux setup --install-wow64 --renderer OpenGL --resolution 1024x768 --mute
```

### 3. 挂载你的 Warcraft III 1.27a 客户端（支持三种方式）

```bash
# 方式 A：直接软链挂载本地已解压的 1.27a 客户端目录
./war3-linux import "/path/to/Warcraft III Frozen Throne"

# 方式 B：直接导入本地 .rar / .tar.zst / .tar.gz / .zip 客户端压缩包（自动解压并校验 PE 版本 1.27.0.52240 与 4 个核心 MPQ）
./war3-linux import "/path/to/冰封王座_1.27适合KK平台使用.rar"

# 方式 C：从你自己的 GitHub 私有仓库 Release 一键拉取 1.27a 压缩包并挂载（支持已登录的 gh CLI 或 GITHUB_TOKEN）
export GITHUB_TOKEN="ghp_xxx"
./war3-linux fetch-release --repo "<你的用户名>/<你的私有客户端仓库>" --tag v1.27a
```

### 4. 启动魔兽 / 无头实机测试地图 / 截图 / 联动 `YDWE-Linux`

```bash
# 检查运行环境与客户端挂载健康度
./war3-linux doctor

# 在桌面或无头 Xvfb 下直接拉起魔兽并进入指定地图（支持定时退出与实时 X11 3D 画面截图）
./war3-linux run "/path/to/MyMap.w3x" --xvfb --opengl --window --timeout 15 --screenshot ./ingame.png

# 拉起原版 WorldEdit 地图编辑器（已自动跳过首次启动 EULA 弹窗）
./war3-linux worldedit

# 一键将当前客户端与 Wine 11.23 New WoW64 运行时绑定至 YDWE-Linux
./war3-linux bind-ydwe "/path/to/YDWE-Linux"
```

### 5. Docker 无头容器构建与运行

```bash
docker build -t warcraft3-linux:1.27a -f docker/Dockerfile .
docker run --rm -v "/path/to/Warcraft III Frozen Throne:/war3-client:ro" warcraft3-linux:1.27a doctor
```

## 开源合规声明

本仓库仅包含原创的 Linux 启动器脚本、Wine New WoW64 自动化配置、PE/MPQ 头部只读校验器、X11 截图转换器与 Docker 构建文件，遵循 [**MIT License**](./LICENSE) 开源发布，**不包含任何暴雪娱乐（Blizzard Entertainment）受版权保护的可执行文件、动态库或 MPQ 游戏资产**。Warcraft III 为 Blizzard Entertainment, Inc. 的商标。

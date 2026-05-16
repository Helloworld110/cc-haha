# 离线构建指南

本文档说明如何构建 Claude Code Haha 的离线安装包，适用于 Windows 和 Linux 系统。

## 快速开始

### Windows

1. **安装构建依赖**
   - Visual Studio 2022 Build Tools（含 C++ 工作负载）
   - Rust: https://rustup.rs
   - Bun: https://bun.sh

2. **运行构建**
   ```powershell
   cd cc-haha
   .\scripts\build-offline.ps1
   ```

3. **构建产物**
   - MSI 安装包: `desktop\build-artifacts\windows-x64\`
   - 文件名格式: `Claude-Code-Haha_<版本号>_windows_x64_msi.msi`

### Linux

1. **安装构建依赖**
   ```bash
   # Ubuntu/Debian
   sudo apt-get install build-essential libgtk-3-dev libwebkit2gtk-4.1-dev

   # 安装 Rust 和 Bun
   curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
   curl -fsSL https://bun.sh/install | bash
   ```

2. **运行构建**
   ```bash
   cd cc-haha
   chmod +x scripts/build-offline.sh desktop/scripts/build-linux-x64.sh
   ./scripts/build-offline.sh --platform linux
   ```

3. **构建产物**
   - AppImage: `desktop\build-artifacts\linux-x64\`
   - 文件名格式: `claude-code-haha_<版本号>_amd64.AppImage`

## 详细构建步骤

### 方式一：使用一键构建脚本

#### Linux/macOS
```bash
# 构建所有平台（Linux 主机）
./scripts/build-offline.sh --platform linux

# 构建所有平台（macOS 主机）
./scripts/build-offline.sh --platform all

# Windows 构建需在 Windows 上执行
```

#### Windows PowerShell
```powershell
# 构建 Windows 包
.\scripts\build-offline.ps1

# 指定平台
.\scripts\build-offline.ps1 windows
```

### 方式二：分步构建

#### Linux
```bash
# 1. 安装依赖
bun install
cd desktop && bun install && cd ..

# 2. 运行构建脚本
chmod +x desktop/scripts/build-linux-x64.sh
cd desktop
./scripts/build-linux-x64.sh
```

#### Windows
```powershell
# 1. 安装依赖
bun install
cd desktop
bun install

# 2. 运行构建脚本
powershell -ExecutionPolicy Bypass -File .\scripts\build-windows-x64.ps1
```

### 方式三：离线环境构建

如果你需要在完全离线的环境中构建：

1. **先在有网络的环境打包依赖**
   ```bash
   # Linux/macOS
   chmod +x scripts/package-offline-deps.sh
   ./scripts/package-offline-deps.sh

   # Windows
   .\scripts\package-offline-deps.ps1
   ```

2. **将离线包传输到目标机器**
   - Linux: `cc-haha-offline-YYYYMMDD.tar.gz`
   - Windows: `cc-haha-offline-YYYYMMDD.zip`

3. **在目标机器上**
   ```bash
   # Linux 解压并安装
   tar -xzf cc-haha-offline-YYYYMMDD.tar.gz
   cd cc-haha
   ./offline-packages/install-deps.sh

   # Windows 解压并安装
   tar -xzf cc-haha-offline-YYYYMMDD.zip
   cd cc-haha
   .\offline-packages\install-deps.bat
   ```

4. **构建**
   ```bash
   # Linux
   ./scripts/build-offline.sh --platform linux

   # Windows
   .\scripts\build-offline.ps1
   ```

## 构建产物

### Windows
| 类型 | 路径 | 说明 |
|------|------|------|
| MSI 安装包 | `build-artifacts/windows-x64/*.msi` | 推荐安装方式 |
| 构建信息 | `build-artifacts/windows-x64/BUILD_INFO.txt` | 构建详情 |

### Linux
| 类型 | 路径 | 说明 |
|------|------|------|
| AppImage | `build-artifacts/linux-x64/*.AppImage` | 便携式可执行文件 |
| 构建信息 | `build-artifacts/linux-x64/BUILD_INFO.txt` | 构建详情 |

## 常见问题

### Q: 构建时报错 "Missing required command: xxx"

**A:** 确保已安装所有构建依赖：
- Rust (`rustc`, `cargo`)
- Bun (`bun`)
- Linux 额外需要: `gcc`/`clang`, `libgtk-3-dev`, `libwebkit2gtk-4.1-dev`

### Q: Windows 构建失败 "Could not find vswhere.exe"

**A:** 安装 Visual Studio 2022 Build Tools，确保勾选 "Desktop development with C++" 工作负载。

### Q: Linux AppImage 无法运行

**A:** 确保 WebKit2GTK 已安装：
```bash
# Ubuntu/Debian
sudo apt-get install libwebkit2gtk-4.1-dev

# Fedora
sudo dnf install webkit2gtk4.1-devel
```

### Q: 如何只构建不安装依赖？

**A:** 设置环境变量 `SKIP_INSTALL=1`：
```bash
SKIP_INSTALL=1 ./scripts/build-offline.sh --platform linux
```

### Q: 如何查看构建进度？

**A:** 构建脚本会输出详细日志。主要步骤包括：
1. 安装依赖 (`bun install`)
2. 清理旧构建 (`rm -rf dist`)
3. 构建前端 (`vite build`)
4. 构建 sidecar (`build:sidecars`)
5. 构建 Tauri 应用 (`tauri build`)

## 环境变量

| 变量 | 说明 | 默认值 |
|------|------|--------|
| `SKIP_INSTALL` | 跳过依赖安装 | `0` |
| `OPEN_OUTPUT` | 构建完成后打开输出目录 | `0` |
| `PRESERVE_TAURI_TARGET` | 保留 Rust 编译缓存 | `0` |
| `TAURI_SIGNING_PRIVATE_KEY` | Tauri 签名私钥 | 未设置（跳过签名） |

## 技术细节

- **前端构建**: Vite + TypeScript
- **桌面框架**: Tauri 2
- **原生代码**: Rust
- **包格式**:
  - Windows: MSI
  - Linux: AppImage
  - macOS: DMG（需要 macOS 主机）

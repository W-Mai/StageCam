<div align="center">

<img src="docs/icon.png" alt="StageCam 应用图标" width="128" />

# StageCam

**把你的 iPhone 变成 macOS 上的悬浮微距演示相机。**

专为硬件演示、实机录屏、代码直播与桌面特写打造的原生 SwiftUI 小工具 —— 基于 macOS 标准 **连续互通相机（Continuity Camera）**，零第三方依赖，开箱即用。

[![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift 6](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://swift.org/)
[![零外部依赖](https://img.shields.io/badge/%E4%BE%9D%E8%B5%96-0-10B981)](#)
[![License: MIT](https://img.shields.io/badge/License-MIT-3B82F6)](LICENSE)

[English](README.md) · [简体中文](README.zh-CN.md)

<br />

<img src="docs/screenshots/stagecam-hud.png" alt="StageCam 悬浮控制栏界面" width="680" />

</div>

---

## 为什么做 StageCam？

在 Mac 上录单片机 / 开发板实拍、手机 App 演示或桌面产品特写时，系统自带的 QuickTime 窗口既不能置顶、边框又厚，切一下 IDE 窗口相机就被盖住；想要放大看清一块小屏幕、锁定曝光防闪烁，更是非常麻烦。

**StageCam** 把演示相机做到极致克制：按 macOS 原生标准直连你的 **iPhone 连续互通相机**（手机端无需装任何 App），默认**全局悬浮置顶**（跨桌面与全屏应用可见），鼠标移开即**自动隐藏全部控制栏**，录屏画面干净无干扰。

---

## 核心特性

| 功能 | 体验亮点 |
| :--- | :--- |
| **原生直连 iPhone 相机** | 基于 macOS 标准 `AVFoundation` 发现机制，自动优先连接 iPhone 连续互通相机，同时兼容桌上视角（Desk View）、外接采集卡与 Mac 内置摄像头。 |
| **全空间悬浮置顶** | 默认窗口置顶（`⌘P` 随时开关），跨越所有桌面空间与全屏窗口，无边框透明标题栏，像画中画一样贴在 IDE 或 PPT 上。 |
| **悬停显隐毛玻璃 HUD** | 鼠标移入时平滑浮现控制条，移出后完全隐身只留纯净画面；也可以用 `⌘H` 一键常驻显示。 |
| **顺滑变焦与平移** | 支持滑块、双指捏合、滚轮以及 `1.0× / 1.5× / 2.0× / 3.0× / 5.0×` 快捷焦段；放大后可拖拽平移画面，双击一键复位。 |
| **点按对焦 & 曝光锁定** | 点击画面任意位置精准对焦测光，按下 `⌘L` 锁定 AE/AF，拍高亮小屏再也不会忽明忽暗。 |
| **秒切镜头与分辨率** | 顶部菜单或 `⌘T` 快速切换 iPhone / 桌上视角 / Mac 镜头，自由选择分辨率与帧率（如 `1080p·60`）。 |
| **演示级实用工具** | 支持 90° 旋转（`⌘R`）、水平镜像（`⌘M`）、铺满/适应画面、**一键定格画面（`Space`）**方便讲解细节，以及 **保存高清截图到桌面（`⌘S`）**。 |

---

## 实际录屏效果

悬浮在代码编辑器与调试工具上方，鼠标移开后工具栏自动隐身，零干扰展示真实 ESP32-C3 小屏联动：

<div align="center">
  <img src="docs/screenshots/stagecam-in-action.png" alt="StageCam 在真实代码演示中的置顶效果" width="880" />
</div>

---

## 快捷键一览

| 快捷键 | 功能 |
| :--- | :--- |
| `⌘T` | 切换镜头 / 相机设备 |
| `⌘+` / `⌘-` | 放大 / 缩小画面 |
| `⌘0` | 重置缩放与画面位置 |
| `⌘R` | 顺时针旋转 90° |
| `⌘M` | 水平镜像翻转 |
| `⌘L` | 锁定 / 解锁自动曝光与对焦（AE/AF） |
| `Space` | 定格 / 恢复实时画面 |
| `⌘S` | 保存当前画面截图到桌面 |
| `⌘P` | 开启 / 关闭窗口置顶 |
| `⌘H` | 常驻显示 / 自动隐藏工具栏 |

---

## 安装与构建

### 直接下载发行版（macOS 14+）

前往 [GitHub Releases](../../releases) 下载最新的 `.dmg` 或 `.zip`，将 `StageCam.app` 拖入「应用程序」文件夹即可。

> **首次打开提示**：发行包采用本地签名（ad-hoc），如果 macOS 提示无法验证开发者，右键 `StageCam.app` 选择「打开」，或在终端执行：
> ```bash
> xattr -dr com.apple.quarantine /Applications/StageCam.app
> ```

### 从源码构建

需要 **macOS 14.0+** 和 **Xcode / Swift 6.0+**，无需安装任何第三方依赖：

```bash
git clone https://github.com/W-Mai/StageCam.git
cd StageCam
./build-app.sh
open StageCam.app
```

如需同时打包 `.zip` 与 `.dmg` 发行产物（输出至 `dist/`）：

```bash
VERSION=1.0.0 ./build-app.sh --package
```

---

## 连续互通相机连接提示

1. 确保 Mac 与 iPhone 登录同一 Apple ID，并开启 Wi-Fi 与蓝牙（或直接用数据线连接获得最低延迟）。
2. 在 iPhone 上开启：**设置 → 通用 → 隔空播放与接力 → 连续互通相机**。
3. 打开 **StageCam** 并授予相机权限，即可自动识别并接入 iPhone 画面。

---

## 开源协议

[MIT](LICENSE)

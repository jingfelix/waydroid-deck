# Waydroid / Android TV on Steam Deck

在 Steam Deck 上用 podman 跑 Android TV（或普通版 Android），直接从 Steam 库启动，用手柄操作。不改 SteamOS 的系统程序，数据放在系统更新不会动的位置。

> **最省事的用法：把这个仓库交给你的 coding agent，让它帮你配置。** 比如对它说：
>
> > 读一下这个仓库的 README，通过 `ssh deck@<Deck 的地址>` 帮我装好 Android TV，做到能从 Steam 库里直接启动。严格遵守「给 agent 的说明」和「不要改掉的地方」。
>
> 想自己动手，照下面「安装」一节做就行。

## 有什么

| | Android TV | 普通版 Waydroid |
|---|---|---|
| 系统 | Android TV 16（LineageOS 23.0） | LineageOS 23.2 |
| 操作方式 | 手柄 | 触摸 |
| 镜像 | `localhost/waydroid-deck-tv:1` | `localhost/waydroid-deck:2` |
| 数据目录 | `/opt/waydroid/data-tv` | `/opt/waydroid/data` |

两个共用同一套脚本，同一时间只能开一个。TV 版构建时要用到普通版镜像里的一个文件，所以普通版一定要先装。

已经能用的：Google TV 桌面、Google Play、VP9 和 AV1 硬件解码、多个手柄随时插拔、跟随外接显示器分辨率、Steam 性能监控、arm64 应用转译。

### 测试情况

只在一台 Deck 上完整跑过：SteamOS 3.9.10、podman 6.0.2。下面这些**没有验证过**：

- 4K 显示器，以及 Google TV 桌面在内屏 1280x800 上的排版。
- 1080p 视频长时间播放。上游有人报告画面底部可能出现一条细绿边。
- 普通版 Waydroid 在最近几次改动（视频解码、分辨率）之后的表现。
- 在一台全新的 Deck 上从头到尾照着本文安装。脚本是在开发过程中逐步改出来的。

## 安装

### 需要准备

- Deck 设过 `sudo` 密码（没设过就在桌面模式运行 `passwd`），用户名是默认的 `deck`，UID 是 1000。
- `/home` 分区至少空出 20 GB。
- 能访问 GitHub 和 Docker Hub。
- 远程安装的话，在 Deck 上开启 SSH：`sudo systemctl enable --now sshd`。

以下命令都在 Deck 上运行。

### 1. 放好文件

把本仓库放到 `~/waydroid-setup`，然后：

```bash
cd ~/waydroid-setup
mkdir -p ~/.local/bin ~/.local/share/applications
install -m 755 Waydroid Waydroid-TV ~/.local/bin/
install -m 755 waydroid.desktop waydroid-tv.desktop ~/.local/share/applications/
```

### 2. 安装脚本和普通版镜像

```bash
sudo bash install.sh
```

它会拉取上游镜像 `docker.io/supechicken/waydroid:lineage-23.2-20260519`，打好补丁，把脚本装进 `/opt/waydroid/bin`，并添加一条 sudo 规则。

- Deck 拉取太慢时，可以在别的机器上拉好，用 `podman save` 存成 `image.tar` 放到本目录，脚本会优先用它。
- 不想加 sudo 规则就用 `--no-sudo-rule`，但游戏模式里没法输密码，也就不能从 Steam 启动。

### 3. 构建 TV 版镜像

从 [上游 20260403 发布页](https://github.com/WayDroid-ATV/waydroid-androidtv-builds/releases/tag/20260403) 下载两个文件，校验后解压：

```bash
mkdir -p ~/waydroid-tv && cd ~/waydroid-tv
base=https://github.com/WayDroid-ATV/waydroid-androidtv-builds/releases/download/20260403
curl -fLO "$base/lineage-23.0-20260403-GAPPS-waydroid_tv_x86_64-system.zip"
curl -fLO "$base/lineage-23.0-20260403-MAINLINE-waydroid_tv_x86_64-vendor.zip"
sha256sum -c <<'EOF'
ddf5995f9104fe7164ad326def8bbed5cbf6340b55da5012e240b5855c44953b  lineage-23.0-20260403-GAPPS-waydroid_tv_x86_64-system.zip
8b8b176c7d3b34719889f3c891d86b98af8dbbb2f737a970e89302fa3d0cf077  lineage-23.0-20260403-MAINLINE-waydroid_tv_x86_64-vendor.zip
EOF
unzip '*system.zip' && unzip '*vendor.zip'
ls system.img vendor.img
sudo bash ~/waydroid-setup/install-tv.sh ~/waydroid-tv
```

看到 `TV image installed.` 就成功了，`~/waydroid-tv` 可以删掉。

### 4. 加进 Steam 库

Steam 要处于运行状态，不能用 root：

```bash
export DISPLAY=:0
steamos-add-to-steam ~/.local/share/applications/waydroid-tv.desktop
steamos-add-to-steam ~/.local/share/applications/waydroid.desktop    # 可选
```

然后在 Steam 库的「非 Steam 游戏」里启动 **Android TV**。

### 5. 首次启动后

- **Google TV 桌面**：设置 → Waydroid 选项 → 打开「Google TV 模式」，退出再进。
- **方向键时灵时不灵**：Gboard 在后台运行时会吞掉手柄的方向键。禁用它，换成自带的电视键盘（没有中文拼音）：

  ```bash
  adb connect 127.0.0.1:5555
  adb shell ime enable com.android.inputmethod.leanback/.service.LeanbackImeService
  adb shell ime set com.android.inputmethod.leanback/.service.LeanbackImeService
  adb shell pm disable-user com.google.android.inputmethod.latin
  ```

  恢复用 `adb shell pm enable com.google.android.inputmethod.latin`。Deck 上没有 `adb` 的话，从同一 Tailscale 网络的电脑连接 Deck 的地址。

## 日常使用

### 手柄按键

| 手柄 | Android |
|---|---|
| 方向键、左摇杆 | 移动焦点 |
| A、Start、按下 L3 / R3 | 确定 |
| B、Select | 返回 |
| X / Y | 删除 / 空格 |

Steam 键会被 Steam 自己拿走，不会传进 Android。

Steam 会给每个手柄建一个虚拟手柄，`loop-nodes.py pads` 每秒同步一次，全部传进 TV 版。蓝牙手柄可以中途连接或断开。

### 分辨率

启动时按 Steam 当前给它的分辨率渲染：内屏是 1280x800，外接显示器跟着变，不设上限。

- 只在启动时读一次，**开着的时候插拔显示器，要退出重进**。
- 接了 4K 却只有 1080p，在 Steam 里这个应用的「属性」中把游戏分辨率改成「原生」。
- 可以用环境变量 `WAYDROID_WIDTH`、`WAYDROID_HEIGHT` 和 `WAYDROID_FPS`（默认 60）指定。

### 装应用

TV 运行时用 `adb install xxx.apk`。优先选支持 Android TV 或遥控器、并且是 x86_64 的版本；arm64 的一般也能跑，但会慢一些。Netflix、Disney+ 这类需要版权保护认证的应用，别指望高清。

### 命令

```bash
sudo /opt/waydroid/bin/waydroid-ctl --tv stop         # 停止
sudo /opt/waydroid/bin/waydroid-ctl --tv wait         # 等到启动完成
sudo /opt/waydroid/bin/waydroid-ctl --tv logs         # 容器日志和 logcat
sudo /opt/waydroid/bin/waydroid-ctl --tv status
cat ~/.local/state/waydroid-session.log               # 启动脚本和 gamescope 的日志
```

操作普通版时去掉 `--tv`。

## 安全

- **adb 没有验证。** 它只监听本机和 Tailscale 地址，不对 Wi-Fi 开放，但能访问你 Tailscale 上这台 Deck 的人，都能在 Android 运行时控制它。不需要的话，删掉 `waydroid-ctl` 里 `ts=` 开头和下一行。
- **容器以 root 运行**，但只给了必需的权限：没有 `--privileged`，`/sys` 和 sysrq 只读，不能直接读写硬盘设备，只能写自己的数据目录。启动时会先检查这些限制，不符合就拒绝启动。
- 容器和 Deck 共用一个内核，隔离不是绝对的，来路不明的 APK 别随便装。
- sudo 规则只放行 `/opt/waydroid/bin/waydroid-ctl`。这个目录必须归 root 所有，否则等于把 root 权限送给普通用户。

## 工作原理

```
Steam 库
└─ Waydroid-TV → waydroid-session --tv     （普通用户）
   └─ 嵌套的 gamescope，提供 Wayland 窗口
      └─ sudo waydroid-ctl --tv start      （root）
         ├─ podman 容器：Android
         └─ loop-nodes.py：创建设备节点，同步手柄
```

关掉窗口，容器就会停止。

| 文件 | 作用 |
|---|---|
| `install.sh` | 安装脚本、sudo 规则，构建普通版镜像 |
| `install-tv.sh` | 用上游的 `system.img` 和 `vendor.img` 构建 TV 版镜像 |
| `Containerfile` | 普通版镜像的构建描述 |
| `patch-init.py` | 修改 init，让它碰不到主机的 sysrq |
| `tv-entry.sh` | TV 镜像的启动入口 |
| `waydroid-session` | Steam 启动的入口，管分辨率和窗口 |
| `waydroid-ctl` | 启停容器，管权限和设备 |
| `loop-nodes.py` | 创建 loop、显卡、解码等设备节点，同步手柄 |
| `ethernet-config.py` | 首次启动前写好 TV 版的静态 IP |
| `Waydroid`、`Waydroid-TV`、`*.desktop` | Steam 快捷方式 |

### 对镜像改了什么

两个镜像都不从零编译，只在上游成品上改几处：

- `init` 里的 `/proc/sysrq-trigger` 换成等长的 `/dev/sysrq-disabled`。
- `/etc` 从链接换成空的真实目录，并补上 `/.dockerenv`。
- 仅 TV 版：上游没有支持在容器里运行，所以从普通版镜像拿来预启动程序 `waydroid-preinit`，再加上入口 `tv-entry.sh`。

### 对 Deck 改了什么

| 位置 | 内容 |
|---|---|
| `/opt/waydroid/` | 镜像、脚本和 Android 数据，实际在 home 分区 |
| `/etc/sudoers.d/zz-waydroid` | sudo 规则 |
| `/etc/atomic-update.conf.d/waydroid.conf` | 让上面那条规则在系统更新后保留 |
| `~/.local/bin`、`~/.local/share/applications` | 启动命令和快捷方式 |
| `~/.cache/waydroid/gamescope` | gamescope 副本，每次启动重新生成 |
| `~/.local/state/waydroid-session.log` | 日志 |

## 不要改掉的地方

每一条都是踩过的坑：

- **不要用 `--privileged`。** Android 启动失败时会通过 sysrq 杀掉主机所有进程，表现为整台 Deck 黑屏。
- **镜像里的 `/etc` 必须是真实目录。** 预启动程序会清空它，若是链接就会删掉 Android 自己的配置。
- **不要提前创建 `/dev/input`。** init 会去打开里面的管道并永远卡住。
- **容器必须有 `/dev/dma_heap/system`。** 缺了它，视频解码器收到的数据是坏的：花屏、绿屏，还会让 Deck 的显卡解码单元卡死复位（内核日志里的 `vcn_dec_0 timeout`）。看着像驱动问题，其实不是。它的主设备号是动态的，不能写死。
- **嵌套 gamescope 必须用不带 capability 的副本。** 否则 Steam 的性能监控会反复崩溃。
- **这份副本还必须去掉 msgsnd 上报。** 否则两层 gamescope 的帧时间混在一起，监控帧数会乱跳。
- **`/opt/waydroid/bin/gapps.rc` 要保留。** 它负责切换两套桌面，由 `install-tv.sh` 从镜像里取出、去掉强制 1080p 后生成，启动时盖掉镜像自带的那份。
- **Google TV 模式只能在设置里开。** 从启动参数传 `ro.waydroid.google_tv_mode` 没用，它会被 `/data/misc/waydroid_settings` 这套设置覆盖。

## 给 agent 的说明

1. **动手前先看，再问。** 确认 `/opt` 挂在 home 分区（`findmnt /opt`）、`/home` 空间够、`/dev/dma_heap/system` 存在、`/proc/devices` 里有 binder。`/opt/waydroid` 已经存在时不要覆盖或删除，里面可能有用户的账号和数据。
2. **sudo 密码**由用户自己输入，或在用户明确同意后从标准输入传给 `sudo -S`。不要写进文件、日志或命令行参数。
3. **改 Steam 快捷方式前先备份** `~/.local/share/Steam/userdata/*/config/shortcuts.vdf`。
4. **按顺序执行「安装」的五步**，每步看到成功输出再继续。校验值或 init 指纹不对就停下来告诉用户，**不要跳过校验**。
5. **每次重启 Android 都会打断用户**，先确认没有在播放内容，把要验证的事攒到一次做完。
6. **改运行脚本不用重建镜像**：改完后以 root 身份、`root:root` 属主装到 `/opt/waydroid/bin/`，再重启 Android。
7. **不要把 adb 或其他端口开放到 Wi-Fi**，除非用户明确要求。

装完后逐项验证：

```bash
sudo /opt/waydroid/bin/waydroid-ctl --tv wait          # 应输出 boot completed
grep ^size ~/.local/state/waydroid-session.log         # 应等于当前屏幕分辨率
adb shell wm size
adb shell ls /dev/input                                # 每个手柄对应一个 eventN
adb shell ls -l /dev/dma_heap/system
sudo dmesg | grep -i vcn                               # 播放视频后不应出现 timeout 或 reset
```

再请用户亲自确认三件事：手柄能用、视频不花屏、有声音。

### 常见问题

| 现象 | 先查 |
|---|---|
| 点启动后直接退出 | `~/.local/state/waydroid-session.log`，以及 sudo 规则是否还在 |
| `preflight: ... refusing to start` | 安全检查没过，查 podman 参数，不要删掉检查 |
| 卡在启动画面 | `waydroid-ctl --tv logs`，是否有人提前创建了 `/dev/input` |
| 花屏、绿屏 | 容器内是否有 `/dev/dma_heap/system` |
| 方向键失灵 | Gboard 是否又被启用 |
| 某个手柄没反应 | `/proc/bus/input/devices` 里有没有对应的 `Product=11ff` 设备 |

### 升级上游版本

镜像 ID、init 指纹和下载地址都写死在 `install.sh`、`install-tv.sh`、`Containerfile` 里。换新版时先确认 `patch-init.py` 的改动仍然适用，再更新这些值。

## 卸载

**会删掉 Android 里的所有账号和数据。** 先退出 Android，再运行：

```bash
sudo /opt/waydroid/bin/waydroid-ctl stop
sudo podman --root /opt/waydroid/storage --runroot /run/waydroid-podman/run --tmpdir /run/waydroid-podman/tmp rmi -af
sudo rm -rf --one-file-system /opt/waydroid
sudo rm -f /etc/sudoers.d/zz-waydroid /etc/atomic-update.conf.d/waydroid.conf
rm -rf ~/.cache/waydroid ~/.local/state/waydroid-session.log
rm -f ~/.local/bin/Waydroid ~/.local/bin/Waydroid-TV ~/.local/share/applications/waydroid{,-tv}.desktop
```

最后在 Steam 库里删除快捷方式。

## 来源

本仓库只包含脚本，不包含 Android 镜像或 Google 应用。镜像来自 [WayDroid-ATV](https://github.com/WayDroid-ATV)：[waydroid-docker-builds](https://github.com/WayDroid-ATV/waydroid-docker-builds) 和 [waydroid-androidtv-builds](https://github.com/WayDroid-ATV/waydroid-androidtv-builds)。

## 许可证

[GPL-3.0](LICENSE)，与 WayDroid-ATV 的主要仓库一致。它只适用于本仓库的脚本和文档，Android 镜像和 Google 应用各有自己的授权条款。

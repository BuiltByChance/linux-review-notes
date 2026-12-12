# 02 · 从 Ubuntu 镜像到可用的系统

> 对应目录 `002` 的 004–008。按实际动手顺序，先准备镜像，再安装、检查和配置。安装目标是独立的练习虚拟机。

<a id="s1"></a>

## 008、004　先决定下载什么

课程标题里的 Ubuntu 20.04 LTS 于 2020 年 4 月发布，**标准安全维护已于 2025 年 5 月结束**。Ubuntu Pro 有另外的扩展维护安排。新建练习机可以选仍在标准维护期内的 LTS，例如 24.04 LTS。需要对照旧界面时，可保留隔离的旧版练习机。维护日期以 [Ubuntu 发布周期表](https://ubuntu.com/about/release-cycle) 为准。

| 下载前的选择 | 如何判断 |
| --- | --- |
| Desktop 还是 Server | 需要练图形终端、桌面交互，选 Desktop。侧重无桌面管理，可选 Server |
| `amd64` 还是 `arm64` | 核对虚拟化平台能提供给来宾的 CPU 架构。常见 Intel、AMD 64 位 PC 一般用 `amd64` |
| 下载位置 | 到 [Ubuntu Desktop](https://ubuntu.com/download/desktop) 或 [Ubuntu Server](https://ubuntu.com/download/server) 选择版本，保留完整 ISO 文件 |
| 下载是否可信 | 核对来源、校验清单的签名和文件摘要，三者解决的问题不同 |

### 做一次校验

从同一发行目录取得 ISO、`SHA256SUMS` 和 `SHA256SUMS.gpg`。如果已经按 [Ubuntu 官方校验教程](https://ubuntu.com/tutorials/how-to-verify-ubuntu) 独立核验并导入对应的镜像签名公钥，在存放这些文件的 Linux 目录中执行下列命令。

```bash
gpg --verify SHA256SUMS.gpg SHA256SUMS &&
  sha256sum --check --ignore-missing SHA256SUMS
```

签名验证用来确认校验清单来自所信任的发布方。摘要比较用来判断本地文件与清单是否一致。只核对从同一未知来源拿到的两个文件，无法证明发布方身份。

`--ignore-missing` 允许只下载清单中的一个镜像。**必须看到所选 ISO 的完整文件名和成功结果**，其他文件通过不能代替它。遇到未知公钥、指纹不符或摘要不相同，先停止安装并复查来源。

Windows 上也可以在下载目录打开 PowerShell，先计算本地摘要，与已验证的清单逐字比较。

```powershell
Get-ChildItem -File -Filter 'ubuntu-*.iso' | Get-FileHash -Algorithm SHA256
```

<a id="s2"></a>

## 004　把系统装在正确的盘上

1. **开机前**　确认这台新虚拟机只接入了准备好的空白虚拟磁盘和安装 ISO。记下虚拟磁盘的容量。
2. **进入安装器**　选择语言、键盘和网络。键盘布局可用标点、斜杠和数字试打。试用模式允许先检查显示和输入设备。
3. **选目标盘**　核对磁盘个数和容量。仅在确认目标是可丢弃的空白虚拟盘时使用自动分区或清空目标盘的选项。出现陌生磁盘或已有分区时，先返回检查。
4. **设账户与时区**　给机器和日常用户起便于辨认的名字，设置独立密码。账号名、显示名称、主机名分别代表登录身份、展示文字和机器身份。
5. **完成安装**　按提示重启，弹出安装 ISO 或断开虚拟光驱，确认可从硬盘登录。重启后设置仍在，才能排除一直停留在试用环境的情况。

不同版本的安装器界面会变，操作目标可以对照 [Ubuntu 桌面安装指南](https://documentation.ubuntu.com/desktop/en/latest/tutorial/install-ubuntu-desktop/) 或 [服务器安装指南](https://ubuntu.com/server/docs/tutorial/basic-installation/)。

<a id="s3"></a>

## 005　VMware Tools 安在哪里

来宾工具装在 Ubuntu 里，用来配合虚拟化平台完成状态上报、正常关机和桌面集成等任务。Ubuntu 通常通过发行版提供的 `open-vm-tools` 安装和更新基础组件，图形桌面可另配 `open-vm-tools-desktop`。只在 VMware 来宾中考虑这一步。

```bash
systemd-detect-virt
dpkg-query -W -f='${Package}\t${Status}\n' open-vm-tools open-vm-tools-desktop
systemctl is-active open-vm-tools.service
```

- VMware 来宾常见检测结果是 `vmware`。WSL、其他虚拟化平台或物理机的结果会不同。
- 输出 `install ok installed` 表示包已安装。没有桌面包时，查询可能报告未找到该包。纯命令行服务器通常只需基础包。
- `active` 表示系统服务正在运行。它不能单独证明剪贴板共享可用，还取决于宿主策略、桌面会话和桌面组件。

确认平台、系统版本和包来源后，可先用 `apt-get -s install open-vm-tools` 预览安装计划。实际安装与卸载见 [第 08 章](08-packages.md)。避免在同一来宾中混用旧光盘安装脚本和发行版维护的软件包。参见 [open-vm-tools 项目说明](https://github.com/vmware/open-vm-tools)。

<a id="s4"></a>

## 006　装好后先交一份验收记录

在以 systemd 启动的 Ubuntu 虚拟机里执行。精简镜像或容器可能缺少其中的工具。

```bash
whoami
hostname
grep '^PRETTY_NAME=' /etc/os-release
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT
findmnt -no SOURCE,FSTYPE /
df -h /
timedatectl status
locale
```

| 验收项 | 应能解释的现象 |
| --- | --- |
| 登录身份 | `whoami` 返回新建的普通用户，`hostname` 指向这台练习机 |
| 根文件系统 | `findmnt` 显示 `/` 的来源和类型。若看见 `overlay`，结合启动介质判断是否仍在试用环境或容器中 |
| 容量 | `lsblk` 的整盘容量和 `df` 显示的根文件系统容量可能不同，分区、LVM 和文件系统元数据都会影响数字 |
| 时间与语言 | 时间、时区、同步状态符合预期，中文环境能正确显示 UTF-8。键盘布局和显示语言可分别调整 |
| 网络与更新 | 依照 [第 01 章](01-vmware.md) 检查网络，确认系统更新程序能读取正确版本的仓库 |

**收尾练习**　登录桌面，调整显示分辨率、键盘和时区，打开终端，记录上表结果。重启后核对，最后保存一份“干净安装”的快照。记录里无需包含密码。

<a id="s5"></a>

## 007　换发行版时还能沿用什么

选择架构、验证镜像、核对目标盘、设置用户和重启验收的步骤大体通用。迁移到 Fedora 等系统时，要重查发行版的镜像签名方式、默认分区、包管理器、服务名和来宾工具包名。先对照 `/etc/os-release`，再找该发行版的安装手册。

## 合书自测

1. 校验清单中的 SHA-256 与本机相同，为什么还要确认清单签名？
2. 登录后 `open-vm-tools` 为 `active`，但复制粘贴无效，下一步查哪些层？
3. 练习机建了 40 GiB 的盘，`df -h /` 只见到一部分容量，如何收集证据？

<details>
<summary>查看答案</summary>

1. 摘要只能证明镜像与这份清单匹配。还要验证清单所用的签名和公钥身份，才能信任这份参照。
2. 检查桌面包、图形会话、宿主共享策略和当前平台支持情况。纯命令行环境不用以图形剪贴板作为验收标准。
3. 先用 `lsblk` 看整盘、分区与逻辑卷，再用 `findmnt` 确认根挂载来源，最后用 `df` 查看该文件系统。不要仅凭一行容量就重新分区。

</details>

[返回目录](../README.md)

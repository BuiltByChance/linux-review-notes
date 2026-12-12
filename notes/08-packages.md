# 08 · 软件包管理与安装

> 对应目录 `008` · 000 包管理系统（PMS）｜001 安装、更新与卸载｜002 其他发行版｜003 第三方软件

输入 `tree` 却收到 `command not found`，该直接装一个同名包吗？先看 Shell 能否找到命令，再查系统记录了哪些已安装的包，最后看软件源提供了哪些版本。

<a id="s1"></a>

## 000 · 命令、包与软件源

| 想弄清什么 | 在 Ubuntu 上怎么查 | 结果怎样读 |
| --- | --- | --- |
| 现在敲 `tree` 会调用什么 | `type -a tree` | Bash 列出能找到的别名、函数或可执行文件 |
| 是否已安装 `tree` 软件包 | `dpkg-query -s tree` | 查看 `Status` 字段。只剩配置文件时也可能查到记录 |
| 源里有哪个版本 | `apt-cache policy tree` | `Installed` 为本机版本，`Candidate` 为 APT 按当前索引和策略选出的候选版本 |
| 包里有哪些文件 | `dpkg-query -L tree` | 按已安装的包名查登记的路径 |
| 已知文件归哪个包 | `dpkg-query -S /usr/bin/apt` | 在本机的包数据库中反查，通常会看到 `apt: /usr/bin/apt` |

**包名与命令名可以不同。** 例如 `ls` 来自 `coreutils`。一个包可以提供多个命令，一个命令也可能来自用户自己安装的程序。`type -a` 还能帮你发现同名命令被 `PATH` 中更靠前的版本遮住了。可回看[环境变量](07-environment.md)。

Ubuntu 的软件源发布索引和 `.deb` 文件。APT 从索引挑出版本，计算依赖关系并安排下载。底层的 `dpkg` 负责解包、配置并维护本机的包状态。日常交互可用 `apt`，脚本和模拟操作常用 `apt-get`。[Ubuntu 软件包管理指南](https://ubuntu.com/server/docs/how-to/software/package-management/)与 [dpkg-query 手册](https://manpages.debian.org/stable/dpkg/dpkg-query.1.en.html)给出了两层工具各自的用法。

<a id="s2"></a>

## 001 · 先读计划，再决定改什么

下面是**会修改系统**的命令对照表。各行代表不同需求，练习时只运行下一节的查询和模拟命令即可。

| 目标 | 命令示例 | 需要留意 |
| --- | --- | --- |
| 刷新本地索引 | `sudo apt update` | 更新可用版本清单，已安装的程序版本保持原样 |
| 安装指定包 | `sudo apt install tree` | 已安装时也可能升级该包，先看依赖、移除项和空间变化 |
| 升级已安装的包 | `sudo apt upgrade` | 可能增加新依赖，必须移除既有包才能升级的项目会暂缓 |
| 卸载但保留包配置 | `sudo apt remove tree` | 连带移除列表要逐项看 |
| 同时清除由包管理的配置 | `sudo apt purge tree` | 不保证清空用户家目录中的个人设置 |
| 清理自动安装且不再需要的依赖 | `sudo apt autoremove` | 检查清单里是否有仍想使用的软件 |

想回顾某次安装牵涉了哪些包，可以查看 `/var/log/apt/history.log`。日志可能已轮转，权限也可能限制读取。

### 练习 · 用安装前后的记录验证模拟效果

在 Ubuntu 的普通用户终端中执行。下面用通常已安装的 `bash` 校验查询方法，再模拟安装 `tree`。

```bash
dpkg-query -W -f='${Status} ${Version}\n' bash
apt-cache policy tree
dpkg-query -W -f='${Status} ${Version}\n' tree
apt-get -s install tree
dpkg-query -W -f='${Status} ${Version}\n' tree
```

先看第一行，常规安装应显示 `install ok installed` 和版本号。接着根据 `tree` 的情况判断。

- **从未安装过，索引中可用。** 两次 `dpkg-query` 都可能提示找不到记录。中间的模拟计划通常有 `Inst tree` 和 `Conf tree`，分别表示将解包和配置。
- **已安装且等于候选版本。** 模拟通常显示无需变更。若候选版本更新，也可能列出升级计划。
- **没有候选版本或找不到包。** 核对包名、启用的软件源和索引更新是否成功。给命令加 `sudo` 本身不会补全索引。

验收依据是两次查询的状态一致。`-s` 只计算本次计划，普通用户可能看不到部分配置，模拟期间也不会锁住包数据库。真正安装前仍要核对当时的计划，详见 [apt-get 模拟选项](https://manpages.debian.org/stable/apt/apt-get.8.en.html#OPTIONS)。

<a id="s3"></a>

## 002 · 换了发行版，先认出包管理器

可先运行 `cat /etc/os-release` 查看 `ID` 和 `ID_LIKE`（如有）。下面只比较查询操作，以 `bash` 为例。

| 系列 | 搜索仓库 | 查询本机包 | 安装命令形式（仅供识别） |
| --- | --- | --- | --- |
| Debian / Ubuntu | `apt search bash` | `dpkg-query -s bash` | `apt install 包名` |
| 使用 [DNF](https://dnf.readthedocs.io/en/latest/command_ref.html) 的 Fedora / RHEL 系列 | `dnf search bash` | `rpm -q bash` | `dnf install 包名` |
| [Arch Linux](https://man.archlinux.org/man/pacman.8.en) | `pacman -Ss bash` | `pacman -Q bash` | `pacman -S 包名` |

跨系统迁移时先重新查包名、支持的架构与软件源。即使两个发行版都使用 `.deb`，库版本和依赖约束也可能不同。

<a id="s4"></a>

## 003 · 收到一个第三方安装包时

1. 先查发行版仓库是否已有所需版本。如果确实要用上游版本，从发布方的官方渠道确认发行版、架构、签名或校验值，以及后续更新方式。
2. 对已核验来源的本地包，可用 `dpkg-deb -f ./demo.deb Package Version Architecture Depends` 查看元信息，和 `dpkg --print-architecture` 对照。文件名 `demo.deb` 只是示例。包声明的名字不能证明来源。
3. 用 `apt-get -s install ./demo.deb` 看依赖计划。`./` 表示当前目录里的文件。在确定可信、计划符合预期后，实际安装形式是 `sudo apt install ./demo.deb`。包的维护脚本可能以管理员权限执行。
4. 若要长期跟随第三方仓库更新，确认它支持当前系统，并按发布方说明将签名密钥的适用范围限定在相应源（`Signed-By`）。碰到签名错误先核对来源和密钥，保留签名校验。可参考 [APT 仓库认证机制](https://manpages.debian.org/stable/apt/apt-secure.8.en.html)。

## 合上笔记自测

<details>
<summary>1. 执行 apt update 后，程序显示的版本为何没变？</summary>

更新的是本地索引。用 `apt-cache policy 包名` 对比已装版本和候选版本，再决定是否需要安装升级。

</details>

<details>
<summary>2. 已能执行某命令，为什么 dpkg-query 查不到同名包？</summary>

命令可能来自不同名称的软件包、别名、函数或手动安装的文件。先用 `type -a 命令名` 确认实际来源，有路径时再用 `dpkg-query -S 路径` 反查。

</details>

<details>
<summary>3. 模拟安装时出现 Remv，应该怎样判断？</summary>

它表示计划移除包。先查被移除的是谁、与新包有何冲突、是否影响现有服务。如果无法解释这些变化，保留现状继续核对。

</details>

<details>
<summary>4. 想移除程序又保留由包管理的配置，应该选哪种操作？</summary>

选 `remove`。`purge` 会额外清除包管理的配置，`autoremove` 处理的是已不再需要的自动安装依赖。

</details>

[返回目录](../README.md)

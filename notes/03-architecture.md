# 03 · 一行命令怎样到达磁盘

> 对应目录 `003` 的 001–009。题名提到“四大组成部分”，没有列出具体分法。这里用四个观察角度串起内核、文件系统、用户空间工具和交互界面。

<a id="s1"></a>

## 001–003　跟踪一行命令

在 Bash 里输入 `ls -l /etc/hosts`。如果你能说清下列过程，就能区分终端、Shell、工具和内核。

```mermaid
flowchart TD
  A["终端接收输入"] --> B["Bash 解析命令和参数"]
  B --> C["ls 请求文件的元数据"]
  C --> D["内核解析路径并检查访问权限"]
  D --> E["文件系统或缓存提供元数据"]
  E --> F["ls 格式化并写入标准输出"]
  F --> G["终端显示文字"]
```

这是一个简化流程，假定 `ls` 解析为普通外部工具、标准输出连到终端。`ls -l` 查看权限、大小等元数据，通常不需要读取文件正文。数据已在缓存时也未必发生磁盘读取。

| 想了解什么 | 主要机制 | 在用户空间如何观察 |
| --- | --- | --- |
| 程序为何能轮流执行 | 进程、线程与调度 | `ps` 看快照，`top` 看变化 |
| 程序为什么能用到内存 | 虚拟地址空间、物理页与缓存 | `free -h`、`/proc/meminfo` |
| 文件路径如何对应存储 | 虚拟文件系统、挂载和具体文件系统实现 | `findmnt -T /etc/hosts` |
| 硬件怎样被访问 | 驱动、设备模型和设备节点 | `lsblk`、`/sys/class` |
| 应用如何通信 | 套接字和内核网络栈 | 在自己的机器上查看 `ip -br address` |

<a id="s2"></a>

## 004　目录树、挂载和文件系统

- **路径**给出名字。`/home/lin/report.txt` 从根目录开始逐级定位。路径里看不出磁盘编号。
- **挂载点**把一个文件系统接到目录树上。`/home` 可以和 `/` 在同一文件系统，也可以单独挂载。挂载覆盖原目录时，原内容会暂时被遮住。
- **文件系统**决定名字、数据和元数据怎样组织。ext4 常用于本地磁盘，tmpfs 利用内存等资源，procfs 提供查看进程和内核状态的接口。
- **文件描述符**是进程用来读写已打开对象的编号。标准输入、标准输出、标准错误通常是 0、1、2。重定向能改变它们连到哪里。

```bash
findmnt -T / -o TARGET,SOURCE,FSTYPE
findmnt -T /proc/meminfo -o TARGET,SOURCE,FSTYPE
head -n 3 /proc/meminfo
```

第二条通常显示 `/proc` 与 `proc`。最后一条可以直接读到内存状态，尽管这些数值并非预先写好放在磁盘上的普通文档。这也解释了为什么用 `ls -l` 看到某个 `/proc` 文件大小为 0，仍可能读到内容。

<a id="s3"></a>

## 005–006　GNU、coreutils、Shell 和 CLI

GNU 是一个自由软件项目。GNU Coreutils 提供许多基础程序，例如 `ls`、`cp`、`mv`、`sort`、`head` 和 `wc`。Bash 是一个独立的 Shell 项目，负责解释命令。`grep`、`tar` 和 Vim 也各有自己的项目。

```bash
type -a cd printf ls
type -P ls
help cd
```

`cd` 需要改变当前 Shell 的工作目录，所以通常由 Shell 自己执行。`printf` 可能既有 Bash 内建版本，也有外部程序。`ls` 可能先匹配别名，`type -P ls` 可以按 `PATH` 查找外部版本。

| 术语 | 判断方法 |
| --- | --- |
| CLI 命令行界面 | 你输入命令和参数，程序把结果写到输出流 |
| 终端或终端模拟器 | 提供输入输出通道，通常还负责显示字符、颜色和光标 |
| Shell | 解析引用、变量、通配符、管道和重定向，执行内建或外部命令 |
| GUI 图形用户界面 | 通过窗口、控件等图形元素交互。图形终端窗口里也能使用 CLI |

<a id="s4"></a>

## 007　桌面出了问题，为什么还能用命令行

显示协议、桌面环境和具体应用位于不同层。X Window System 常称为 X11 或 X。Wayland 定义客户端与合成器之间的通信协议。GNOME、KDE Plasma、Unity 是桌面环境或桌面界面的名字。不同版本的桌面可能选择不同显示后端。

在图形会话里打开终端，试一试以下命令。

```bash
printenv XDG_CURRENT_DESKTOP
printenv XDG_SESSION_TYPE
tty
```

可能看到 `GNOME`、`wayland` 和 `/dev/pts/0`，具体值因系统而异。纯控制台、远程会话或容器中变量可以为空。`tty` 只报告当前标准输入关联的终端。没有图形桌面时，仍可通过文本控制台使用 Bash。

<a id="s5"></a>

## 008–009　章节回顾实验

**先预测**　屏幕上会出现哪些数字？哪些文字只写入文件？管道把谁的输出交给了谁？

```bash
(
  d=$(mktemp -d) || exit 1
  cd "$d" || exit 1
  printf '%s\n' green blue green > colors.txt
  sort colors.txt | uniq -c
  wc -l < colors.txt
  printf '目录保存在 %s\n' "$d"
)
```

<details>
<summary>沿着数据流核对结果</summary>

```text
      1 blue
      2 green
3
目录保存在 /tmp/…
```

Bash 按 `>` 打开文件并连接标准输出，`printf` 写入三行。`sort` 把相同内容放到相邻行，管道把结果送入 `uniq -c`。最后 `<` 让 `wc` 从标准输入读到文件，所以只打印行数。`uniq` 只合并相邻重复行，去掉 `sort` 会得到三个计数为 1 的组。

</details>

## 合书自测

1. 为什么终端窗口、Bash 和 `ls` 可以分别替换？
2. `ls -l /proc/meminfo` 显示大小为零，能说明机器没有内存吗？
3. 在 `sort colors.txt | uniq -c > counts.txt` 中，是谁创建或截断 `counts.txt`？

<details>
<summary>查看答案</summary>

1. 终端提供交互通道，Bash 解释命令并接好输入输出，`ls` 执行列目录的任务。它们通过约定的接口协作。
2. 不能。procfs 按读取请求提供内核信息，静态长度不能代表实际读取到的数据量。
3. Shell 在为右侧命令安排重定向时打开目标文件，随后 `uniq` 把结果写到已经接好的标准输出。即使输入有错，原文件也可能已经被截断。

</details>

延伸阅读 · [Bash 基本特性](https://www.gnu.org/software/bash/manual/html_node/Basic-Shell-Features.html) · [Linux 目录层次](https://man7.org/linux/man-pages/man7/hier.7.html) · [Wayland 架构](https://wayland.freedesktop.org/docs/book/Architecture.html)

[返回目录](../README.md)

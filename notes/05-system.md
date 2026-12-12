# 05 · 从进程、挂载和日志定位问题

> 对应目录 `005`，共 13 个标题。`005` 与 `005-2` 一起讲挂载的用法和原因，`006` 为 Android 存储延伸。以下示例使用 Ubuntu、Bash 与 GNU 工具。

假设应用变慢，接着报告无法写日志。先区分三个问题，程序还在运行吗，日志目录实际落在哪个文件系统，日志里哪类请求出错最多？最后把证据打包，并验证能否恢复。

<a id="s1"></a>

## 1. 程序还在运行吗（001–003）

程序是可以被执行的文件，进程是一次运行的实例。同一个程序能有多个进程。桌面系统监视器、`ps` 和 `top` 都能展示这些实例，观察时先确认 PID、用户和运行时间。

| 想知道什么 | 命令 | 读结果 |
| --- | --- | --- |
| 当前系统有哪些进程 | `ps -ef` | 看 UID、PID、PPID（父进程号）和 CMD |
| 哪些进程平均占用 CPU 较高 | `ps -eo pid,ppid,user,stat,etime,%cpu,%mem,comm --sort=-%cpu \| head` | 第 1 行是表头，之后按 CPU 使用率降序展示 |
| 最近几秒是否持续繁忙 | `top` | 看多次刷新。通常按 `P` 按 CPU 排序，`M` 按内存排序，`q` 退出 |

`STAT` 的首字母常见 `R`（运行中或可运行）、`S`（可中断睡眠）、`D`（不可中断睡眠，常见于等待 I/O）、`T`（停止）、`Z`（已退出但父进程尚未回收退出状态）。后面的附加标记可以查 `man ps`。

**为什么两个界面的数字不同？** Linux 的 [ps 手册](https://man7.org/linux/man-pages/man1/ps.1.html) 说明，`%CPU` 按进程从启动到现在的 CPU 时间占比计算。`top` 后续刷新反映最近采样区间的活动。一小时都很空闲的程序突然忙了几秒，两个读数可能相差很大。

### 小实验 · 只停止自己刚启动的任务

```bash
(
  sleep 60 &
  pid=$!
  ps -p "$pid" -o pid,ppid,stat,etime,comm
  kill -TERM "$pid"
  wait "$pid" || printf '子进程退出状态为 %s\n' "$?"
)
```

`&` 让任务在后台运行，`$!` 记录刚才的后台进程号。`ps` 应列出 `sleep`，通常处于 `S` 状态。`kill` 的作用是发送信号，省略信号时默认发送 `TERM`。`wait` 等待这个子进程结束。在 Bash 下，收到信号 15 后退出的任务通常返回 `143`，即 `128 + 15`。

实际处理服务时先核对身份、依赖和管理方式。服务通常有专门的停止命令，可让它完成清理。`SIGKILL` 无法由程序捕获处理，程序来不及主动刷写缓存。对 `Z` 状态的进程再发信号也无法代替父进程回收退出状态。

<a id="s2"></a>

## 2. 文件写到了哪块存储上（004–006）

Linux 把不同文件系统接到同一棵目录树中。假设先有一个目录 `/mnt/data`，后来把一块盘上的文件系统挂到这里。此后访问 `/mnt/data` 会进入挂载的文件系统，原目录里的文件**暂时不可见**，正常卸载后才重新可见。详见 [mount 手册](https://man7.org/linux/man-pages/man8/mount.8.html)。

先在自己的机器上做只读观察，无需连接新磁盘。

```bash
findmnt -T /
findmnt -T "$HOME" -o TARGET,SOURCE,FSTYPE,OPTIONS
lsblk -f
```

1. `findmnt -T 路径` 找到承载该路径的挂载。看 `TARGET` 挂在哪里、`SOURCE` 来自哪里、`FSTYPE` 是何种文件系统，`OPTIONS` 中 `ro` 表示只读、`rw` 表示读写。
2. 如果家目录的 `TARGET` 是 `/`，说明它位于根挂载下。若显示 `/home`，说明它位于另一个挂载下。多个挂载也可能共享同一存储设备。
3. `lsblk -f` 列出块设备及文件系统信息。网络文件系统、`tmpfs` 等通常没有对应的本地磁盘。容器和 WSL 里能看到的设备也可能与宿主机不同。

掌握操作顺序即可。`mount -t 类型 来源 空目录` 把已有文件系统挂到选定目录，操作前核对来源、文件系统类型和挂载点。卸载前关闭相关文件、让终端离开该目录，再用 `umount 挂载点`。这些操作通常需要管理员权限，练习时只读查询即可。

**典型故障**　数据盘启动时没挂上，应用仍然能把日志写进根分区的同名目录。后来挂载成功，那批旧日志被遮住了，根分区占用依然很高。先核对挂载来源、应用路径和时间线，避免直接对正在使用的挂载点做卸载操作。

**Android 延伸**　手机上看到的「外部存储」也可能由内部存储模拟。路径名、用户可见的存储视图与物理介质之间没有简单的一一对应关系。可对照 [Android 存储设备配置](https://source.android.com/docs/core/storage/config) 理解这个例子。

<a id="s3"></a>

## 3. 磁盘满了，为什么找不到大文件（007）

| 命令 | 统计范围 | 要回答的问题 |
| --- | --- | --- |
| `df -h .` | 当前目录所在文件系统 | 容量、已用和可用空间各有多少 |
| `df -i .` | 当前目录所在文件系统 | 支持 inode 统计时，文件节点是否耗尽 |
| `du -sh .` | 从当前目录遍历到的文件 | 这棵目录树占用多少磁盘空间 |
| `du -xh --max-depth=1 . \| sort -hr` | 留在同一文件系统内，汇总到一级子目录 | 哪个子目录最占空间。结果中的 `.` 是总计 |

先通过 `findmnt -T` 和 `df` 确定统计对象，再选合适的小目录做 `du`。在大型目录上递归遍历可能很慢。`-h` 便于阅读，`sort -h` 才能正确比较带 K、M、G 单位的值。

### 小实验 · 文件长度和已分配空间

```bash
(
  lab=$(mktemp -d) && cd "$lab" || exit 1
  truncate -s 8M sparse.bin
  ls -lh sparse.bin
  du -h sparse.bin
  du -h --apparent-size sparse.bin
  df -h .
)
```

`truncate` 在新目录里创建一个逻辑长度为 8 MiB 的文件。支持稀疏文件的文件系统只需给实际写入的部分分配数据块，因此 `ls` 和 `du --apparent-size` 显示约 8M，普通 `du` 可能接近 0。`df` 统计整套文件系统，无法单独读出这个文件占用多少空间。

**当 `df` 很高、`du` 却很低时**，先确认比较的是同一个文件系统，留意遍历中的权限错误和被其他挂载遮住的目录。另一个原因是进程仍持有已经删除的文件。最后一个名字被移除后，进程仍可能通过已打开的文件描述符读写，空间要等相关引用释放才会回收。可参考 [Red Hat 的案例](https://access.redhat.com/kb/2316)。

<a id="s4"></a>

## 4. 日志里哪类请求出错最多（008–009）

下面的样例每行分四列，依次表示时间、级别、接口、耗时毫秒。先预测哪两条请求最慢，再运行。

```bash
(
  lab=$(mktemp -d) && cd "$lab" || exit 1
  cat > app.log <<'LOG'
09:00 INFO /health 5
09:01 ERROR /cart 90
09:02 WARN /search 110
09:03 ERROR /pay 900
09:04 ERROR /cart 120
LOG
  grep -nF 'ERROR' app.log
  sort -k4,4nr app.log | head -n 2
  grep -E '^[^ ]+ ERROR ' app.log | cut -d ' ' -f 3 | sort | uniq -c | sort -nr
)
```

按三组结果检查推理。

- `grep -nF` 按字面量查找并标出行号，命中第 2、4、5 行。`-i` 忽略大小写，`-v` 保留未匹配行。查找某个目录里的文本可用 `grep -rnF -- 'ERROR' 日志目录`。
- `sort -k4,4nr` 只让第 4 列参与数值降序比较。最慢的是 `/pay 900`，其次是 `/cart 120`。默认文本排序会把 `90` 和 `120` 按字符逐个比较。
- 最后一行把级别限定在第二列，提取接口名，排序后用 `uniq -c` 统计连续相同的行，最后按计数降序。应得到 `2 /cart`、`1 /pay`，可见最常失败的接口与最慢的一次请求属于两个接口。

这里的 `grep` 与 `cut` 假设字段恰好由单个空格分隔。若空格数量不固定，可将最后一条管道改为 `awk '$2 == "ERROR" {print $3}' app.log | sort | uniq -c | sort -nr`。真实日志如果是 JSON，应按其格式解析。

**两种匹配别混淆。** `*.log` 交给 Bash 选择文件名，`grep -E '^ERROR'` 由 grep 按正则表达式匹配行首。本例每行先写时间，所以 `^ERROR` 匹配不到任何行。`grep` 返回 0 表示匹配成功，1 表示没有匹配，GNU grep 通常用 2 表示发生错误。

<a id="s5"></a>

## 5. 如何证明归档能恢复（010）

归档把多份文件及其路径、部分属性装入一个文件，压缩则减少保存这些数据所需的空间。`.tar` 常见于单纯归档，`.tar.gz` 表示再经过 gzip 压缩。压缩率随内容而变。

```bash
(
  lab=$(mktemp -d) && cd "$lab" || exit 1
  mkdir evidence restore
  printf 'ERROR /pay\n' > evidence/app.log
  printf 'sample\n' > evidence/README
  tar -czf evidence.tar.gz evidence/
  tar -tzf evidence.tar.gz
  tar -xzf evidence.tar.gz -C restore
  diff -r evidence restore/evidence && printf '内容核对通过\n'
)
```

记住 `c` 创建、`t` 列出、`x` 提取，这三种动作每次选一个。`z` 选 gzip，`f` 后跟归档文件名，`-C` 指定已存在的目标目录。预期列表包含 `evidence/app.log` 和 `evidence/README`，最后 `diff` 没有差异并输出「内容核对通过」。这里验证文件内容，若要保留权限、属主等属性，还需单独核对。

接收他人的压缩包时，先查看成员路径和链接，再以普通用户身份解到单独的空目录。只恢复某一项时要使用列表里的完整成员名，见 [GNU tar 提取文件说明](https://www.gnu.org/software/tar/manual/html_node/extracting-files.html)。

<a id="s6"></a>

## 6. Ubuntu Server 上需要哪种 VMware Tools（011）

仅在 VMware 虚拟机内考虑这一步。无桌面环境的 Ubuntu Server 一般使用发行版提供的 `open-vm-tools` 核心包。`open-vm-tools-desktop` 增加图形桌面集成功能。详见 [VMware 项目说明](https://github.com/vmware/open-vm-tools)。

先用 `apt policy open-vm-tools` 查看已安装版本与候选版本。若缺失且你负责维护这台虚拟机，可刷新软件包索引后用 `sudo apt install open-vm-tools` 安装。安装后用 `vmware-toolbox-cmd -v` 查工具版本，在使用 systemd 的 Ubuntu 虚拟机上用 `systemctl status open-vm-tools` 核实服务状态。WSL、容器和普通物理机可跳过本节。

<a id="s7"></a>

## 7. 合上笔记自测（012）

<details>
<summary>1. top 里某进程突然繁忙，ps 显示平均占用只有 1%，应相信谁？</summary>

先看两个指标的时间范围。用 `top` 观察多个刷新周期，再用 `ps` 核对同一 PID 的运行时间。短时峰值与长期低平均值可以同时成立。

</details>

<details>
<summary>2. /mnt/data 明明存在，能证明数据盘挂好了吗？</summary>

不能。目录可以原本就存在。用 `findmnt -T /mnt/data` 确认目标挂载点和来源，结合 `df -h /mnt/data` 看容量是否符合预期。

</details>

<details>
<summary>3. 写入提示没有空间，但 df -h 还有空余，应继续查什么？</summary>

先对实际写入路径执行 `df -i`。大量小文件可能耗尽 inode。再检查用户配额、挂载来源和应用报告的具体错误。

</details>

<details>
<summary>4. 明明有两次 /cart 错误，为什么 uniq -c 会输出两次 1？</summary>

`uniq` 只合并相邻相同行。先取出接口列并排序，再计数，才能把散落在不同时间的同一接口归到一起。

</details>

<details>
<summary>5. 能列出 tar 包里的文件名，是否就能删除原始资料？</summary>

仅查看列表不足以验证恢复。先解压到独立目录，核对必要的文件、内容和属性，并按备份保留要求处理原始资料。

</details>

[返回目录](../README.md)

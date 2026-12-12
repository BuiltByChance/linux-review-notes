# 04 · 在终端里找文件、改文件、读日志

> 对应目录 `004`，共 29 个标题。两条 `020` 合并讲移动和重命名，`023-1` 与 `023-2` 合并讲文件类型。`001-2` 和 `019` 的标题没有给出具体内容，以下练习和易错点由笔记补充。

先给自己一个任务。把当天的日志连同隐藏配置复制到备份目录，给日志建两个链接，重命名后判断哪个还能打开，最后取出日志末尾两行。下面把这个任务拆开练。

各实验都能在 Ubuntu 的 Bash 中独立运行。圆括号让目录切换只在本次实验内生效，`mktemp -d` 新建临时目录。实验只写少量样例，结束后样例留在临时目录中。

<a id="s1"></a>

## 1. 先认清命令由谁解释（001–003、007、016）

在 Ubuntu 桌面上可以从应用菜单打开「终端」，常用快捷键是 `Ctrl+Alt+T`。终端负责输入输出，Bash 负责读懂命令行、展开文件名、启动程序。提示符末尾的 `$` 通常无需输入。

以 `ls -lh -- /etc/hosts` 为例，`ls` 是命令，`-l` 显示详细信息，`-h` 用易读单位显示大小，`--` 结束选项解析，最后的路径是操作对象。许多 GNU 工具接受 `--`，具体以各自的帮助为准。

| 想解决的问题 | 输入 | 看什么 |
| --- | --- | --- |
| 这条命令由谁提供？ | `type -a cd ls` | `cd` 通常是内建命令，`ls` 也可能先匹配别名 |
| 不记得参数了 | `help cd`、`ls --help`、`man ls` | 内建命令用 Bash 帮助，外部程序可查选项或手册。阅读手册按 `q` 退出 |
| 命令输到一半想改开头 | `Ctrl+A`、`Ctrl+E` | Bash 默认编辑模式下跳到行首、行尾 |
| 想整词移动、找之前的输入 | `Alt+B`、`Alt+F`、`Ctrl+R` | 按词后退、前进、反向搜历史。找到后按方向键可先编辑 |
| 程序一直在等 | `Ctrl+C` | 终端通常向前台进程组发送 `SIGINT`。程序可以处理或忽略它，已完成的写入不会回滚 |

试着输入 `sleep 30`，按一次 `Ctrl+C`，应提前回到提示符。许多图形终端使用 `Ctrl+Shift+C` 复制选中的文字。

<a id="s2"></a>

## 2. 从哪个目录出发（004–006、008–011）

绝对路径从根目录 `/` 出发。相对路径从当前工作目录出发，`.` 表示当前目录，`..` 表示上一级。Bash 在合适的位置把未加引号的 `~` 展开成家目录。写脚本时常用 `"$HOME/目录名"`，把 `"~/目录名"` 整串加引号会阻止波浪号展开。

| 路径 | 常见用途 |
| --- | --- |
| `/`、`/root`、`/home` | 整棵目录树的起点、root 用户的家目录、普通用户家目录常见的上级目录 |
| `/etc`、`/var/log`、`/tmp` | 系统配置、常见日志、临时文件。临时文件可能被系统清理 |
| `/usr/bin`、`/usr/local` | 发行版提供的常用程序、本机管理员安装的软件。部分系统的 `/bin` 链接到 `/usr/bin` |
| `/dev`、`/proc`、`/sys` | 设备节点、进程与内核信息、内核暴露的设备和系统属性 |
| `/boot`、`/mnt`、`/media` | 引导相关文件、临时挂载点、可移动介质常用挂载位置 |

```bash
(
  cd /usr/bin || exit 1
  pwd
  cd ../.. || exit 1
  pwd
  cd -
  cd
  pwd
)
```

预期依次看到 `/usr/bin`、`/`、`/usr/bin` 和自己的家目录。`cd -` 回到上一个工作目录并打印路径，直接输入 `cd` 回家。若路径里有符号链接，可对照 `pwd` 与 `pwd -P`，后者会解析实际目录。

<a id="s3"></a>

## 3. 先预览，再批量选择（011–013）

```bash
(
  lab=$(mktemp -d) && cd "$lab" || exit 1
  touch app1.log app2.log app10.log .old.log "my note.txt"
  ls -la
  printf '<%s>\n' app?.log
  printf '<%s>\n' app[12].log
  printf '<%s>\n' *.log
  printf '<%s>\n' '*.log'
)
```

- `touch` 默认会创建缺失的空文件。对已有文件执行时会更新时间戳，原内容保留。
- `ls -l` 看详细信息，`-a` 包括隐藏项，`-A` 省略 `.` 和 `..`，`-d` 查看目录本身的属性。
- `?` 匹配一个字符，`[12]` 匹配一个 `1` 或 `2`，所以前两组各有两项。`*` 可以匹配零个或多个字符，第三组多了 `app10.log`。Bash 默认的 `*.log` 跳过开头的点。
- 最后一组只输出 `<*.log>`。引号使模式按原样传给 `printf`。Bash 默认在模式没有匹配项时也保留原字符串，这两种情况都要留意。

**先想清参数个数。** `"my note.txt"` 是一个参数。写成 `my note.txt` 就成了两个。目录名含空格、文件名需要匹配时，可写成 `"$dir"/*.log`，只给变量加双引号。批量操作前先用 `printf` 预览每个参数。

<a id="s4"></a>

## 4. 复制后到底有几层目录（014–015、020–022）

```bash
(
  lab=$(mktemp -d) && cd "$lab" || exit 1
  mkdir -p today/logs backup
  printf 'INFO start\nWARN slow\nERROR retry\n' > today/logs/app.log
  touch today/.settings
  cp -R today backup/
  cp -a today/. mirror/
  cp -i today/logs/app.log "log copy.txt"
  mv -i -- "log copy.txt" backup/report.txt
  ls -AR backup mirror
  head -n 1 backup/report.txt
)
```

先画树再核对。这里 `backup` 提前创建好了，`mirror` 起初不存在。

```text
backup/
├── report.txt
└── today/
    ├── .settings
    └── logs/app.log
mirror/
├── .settings
└── logs/app.log
```

| 写法 | 如何判断结果 |
| --- | --- |
| `mkdir -p a/b` | 缺少父目录时一起创建 |
| `cp -R today backup/` | 递归复制整个目录。目标目录已存在，就在它下面放 `today` |
| `cp -a today/. mirror/` | 把目录内的项目直接放入 `mirror`，包括隐藏项。GNU `-a` 还会尽量保留属性和链接关系 |
| `mv -i 源 目标` | 目标是已有目录就移入，否则可同时改变目录和文件名。`-i` 在覆盖前询问 |

**删除只练明确的对象。** `rm` 通常不经过桌面回收站。先看 `pwd` 和 `ls`，空目录优先用 `rmdir`。下面用 `--` 让文件名开头的短横线不被当成选项。

```bash
(
  lab=$(mktemp -d) && cd "$lab" || exit 1
  mkdir empty
  touch -- -demo.txt
  pwd
  ls -A
  rm -- -demo.txt
  rmdir empty
  ls -A
)
```

最后一行应无输出。遇到非空目录时 `rmdir` 会拒绝操作。先弄清里面的文件归谁、是否还有用，再决定是否递归处理。`rm -r` 会连同子目录一起删除。

<a id="s5"></a>

## 5. 两个名字何时指向同一份数据（017–018、020、023）

文件的名字保存在目录项中。对普通文件而言，可以用同一文件系统内的 inode 编号判断两个名字是否指向同一个文件。标题中的 `lnk` 容易让人想到 Windows 快捷方式，在 Linux 上创建链接用 `ln`。

```bash
(
  lab=$(mktemp -d) && cd "$lab" || exit 1
  mkdir links
  printf 'one\n' > app.log
  ln app.log links/hard
  ln -s ../app.log links/soft
  ls -li app.log links/hard links/soft
  printf 'two\n' >> links/hard
  cat links/soft
  mv app.log old.log
  cat links/hard
  readlink links/soft
  if [[ -L links/soft && ! -e links/soft ]]; then
    printf '链接还在，目标路径已失效\n'
  fi
)
```

**核对三处证据。**

1. `app.log` 和 `links/hard` 的 inode 相同，硬链接数是 2。通过任一名字追加内容，另一个也能读到。硬链接不能跨文件系统，普通用户也不能给目录建硬链接。
2. `links/soft` 有自己的 inode，保存路径 `../app.log`。这条相对路径从 **链接所在目录** `links/` 出发。符号链接可以指向目录，也可以跨文件系统。
3. 改名后 `links/hard` 仍能读到 `one`、`two` 两行。`readlink` 仍显示原路径，符号链接已悬空。若以后创建新的 `app.log`，符号链接就会指向新文件。

查看类型时读 `ls -l` 每行最左边的字符。

| 标记 | 类型 | 例子或用途 |
| --- | --- | --- |
| `-`、`d`、`l` | 普通文件、目录、符号链接 | 日志、日志目录、指向当前日志的链接 |
| `c`、`b` | 字符设备、块设备 | `/dev/null`、磁盘设备节点 |
| `p`、`s` | 命名管道、套接字 | 进程间传递数据或请求 |

普通文件还可以是文本、图片、可执行程序。想初判内容格式，用 `file /etc/hosts`，扩展名只能提供线索。

<a id="s6"></a>

## 6. 看开头、翻页还是持续跟踪（024–025）

```bash
(
  lab=$(mktemp -d) && cd "$lab" || exit 1
  seq 1 12 > sample.log
  head -n 2 sample.log
  tail -n 2 sample.log
  tail -n +5 sample.log | head -n 3
)
```

三组结果分别为第 1–2、11–12、5–7 行。`tail -n +5` 表示从第 5 行读到结尾，管道 `|` 再把输出送给 `head` 取前三行。

| 需要 | 工具与用法 |
| --- | --- |
| 短文本一次读完 | `cat /etc/hosts`。多文件输入会依次拼接输出 |
| 分页阅读 | `more /etc/services` 可按空格翻页。`less /etc/services` 方便前后滚动，输入 `/http` 再回车搜索，`n` 找下一处，`q` 退出 |
| 观察正在追加的文件 | `tail -f app.log` 默认跟踪已打开的文件。按 `Ctrl+C` 停止 |
| 日志定期改名并新建同名文件 | GNU `tail -F app.log` 按名字跟踪并重试打开，更适合这种日志轮转 |

<a id="s7"></a>

## 7. 合上笔记自测（026）

<details>
<summary>1. 当前在 /home/lin/work，想读 /home/lin/logs/api.log，相对路径怎么写？</summary>

`../logs/api.log`。先回到 `/home/lin`，再进入 `logs`。如果先切换了工作目录，就要重新推导相对路径。

</details>

<details>
<summary>2. 今天备份后少了 .settings，多了一层 today，分别检查哪里？</summary>

检查是否用了 `today/*`，它默认漏掉点开头的文件。再检查目标目录是否已存在。要把内容直接放到新建的空备份目录，可用 `cp -a today/. backup/`。

</details>

<details>
<summary>3. 硬链接能当作防止误改内容的独立备份吗？如何证明？</summary>

不能。先用 `ls -li` 比较 inode，再通过其中一个名字追加一行，另一个名字也会读到该行。要保留修改前的版本，应另做副本并验证恢复。

</details>

<details>
<summary>4. 日志改名归档后，原窗口收不到新日志，先查什么？</summary>

确认程序实际在写哪个文件，再看查看器是不是仍跟踪旧文件的描述符。若程序写入新建的同名文件，可按名字跟踪，用 `tail -F`。

</details>

继续查阅 [Bash 的文件名展开选项](https://www.gnu.org/software/bash/manual/html_node/The-Shopt-Builtin.html) 和 [GNU Coreutils 手册](https://www.gnu.org/software/coreutils/manual/coreutils.html)，重点看 `cp`、`ln` 与 `tail`。

[返回目录](../README.md)

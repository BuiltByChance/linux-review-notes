# 06 · 父子 Shell、作业控制与命令解析

> 对应目录 `006`「父子shell」的 001–008。练习环境为 Ubuntu 交互式 Bash，使用默认选项。可用 `printf '%s\n' "$BASH_VERSION"` 确认 Bash 版本。

假设你要在另一个目录运行检查，检查完仍留在原处。写成 `(cd /etc && pwd)` 就能做到。把这句拆开，可以回答本章的三个核心问题。

1. 谁执行 `cd`，它改了谁的工作目录？
2. 如果 `cd` 失败，`pwd` 还会不会执行？
3. 如果加上 `&`，如何知道检查最终成功了没有？

<a id="s1"></a>

## 001 · 修改会留在哪个 Shell 里

工作目录、变量和别名都属于 Shell 的执行环境。外层 Bash 启动一个子 Shell 后，子 Shell 可以修改自己的状态。它退出时，外层 Bash 仍保留原来的状态。

| 在 Bash 提示符下执行 | 在哪里执行 | 执行后在当前 Shell 能看到哪些变化 |
| --- | --- | --- |
| `( cd /etc && pwd )` | 复制出的子 Shell | 屏幕上能看到路径，工作目录保持原样 |
| `{ cd /etc && pwd; }` | 当前 Shell，单独作为前台命令组运行时 | 切换成功后工作目录留在 `/etc` |
| `bash -c 'cd /etc && pwd'` | 新启动的 Bash | 工作目录保持原样，新程序从环境中继承已导出的变量 |
| `here=$(pwd)` | `pwd` 在子 Shell 中执行，外层完成赋值 | 外层拿到标准输出，结尾的换行被移除 |

最外层圆括号用于隔离练习，内部把它当作父 Shell。运行前先猜一猜，哪几行的进程号相同，哪几行的变量值相同？

```bash
(
  topic=parent
  printf '%s %s\n' "$BASHPID" "$topic"
  ( topic=child; printf '%s %s\n' "$BASHPID" "$topic" )
  printf '%s %s\n' "$BASHPID" "$topic"
  { topic=group; }
  printf '%s %s\n' "$BASHPID" "$topic"
)
```

依次得到 `parent → child → parent → group`。第 2 行的进程号不同，第 1、3、4 行的进程号相同。大括号后要留空白，收尾的 `}` 前要用分号或换行结束命令。观察子 Shell 时优先用 `$BASHPID`，因为 `$$` 在圆括号里仍会给出外层 Shell 的进程号。

**隔离范围**只涵盖进程自身的状态。子 Shell 创建的文件、写入的日志都会保留。圆括号无法撤销文件操作。

<a id="s2"></a>

## 002 · 分号、条件执行与退出状态

Bash 约定退出状态 `0` 表示成功，非零值的含义由具体命令规定。`$?` 是上一条前台命令或管道的退出状态，要在别的命令覆盖它之前读取。

| 写法 | 何时运行 B | 用法 |
| --- | --- | --- |
| `A; B` | 通常等 A 结束后就运行 | 两次独立观察 |
| `A && B` | A 返回 0 | 切换目录成功后才读取其中的文件 |
| `A \|\| B` | A 返回非零 | 失败时打印提示或执行备用方案 |
| `A & B` | A 被放到后台后，立即继续 | 等待耗时任务时做其他事情 |

```bash
false; printf 'A\n'
false && printf 'B\n'
false || printf 'C\n'
true && false || printf 'D\n'
```

预期打印 `A`、`C`、`D`。最后一行中，`&&` 和 `||` 优先级相同，按从左到右计算。即使第一个命令成功，第二个命令失败仍会触发最后的打印。需要严格区分两个分支时，用 `if ...; then ...; else ...; fi`。

<a id="s3"></a>

## 003–004 · 从启动一个作业到拿到结果

一个作业可以是单条命令，也可以包含管道中的多个进程。`jobs` 查询当前 Shell 管理的作业，`ps` 查询系统进程。`%1` 是当前 Shell 的作业号，`1234` 这种纯数字通常指系统 PID，两者不能混用。

**练习一，等待后台任务完成**。整段执行，等待约两秒。

```bash
(
  sleep 2 &
  task=$!
  jobs -l
  printf 'waiting for %s\n' "$task"
  wait "$task"
  printf 'status=%s\n' "$?"
)
```

`jobs -l` 通常显示一条运行中的 `sleep`，最后一行是 `status=0`。`$!` 在这里是刚启动的后台 `sleep` 的 PID。要立即保存它，下一条后台命令会覆盖这个值。`wait` 要在启动任务的 Shell 里执行。刚执行完 `&` 的状态无法告诉你后台任务最终是否成功。

**练习二，暂停和恢复前台程序**。打开一个单独的终端，确认 `jobs` 为空，逐步操作。

1. 运行 `sleep 60`，按 `Ctrl+Z` 暂停它，提示符重新出现。
2. 执行 `jobs -l`，记下方括号中的作业号，状态通常为 `Stopped`。
3. 假如作业号为 `1`，执行 `bg %1` 让它在后台继续。再查 `jobs`，状态通常变为 `Running`。
4. 在计时结束前执行 `fg %1`，再按 `Ctrl+C` 中断前台的 `sleep`。若它已自然结束，`jobs` 中就没有该任务了。

后台任务仍可能把输出写到当前终端。从终端读取输入还可能导致作业暂停。`&` 本身也不保证关闭终端后任务会继续运行。

<a id="s4"></a>

## 005 · 用 `coproc` 做一次双向问答

普通管道把一个命令的输出送到另一个命令的输入。Bash 的 `coproc` 可以启动一个异步协同进程，并提供两条方向相反的管道。把 `BOT` 当成服务端，站在调用者的角度记住下图。

```text
当前 Bash ──── 写 BOT[1] ────→ BOT 的标准输入
当前 Bash ←─── 读 BOT[0] ───── BOT 的标准输出
```

下面是一个完整的请求和回复。请整段执行，最后一次写入用于通知 BOT 可以退出。

```bash
(
  coproc BOT {
    IFS= read -r question
    printf 'reply: <%s>\n' "$question"
    IFS= read -r ack
  }
  pid=$BOT_PID
  printf '%s\n' 'linux lab' >&"${BOT[1]}"
  IFS= read -r -u "${BOT[0]}" answer
  printf '%s\n' "$answer"
  printf '%s\n' done >&"${BOT[1]}"
  wait "$pid"
)
```

预期得到 `reply: <linux lab>`。`read -u` 从指定的文件描述符读一行，`IFS=` 保留两端空白，`-r` 保留反斜杠。先保存 `BOT_PID`，并让 BOT 等待确认，能避免它过早退出，导致调用者读取时相关变量或描述符已不可用。

如果双方都先等待对方发送一行，流程就会停住。排查时逐步标出“谁先写、是否写了换行、谁在读、谁先退出”。`coproc` 是 Bash 扩展，此例要用 Bash 运行。

<a id="s5"></a>

## 006–007 · 同一个命令名到底调用了谁

`cd` 必须能改变当前 Shell 的工作目录，所以 Bash 提供了内建的 `cd`。`ls` 通常是外部程序。对于 `printf`，系统里可能同时有 Bash 内建版本和独立可执行文件。

```bash
type -a cd printf ls
type -P ls
help cd
```

`type -a` 会列出同名的别名、函数、内建命令和可执行文件。`type -P` 强制按 `PATH` 查找外部程序。想读 Bash 内建命令的帮助，优先用 `help`。对没有斜杠的普通命令名，Bash 在解析时可先展开别名，执行时依次考虑函数、内建命令和 `PATH` 中的程序。

**别名练习**。在新开的交互式 Bash 中逐行输入，每次等到提示符再输入下一行。

```bash
alias review_list='ls -ld --'
type review_list
review_list /etc
unalias review_list
```

`type` 会显示别名定义，接下来只列出 `/etc` 目录本身。Bash 在**读取命令**时展开别名，所以把定义和调用塞在同一行可能失败。非交互式 Bash 默认不展开别名。需要按位置处理参数时，用函数更清楚。

<a id="s6"></a>

## 008 · 闭卷自测

<details>
<summary>1. 为什么运行脚本中的 cd 后，终端里的当前目录通常没变？</summary>

用 `bash script.sh` 启动了一个新 Bash，脚本中的 `cd` 只改变它自己的目录。若确实要让当前 Shell 执行一份可信文件里的命令，可用 `source ./script.sh`。这也会让其中的赋值、选项甚至 `exit` 影响当前 Shell。

</details>

<details>
<summary>2. 如何让目录切换失败时跳过后续操作，同时保证工作目录不变？</summary>

用 `(cd /etc && pwd)` 这种结构。`&&` 负责成功条件，圆括号负责隔离目录变化。仅用分号会在切换失败后继续执行。

</details>

<details>
<summary>3. 后台运行 false 后立即查看退出状态，为什么可能得到 0？</summary>

异步启动返回的状态为 0。可以运行 `( false & pid=$!; wait "$pid"; printf '%s\n' "$?" )` 来取得任务自身的状态，预期为 1。

</details>

<details>
<summary>4. 向 BOT 发了一行却收不到回复，先检查什么？</summary>

从调用者看，要写入 `BOT[1]` 并读取 `BOT[0]`。确认写入包含换行、对方已经执行输出、双方没有同时在等待读取。最后再查协同进程是否已提前退出。

</details>

延伸查阅 [Bash 手册](https://man7.org/linux/man-pages/man1/bash.1.html) 的 `Lists`、`Coprocesses`、`ALIASES` 和 `JOB CONTROL`。本机可直接运行 `help jobs`、`help wait` 和 `help coproc`。

[返回目录](../README.md)

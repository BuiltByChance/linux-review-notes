# 07 · 环境变量、作用域与启动文件

> 对应目录 `007`「环境变量」的 001–007。以下实验使用 Ubuntu 交互式 Bash 的默认选项，均无需改动个人配置文件。

为什么在终端能打印出一个变量，脚本却读不到？为什么刚刚 `export` 过，打开另一个终端又消失了？先厘清三个问题。

| 你关心的现象 | 应检查什么 | 快速验证 |
| --- | --- | --- |
| 在函数里修改变量，返回后外面的值变了吗 | 作用域 | 函数内有没有用 `local` |
| 当前 Bash 启动的程序能读到吗 | 是否导出 | 对比 `declare -p NAME` 和 `printenv NAME` |
| 下次启动时还有吗 | 新进程从哪里继承环境，启动时会读取哪些配置 | 分别判断新 Bash 是否登录、是否交互 |

<a id="s1"></a>

## 001–002 · 一个名字，三个可见范围

程序启动时会获得一组 `名称=值`，这组数据构成它的环境。Bash 从自己的环境中导入这些名字，并给它们加上导出属性。你后来新建的普通 Shell 变量默认只留在 Bash 内部。

- **Shell 全局变量**在当前 Shell 的顶层定义，函数通常也能访问。这里的“全局”只针对这个 Shell 的变量作用域。
- **函数局部变量**用 `local` 声明，在本次函数调用期间遮住外层同名变量。Bash 使用动态作用域，该函数调用的其他函数也可能看到这个局部值。
- **环境变量**随程序的启动传递给它。子程序修改自己那份值，不会自动更新父进程或旁边已经打开的终端。

### 练习一 · 先猜函数会打印什么颜色

```bash
(
  unset review_color
  review_color=blue
  show_color() { printf '%s\n' "$review_color"; }
  demo_color() {
    local review_color=red
    show_color
  }
  demo_color
  show_color
)
```

结果先是 `red`，然后是 `blue`。第一次调用 `show_color` 时，`demo_color` 还在执行，所以读到了它的局部变量。第二次调用时，局部变量已经随函数返回而消失。去掉 `local` 再试，两次都会打印 `red`。

<a id="s2"></a>

## 003–004 · 从定义到导出

| 操作 | 示例 | 含义 |
| --- | --- | --- |
| 给变量赋值 | `name='linux lab'` | 等号两边不留空格，单引号保留字面值 |
| 读取变量 | `printf '%s\n' "${name}.txt"` | 双引号保留参数边界，花括号标出变量名 |
| 检查属性 | `declare -p name` | 输出含 `-x` 代表已经导出 |
| 导出变量 | `export name` | 随后启动的程序可以从环境中取得它 |
| 仅对一个程序赋值 | `name=once printenv name` | 这次 `printenv` 读到 `once`，外层原值保留 |
| 取消导出 | `export -n name` | 保留 Shell 中的值，后续程序不再继承它 |
| 移除变量 | `unset name` | 在当前作用域移除该变量 |

### 练习二 · 分清 `( ... )` 与 `bash -c`

外层圆括号隔离实验，内层圆括号用来检查复制出的子 Shell。`bash -c` 后的单引号让里面的变量由新 Bash 展开。

```bash
(
  unset REVIEW_MODE
  REVIEW_MODE=parent
  ( printf 'A=%s\n' "$REVIEW_MODE" )
  bash -c 'printf "B=%s\n" "${REVIEW_MODE-unset}"'
  export REVIEW_MODE
  bash -c 'printf "C=%s\n" "$REVIEW_MODE"; REVIEW_MODE=child'
  REVIEW_MODE=once printenv REVIEW_MODE
  printf 'D=%s\n' "$REVIEW_MODE"
)
```

| 预期输出 | 原因 |
| --- | --- |
| `A=parent` | 圆括号中的子 Shell 复制了外层的变量，包含未导出的普通变量 |
| `B=unset` | 新 Bash 的进程环境里还没有这个名字，`${REVIEW_MODE-unset}` 给出备用文本 |
| `C=parent` | 经过 `export`，新启动的 Bash 能读到它 |
| `once` | 命令前的临时赋值只对这一次 `printenv` 生效 |
| `D=parent` | 子进程的赋值和临时覆盖都没有改变外层的值 |

**容易误判的情况**。写成 `bash -c "echo $REVIEW_MODE"` 时，外层 Bash 会先把变量展开，再把拼好的命令交给新 Bash。即使未导出，也可能打印出值。验证继承时可直接用 `printenv REVIEW_MODE`。

<a id="s3"></a>

## 005–006 · 常用变量能帮你解决什么问题

| 名称 | 典型用途 | 容易混淆的地方 |
| --- | --- | --- |
| `HOME` | 找到当前用户的家目录，例如 `"$HOME/.bashrc"` | `"~/.bashrc"` 里的波浪号不会被 Bash 展开 |
| `PWD`、`OLDPWD` | 查看当前和上一次工作目录 | `cd -` 通常回到 `OLDPWD`，`pwd -P` 能查看解析符号链接后的物理路径 |
| `PATH` | 按从左到右的次序查找外部命令 | 命令名含斜杠时直接按路径执行，别名和函数也可能先于外部命令生效 |
| `LANG`、`LC_ALL` | 影响消息语言、排序等本地化行为 | 非空 `LC_ALL` 会覆盖具体类别和 `LANG` 的选择 |
| `SHELL`、`BASH_VERSION` | 前者通常记录登录 Shell，后者给出当前 Bash 版本 | 即使启动了另一个解释器，`SHELL` 仍可能保持原值 |

只需要一个变量时，用 `printenv PATH` 或 `printf '%s\n' "$PATH"` 单独检查。整份环境可能包含访问令牌等私密内容，公开求助前应先删去敏感值。

### 场景一 · 命令找不到，或启动了另一个版本

```bash
type -a bash
type -P bash
printf '%s\n' "$PATH" | tr ':' '\n'
```

先看 `type -a` 有没有同名别名或函数，再看 `type -P` 找到的外部命令路径，最后按顺序核对搜索目录。如果刚刚移动了某个程序，可用 `hash -r` 清除当前 Bash 的命令路径缓存，再查一次。

如果个人程序放在自己管理的 `$HOME/.local/bin`，下面的实验会把它追加到路径末尾，并避免重复追加。只在本次实验中生效。

```bash
(
  bin="$HOME/.local/bin"
  case ":$PATH:" in
    *":$bin:"*) ;;
    *) export PATH="${PATH:+$PATH:}$bin" ;;
  esac
  printenv PATH | tr ':' '\n' | grep -Fx -- "$bin"
)
```

预期能看到该目录，即使它尚未创建。`${PATH:+$PATH:}` 只在旧值非空时放入旧路径和分隔符。这样可以保留系统目录，也避免意外加上一个空的搜索项。实际使用前要确认目录存在并且里面的文件可信。

### 场景二 · 只想让一次排序得到固定结果

```bash
printf '%s\n' a Z b A | LC_ALL=C sort
```

在 Ubuntu 上预期依次输出 `A`、`Z`、`a`、`b`。这里的 `LC_ALL=C` 仅作用于 `sort`，它按 C 区域设置的字节顺序排序。下一条命令仍沿用原来的语言环境。

<a id="s4"></a>

## 007 · 让配置在需要的时候生效

`export` 解决的是后续子程序的继承问题。想让新会话也能获得设置，要找出它启动时会执行哪些文件。

| 启动方式 | 默认会读取什么 | 适合放什么 |
| --- | --- | --- |
| 交互式登录 Bash，例如 `bash -l` | 先读 `/etc/profile`，再依次查找 `~/.bash_profile`、`~/.bash_login`、`~/.profile`，只读第一个存在且可读的个人文件 | 需要登录时设置的用户环境 |
| 交互式非登录 Bash，例如许多终端窗口 | Ubuntu 上通常读取 `/etc/bash.bashrc` 和 `~/.bashrc` | 交互式别名、提示符以及仅终端需要的设置 |
| 普通本地非交互式 Bash，例如 `bash script.sh` | 通常继承启动者的环境，若设置了 `BASH_ENV`，还会读取它指向的文件 | 脚本需要的配置和参数应明确传入 |

部分登录配置会主动加载 `~/.bashrc`。排查时检查文件里实际执行了什么。尤其要注意，新建 `~/.bash_profile` 可能让原本生效的 `~/.profile` 被跳过。上表适用于以 `bash` 名称启动的常见场景，`sh`、远程执行和系统服务有各自的启动规则。

**判断当前会话**。先判断是否交互，再单独检查是否登录，两种属性可以同时成立。

```bash
case "$-" in
  *i*) printf 'interactive\n' ;;
  *)   printf 'non-interactive\n' ;;
esac
if shopt -q login_shell; then
  printf 'login\n'
else
  printf 'non-login\n'
fi
```

### 练习三 · 比较执行文件与加载文件

只创建一份临时配置，退出实验时自动清理。

```bash
(
  cfg=$(mktemp) || exit 1
  trap 'rm -f -- "$cfg"' EXIT
  printf '%s\n' 'export REVIEW_TERM=ready' > "$cfg"
  unset REVIEW_TERM
  bash "$cfg"
  printf 'bash=%s\n' "${REVIEW_TERM-unset}"
  source "$cfg"
  printf 'source=%s\n' "$REVIEW_TERM"
  printenv REVIEW_TERM
)
```

预期依次输出 `bash=unset`、`source=ready`、`ready`。`bash "$cfg"` 在新进程中执行文件。`source "$cfg"` 在实验当前的 Shell 中执行同一份文件，所以下一条 `printenv` 也能继承设置。`source` 会执行文件里的所有命令，只对已核对内容的可信文件使用。

## 闭卷自测

<details>
<summary>1. 普通变量在圆括号里能读到，为什么新启动的程序看不到？</summary>

圆括号复制当前 Shell 的执行环境，包含普通变量。新程序启动时只通过进程环境接收已导出的变量或本次命令前临时指定的变量。可以先执行 `export NAME`，再用 `printenv NAME` 核对。

</details>

<details>
<summary>2. 想保留 Bash 里的值，又不想让新程序继续继承它，怎么做？</summary>

用 `export -n NAME` 取消导出。然后用 `declare -p NAME` 查看当前 Bash 的值和属性，再用 `printenv NAME` 确认新进程看不到它。已经启动的进程仍有自己原来的副本。

</details>

<details>
<summary>3. 为什么在一个终端导出变量后，旁边已经打开的终端没有变化？</summary>

环境随程序启动传递。两个终端里的 Shell 各有自己的环境，现有进程不会自动同步。即使后来再开窗口，也要看启动它的父进程是谁，以及它会读取哪些启动文件。

</details>

<details>
<summary>4. 登录后读不到写在 ~/.profile 里的配置，先排查哪三件事？</summary>

确认实际使用的解释器是 Bash，确认是否为登录 Shell，再检查 `~/.bash_profile` 或 `~/.bash_login` 是否已经被优先选中。若仍不符，继续检查后续加载的其他文件是否重写了变量。

</details>

延伸查阅 [Bash 手册](https://man7.org/linux/man-pages/man1/bash.1.html) 的 `INVOCATION`、`FUNCTIONS` 和 `ENVIRONMENT`。本机可直接运行 `help local`、`help export` 和 `help source`。Ubuntu 的系统级配置还可对照本机 `man bash`。

[返回目录](../README.md)

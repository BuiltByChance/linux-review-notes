# 09 · 用户、组与文件权限

> 对应目录 `009` · 000 身份与权限｜001 用户管理｜002 用户组｜003 文件与目录｜004 chmod 作业｜005 复盘

同事用 `ls -l` 确认文件对所有人可读，你执行 `cat project/report.txt` 却收到 `Permission denied`。一个容易漏掉的条件是，访问这个文件时，进程得先走过路径上的每个目录。

<a id="s1"></a>

## 000–002 · 先看谁在访问

Linux 用数值标识用户和组。UID 表示用户，GID 表示组。用户有一个主组，还可以属于多个附加组。做访问判断时，要关注**发起操作的进程**当前持有哪些身份。

```bash
id
id -nG
getent passwd "$(id -un)"
getent group "$(id -gn)"
```

- `id` 打印当前进程的用户、主组和组列表，`id -nG` 只显示组名。`id 用户名` 则从账户信息中查询指定用户。
- `getent passwd` 的记录依次包括用户名、密码占位字段、UID、GID、说明、家目录和登录 Shell。`getent` 可以查询系统配置的多种账户来源。
- `getent group` 的最后一列可能为空。用户的主组由账户记录里的 GID 指定，因此该列不能当成完整成员名单。

### 管理命令怎么读

以下是 Ubuntu 上的**管理操作示例**，会改变账户或组。练习时无需创建账户。`learner` 和 `study` 均为虚构名称。

| 需求 | 示例 | 检查点 |
| --- | --- | --- |
| 创建用户 | `sudo adduser learner` | 交互式设置账户，确认家目录和默认 Shell |
| 修改登录 Shell | `sudo usermod -s /bin/bash learner` | 先核对路径和 `/etc/shells`，再用 `getent passwd learner` 验证 |
| 创建组 | `sudo addgroup study` | 用 `getent group study` 确认 |
| 追加到附加组 | `sudo usermod -aG study learner` | `-a` 表示追加，单用 `-G` 可能丢失原有附加组 |
| 退出某个附加组 | `sudo deluser learner study` | 有两个参数，改动的是组成员关系 |
| 删除账户 | `sudo deluser learner` | 先检查进程、文件归属与备份。Ubuntu 默认通常保留其家目录 |

组成员变更后，已经运行的 Shell 可能仍保留原来的组列表。先对比 `id` 和 `id "$(id -un)"`，再完整注销、重新登录并核对。删除账户后，遗留文件仍记录原 UID，后续重用该 UID 可能产生意外的访问权限。参见 [Ubuntu 用户管理](https://ubuntu.com/server/docs/how-to/security/user-management/) 和 [usermod 选项](https://man7.org/linux/man-pages/man8/usermod.8.html)。

<a id="s2"></a>

## 003 · 先选对一组权限，再判断动作

假设 `ls -ld project project/report.txt` 显示以下结果。

```text
drwxr-x--- 2 lin study 4096 May 10 09:00 project
-rw-r----- 1 lin study   12 May 10 09:05 project/report.txt
```

`-rw-r-----` 可以拆成 `- | rw- | r-- | ---`。第一位表示类型，`-` 是普通文件，`d` 是目录。后面三组依次属于所有者 `u`、所属组 `g`、其他人 `o`。这里所有者是 `lin`，所属组是 `study`。

只考虑传统权限位时，普通用户按顺序选**一组**权限。当前用户匹配所有者就看 `u`，否则所属组匹配主组或任一附加组就看 `g`，其余看 `o`。命中后不会再从其他组补权限。[Linux 路径解析手册](https://man7.org/linux/man-pages/man7/path_resolution.7.html)说明了逐级查找的过程。

| 权限 | 对普通文件 | 对目录 |
| --- | --- | --- |
| `r`，4 | 读文件内容 | 列出目录中的名称 |
| `w`，2 | 修改文件内容 | 配合 `x`，创建、删除或重命名目录项 |
| `x`，1 | 允许尝试直接执行，还需格式、解释器和挂载选项等条件 | 搜索目录中的已知名称、穿过目录、`cd` 进入 |

假设上层路径都可穿过，`study` 组中除 `lin` 外的成员能列出 `project`，也能读取报告。他们不能直接写入报告，也不能在 `project` 里新建文件。如果把目录改成 `drwxr-----`，组成员仍可能看到文件名，但因缺少目录的 `x` 而无法打开报告。

**改内容和改名字是两种操作。** 常规情况下，删除或重命名一个目录项取决于父目录的 `w+x`。文件自身只读，名字也可能被移走。带粘滞位的共享目录（例如通常的 `/tmp`）还有额外限制。编辑器如果通过新建临时文件再重命名来保存，也会受到目录权限影响。

<a id="s3"></a>

## 004 · chmod 作业

给定一份内部报告，作者能读写，同组只能读，其他人无权访问。文件权限应为 `rw- r-- ---`，即 `(4+2) 4 0`，写成 `640`。所在目录若要让同组能列出并读取其中的文件，但不能添加或删除条目，可设为 `750`。

| 命令 | 如何理解 |
| --- | --- |
| `chmod 640 report.txt` | 一次指定三组基本权限 |
| `chmod u=rw,g=r,o= report.txt` | 用符号表达同一目标，`=` 指定这一组的权限 |
| `chmod g+w report.txt` | 在现有权限上给所属组增加写权限 |
| `chmod o-rwx report.txt` | 去掉其他人的三种权限 |
| `chgrp study report.txt` | 修改所属组，需具备相应资格。`chmod` 只改模式位 |

### 实验 · 同一份文件，两种访问结果

在 **Linux 原生文件系统**上使用普通用户运行整段。此实验只操作新建的临时目录，用子 Shell 隔离 `umask`，结束时仅清理刚创建的文件和空目录。具备特权的进程可能跳过部分检查。

```bash
(
  set -e
  lab=$(mktemp -d /tmp/linux-mode.XXXXXXXXXX)
  cd -- "$lab"
  umask 027
  mkdir project
  printf 'draft\n' > project/report.txt
  stat -c '%a %n' project project/report.txt

  chmod g+w project/report.txt
  stat -c '%a %n' project/report.txt
  chmod 640 project/report.txt
  chmod u-x project
  command ls -1 project
  if cat project/report.txt; then
    printf '读取成功，请检查是否使用了特权账户或特殊挂载\n'
  else
    printf '目录缺少搜索权限，读取失败\n'
  fi

  chmod u+x project
  cat project/report.txt
  rm -- project/report.txt
  rmdir -- project
  cd /
  rmdir -- "$lab"
)
```

**先预测，再对照。** 常规 Ubuntu 环境中，初始两行分别为 `750 project` 与 `640 project/report.txt`，增加组写入后显示 `660`。拿掉所有者的目录 `x` 后，`ls -1` 能列出 `report.txt`，第一次 `cat` 报权限错误。即使组位还有 `x`，所有者也不能借用。恢复 `u+x` 后读出 `draft`。

初始权限来自创建程序请求的模式，扣除 `umask` 屏蔽的位。没有父目录默认 ACL 时，通常对普通文件算 `0666 & ~0027 = 0640`，对目录算 `0777 & ~0027 = 0750`。这是按位屏蔽。已有文件不会随 `umask` 改变。可查 [umask 手册](https://man7.org/linux/man-pages/man2/umask.2.html) 和 [chmod 手册](https://man7.org/linux/man-pages/man1/chmod.1.html)。

<a id="s4"></a>

## 005 · 用一次排查做复盘

遇到权限报错，先辨别是读取、原地写入、执行，还是在目录内增删文件。用 `id` 查当前进程，再用 `ls -ld` 逐层看路径。如果已安装 `namei`，可用 `namei -l 路径` 一次展开。基本权限都合适时，再查扩展 ACL、只读挂载、`noexec` 等条件。直接递归设置 `777` 会扩大访问范围，还会给普通数据文件加上执行位。

<details>
<summary>1. 文件权限是 064，所有者正好也在所属组中。他能读取文件吗？</summary>

仅按传统权限位判断，不能。所有者命中第一组 `0`，后面的 `6` 和 `4` 对他不生效。

</details>

<details>
<summary>2. 想让同组成员能通过已知文件名读取报告，但不能列出目录，怎样设置？</summary>

例如目录 `710`，文件 `640`，两者的所属组都指向目标组，所有上层目录也要允许穿过。组成员有目录的 `x` 和文件的 `r`。文件名能被猜到，敏感内容仍需依靠文件自身权限保护。

</details>

<details>
<summary>3. 如何把已知为 640 的普通文件改为 660，只改变一个权限位？</summary>

`chmod g+w report.txt`。之后用 `stat -c '%a' report.txt` 验证。若要允许整组在目录里创建新文件，还要单独检查目录的组权限。

</details>

<details>
<summary>4. 为什么管理员能查到我已加入新组，旧终端里的 id 却没变？</summary>

账户数据库已更新，旧进程仍保留原有组列表。完整重新登录后，用新会话中的 `id` 验证。

</details>

[返回目录](../README.md)

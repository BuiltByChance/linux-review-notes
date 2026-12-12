# 按问题速查 · 先找证据，再下结论

把右两列遮住，读完现象先说出一条检查命令。下面假设在 Ubuntu 的 Bash 中操作，`report`、`app.log`、`tree` 等名称按手头任务替换。查询输出可能含个人信息，分享前先检查。

## 终端和文件

| 现象或问题 | 第一条命令 | 接下来怎么判断 |
| --- | --- | --- |
| 不知道当前是哪套系统 | `cat /etc/os-release` | 看 `ID` 和 `VERSION_ID`，内核另查 `uname -r`。[系统身份](notes/00-linux.md#s1) |
| 在教程里有的命令，本机却表现不同 | `type -a ls` | 看别名、函数和外部程序的先后，再查工具版本。[命令解析](notes/06-shell.md#s5) |
| 路径看起来不对 | `pwd -P` | 对照 `pwd`，排除逻辑路径中符号链接造成的差异。[路径](notes/04-files.md#s2) |
| 复制后少了隐藏配置 | `ls -A backup` | `*` 默认不匹配前导点。核对是否多套了一层目录。[目录复制](notes/04-files.md#s4) |
| 想知道 `*.log` 选中了谁 | `printf '<%s>\n' *.log` | 先看每个参数。若输出字面量，留意没有匹配项或模式被引用的情况。[通配符](notes/04-files.md#s3) |
| 链接还在但读取失败 | `readlink latest` | 以链接所在目录为基准解析相对目标，再查目标是否存在。[软硬链接](notes/04-files.md#s5) |
| 日志改名后看不到新记录 | `tail -n 20 -F app.log` | GNU `tail -F` 按名称重试打开。按 `Ctrl+C` 结束。[查看日志](notes/04-files.md#s6) |

## 进程、磁盘和日志

| 现象或问题 | 第一条命令 | 接下来怎么判断 |
| --- | --- | --- |
| 后台运行了，结果成功了吗 | `jobs -l` | 用启动它的 Shell 执行 `wait` 并读退出状态。刚执行 `&` 的结果不代表任务成功。[后台作业](notes/06-shell.md#s3) |
| 一个瞬间 CPU 很高 | `top` | 等几次刷新，对照同一 PID 的运行时长和 `ps` 平均值。按 `q` 退出。[进程](notes/05-system.md#s1) |
| 数据目录还在，磁盘好像不对 | `findmnt -T .` | 在目标目录里看挂载点、来源和文件系统。目录存在不能证明挂载正常。[挂载](notes/05-system.md#s2) |
| 写入报空间不足 | `df -h .` | 查 `df -i .` 看 inode，再在相应小目录用 `du -sh .` 汇总。[空间差异](notes/05-system.md#s3) |
| 日志里错误行很多 | `grep -nF 'ERROR' app.log` | 先看字段结构，再限定级别列，区分包含关键词与真正的错误。[文本统计](notes/05-system.md#s4) |
| 想确认备份能恢复 | `tar -tzf report.tar.gz` | 检查成员路径，再解到独立空目录，用 `diff -r` 比对。[归档](notes/05-system.md#s5) |

## 环境、软件和身份

| 现象或问题 | 第一条命令 | 接下来怎么判断 |
| --- | --- | --- |
| 终端里的变量在脚本里为空 | `declare -p REVIEW_ENV` | 看是否有导出属性，再用 `printenv REVIEW_ENV` 确认子程序能否读到。[变量](notes/07-environment.md#s2) |
| 改了配置，新窗口仍没生效 | `shopt -q login_shell && echo login` | 还要看 `$-` 是否含 `i`，据此检查对应启动文件。[启动规则](notes/07-environment.md#s4) |
| 找不到已安装程序 | `type -a tree` | 对照 `dpkg-query -L tree` 和 `PATH`。程序名与包名可能不同。[软件包](notes/08-packages.md#s1) |
| 安装时将移除其他包 | `apt-get -s install tree` | 看 `Remv`、`Inst`、`Conf`，弄清依赖变化再操作。[安装计划](notes/08-packages.md#s2) |
| 新加入用户组却仍访问失败 | `id` | 当前进程组列表与账号记录可能不同，完整重新登录后再查。[用户组](notes/09-permissions.md#s1) |
| 文件有读权限却打不开 | `ls -ld . report report/note.txt` | 每级目录都要有搜索权限。还要确认命中的权限组。[路径权限](notes/09-permissions.md#s2) |

## Vim 和服务器

| 现象或问题 | 第一步 | 接下来怎么判断 |
| --- | --- | --- |
| 刚才在 Vim 里误删一行 | `Esc` 后按 `u` | 核对撤销范围，必要时 `Ctrl+R` 重做。[编辑模式](notes/10-vim.md#s1) |
| 想批量修改又怕误伤长单词 | `:%s/\<old\>/new/gn` | 先数匹配处，再将结尾 `gn` 改为 `gc` 逐个确认。[替换](notes/10-vim.md#s4) |
| 服务正在运行，但网页 404 | 看响应状态与请求路径 | 已收到 HTTP 应答，核对资源路径和大小写。[本机练习](notes/11-server.md#s1) |
| HTTPS 证书尚未生效 | `date -u` | 先核对时钟，再看证书有效期、域名与信任链。[TLS](notes/11-server.md#s2) |
| Windows 里装了多个 Linux | PowerShell 执行 `wsl.exe -l -v` | 先选对发行版，进入 Bash 查 `/etc/os-release`。[WSL](notes/11-server.md#s3) |

[返回目录](README.md) · [课次索引](INDEX.md) · [综合实验](practice/README.md)

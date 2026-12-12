# 综合实验 · 给下一班同事留一份可恢复的故障报告

早班应用偶尔超时。你有一份九行日志，要告诉下一班同事两件事。**哪个接口出错最频繁？最慢的那次错误属于哪个接口？** 两个问题的答案可能不同。

建议预留 25 分钟。先读题独立完成，再用脚本检查，最后展开参考解。需要 Ubuntu 或类似的 GNU/Linux 环境，安装 Bash、GNU 核心工具、grep、awk、diffutils、tar 和 gzip。练习在本地完成，无需联网、安装服务或使用 `sudo`。

## 1　领一份独立数据

将仓库下载到本地，在仓库根目录打开 **Bash**。建议用普通用户。可以先读 [lab.sh](lab.sh) 查看它做了什么。

```bash
lab=$(bash practice/lab.sh init) && cd -- "$lab" && pwd
```

确认打印了 `/tmp/linux-review.随机字符` 形式的目录，且下面两条命令能列出日志和隐藏文件，再继续。建议保留目录名，换终端时用它找回进度。

```bash
ls -la source
cat -n source/events.log
```

初始化只在新临时目录生成样例、标记和检查器副本。每次运行都会得到不同目录。不要在仓库根目录直接做题。

## 2　交付要求

数据按**时间、级别、接口、毫秒数**分成四列，列间可能有多个空格。日志中某个接口名也含有 `ERROR`。接口名里出现这个词不代表请求失败。

| 步骤 | 要留下的结果 | 遇到困难时回看 |
| --- | --- | --- |
| 1 | 保留 `source` 原样，在 `backup` 直接放同名独立副本，包括 `.label`。不使用链接代替副本 | [文件复制](../notes/04-files.md) |
| 2 | 新建 `report`。把第二列为 `ERROR` 的行按接口计数，降序写入 `report/counts.txt`。每行格式为 `次数 接口`，中间恰好一个空格，无表头 | [文本统计](../notes/05-system.md) |
| 3 | 仅在错误请求中选出耗时最大的一条，写入 `report/slowest.txt`。格式为 `毫秒数 接口` | [数值排序](../notes/05-system.md) |
| 4 | 用一次性的环境变量 `REVIEW_ENV=staging` 让新 Bash 写出报告第一行 `env=staging`。用 Vim 或其他编辑器添加第二行 `status=ready`。文件名为 `report/note.txt` | [变量](../notes/07-environment.md) · [Vim](../notes/10-vim.md) |
| 5 | 报告目录权限设为 `750`，三个报告文件均为 `640`。三份文件都用 Linux 换行符，保留末尾换行 | [权限](../notes/09-permissions.md) |
| 6 | 在练习目录创建符号链接 `latest`，保存的相对目标为 `report/counts.txt` | [链接](../notes/04-files.md) |
| 7 | 在练习目录创建 `report.tar.gz`，包含 `report/` 目录项和三个文件。成员名统一以 `report/` 开头，省去前缀 `./`。解压到独立空目录并对比 | [归档与恢复](../notes/05-system.md) |

这里练的是权限位。外层临时目录仍然只有创建者可以进入，所以即便 `report` 为 `750`，其他用户也不能通过这条路径访问它。真正交接时还需选择合适的共享位置和所属组。

## 3　检查成果

在练习目录运行，可重复检查。

```bash
bash lab.sh check
```

检查器给出 10 项结果。它读取样例、文件内容、权限、链接和归档，通过标准输出比较归档内容，不会解包覆盖你的文件。得分 10/10 时返回 0，存在待改项时返回 1，目录或参数错误时返回 2。脚本只检查结果，不能判断你实际用了哪条命令、是否亲手练过 Vim 或做过恢复演练。

<details>
<summary>第一层提示 · 先看中间结果</summary>

- 用 `ls -A` 看隐藏文件。复制整个目录与复制里面的内容，落盘层级不同。
- 先运行 `awk '$2 == "ERROR" {print $3, $4}' source/events.log`，应有六条记录。
- `uniq -c` 统计相邻的相同行。压缩成计数后要再排一次序。要去掉计数前的对齐空格，可以用 `awk '{print $1, $2}'`。
- `sort -n` 按数字比较，`sort -r` 反向。先过滤再选最大值。
- 如果只剩最后一项未通过，检查打包后是否又编辑了报告。

</details>

<details>
<summary>第二层提示 · 参考解，建议在刚初始化的目录逐段运行</summary>

### 复制与统计

```bash
cp -a source/. backup/
mkdir report
awk '$2 == "ERROR" {print $3}' source/events.log |
  sort | uniq -c | sort -nr | awk '{print $1, $2}' > report/counts.txt
awk '$2 == "ERROR" {print $4, $3}' source/events.log |
  sort -nr | head -n 1 > report/slowest.txt
cat report/counts.txt report/slowest.txt
```

预期前 3 行是计数，末行是最慢的一条错误。`/docs` 虽然用了 1300 毫秒，级别却是 `INFO`。

```text
3 /pay
2 /cart
1 /search
650 /search
```

### 让新 Bash 读取变量

```bash
REVIEW_ENV=staging bash -c 'printf "env=%s\n" "$REVIEW_ENV"' > report/note.txt
```

用 `vim --clean report/note.txt` 打开，按 `G` 到末行，按小写 `o` 新开下一行，输入 `status=ready`，按 `Esc`，再输入 `:wq` 并回车。没有 Vim 时也可用以下命令完成这一步。两种方法选一个。

```bash
printf 'status=ready\n' >> report/note.txt
```

### 设置权限、建链接、打包

```bash
chmod 750 report
chmod 640 report/*.txt
ln -s report/counts.txt latest
readlink latest
tar -czf report.tar.gz report/
tar -tzf report.tar.gz
```

### 独立恢复并验收

```bash
restore=$(mktemp -d ./restore.XXXXXXXX) &&
  tar -xzf report.tar.gz -C "$restore" &&
  diff -r report "$restore/report" &&
  printf '恢复后内容一致\n'
bash lab.sh check
```

`diff` 对比文件内容。这里的检查器另查原报告的权限，归档内的属主、权限和时间戳不计入内容一致性评分。

</details>

## 4　给下一班同事的三句话

先关掉答案，自己写三句话。分别说清最多错误、最慢错误、证据能支持到哪里。

<details>
<summary>参考交接记录</summary>

九条请求中有六条标记为错误，`/pay` 占三条。最慢的错误来自 `/search`，耗时 650 毫秒。这一小段记录只支持比较错误次数与单次耗时，判断长期故障原因还要看更长时间的流量、错误率和相关日志。

</details>

**再练一次**　回到仓库根目录重新运行初始化命令，尝试只看题目得到满分。临时目录可能被系统清理，想保留成果就先复制自己的归档。清理时核对 `pwd` 和最初记录的目录名，仅处理本次练习产生的目录。

[返回目录](../README.md)

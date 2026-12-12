# 11 · 没有桌面时，怎样确认服务正常

> 对应目录 `011` 的 000–004。`000` 只有“后置”提示，放在收尾阅读。`002` 的标题为 `ssl`，这里按 SSL / TLS 整理。SSH 用于辨析，练习案例均为补充。

<a id="s1"></a>

## 001　从“装了一台服务器”到“服务能用”

Server 可以指承担服务角色的机器，也可以指在某个地址上响应请求的程序。Ubuntu Server 通常不预装完整图形桌面。带桌面的 Ubuntu 也可以运行服务。

假设你在自己的 Ubuntu 虚拟机里维护一个网页。遇到“服务打不开”，要先把描述换成可验证的问题。

| 从哪里看 | 只读观察 | 这一步能证明什么 |
| --- | --- | --- |
| 操作系统 | `cat /etc/os-release`、`ps -p 1 -o comm=` | 确定发行版和 1 号进程，判断能否沿用 systemd 的管理命令 |
| 服务管理器 | `systemctl status nginx --no-pager` | 如果已安装并交给 systemd 管理，可查本机这个单元的状态 |
| 近期日志 | `journalctl -u nginx -n 20 --no-pager` | 在有权限的情况下查看最近的启动信息与错误 |
| 应用本身 | 对自己配置的本地测试网址发一个请求 | 核对状态码和正文是否与期望一致 |

`nginx` 是本节的假定服务名，练习无需安装它。遇到 `Unit ... could not be found`，先查包与单元名。若系统提示没有以 systemd 启动，先确认运行环境。一个服务显示 `active`，也可能因为站点目录填错而返回 404。

### 小实验　亲手制造一次 404

需要 Linux、Python 3 和 curl。在自己机器的两个 Bash 终端练习。第一个终端只向本机回环地址提供一个新建临时目录中的文件，不会公开家目录内容。

**终端 A**　执行后保持前台运行。若端口已被占用，换一个空闲高位端口，两端同步修改。看到启动信息后再继续。

```bash
(
  d=$(mktemp -d) || exit 1
  printf 'linux-review\n' > "$d/ready.txt" || exit 1
  python3 -m http.server 18765 --bind 127.0.0.1 --directory "$d"
)
```

**终端 B**　依次请求存在和不存在的文件。

```bash
curl --noproxy '*' -i http://127.0.0.1:18765/ready.txt
curl --noproxy '*' -i http://127.0.0.1:18765/missing.txt
```

第一次应看到 `200` 和 `linux-review`，第二次应看到 `404`。回到 A 对比两条请求日志，然后按 `Ctrl+C` 停止练习服务器。再请求一次 `ready.txt`，若没有其他进程接手端口，通常会提示连接失败。记录三个结果的差异。

| 结果 | 已经完成的步骤 | 下一步看哪里 |
| --- | --- | --- |
| 200 且正文正确 | 连上了服务，并取得预期资源 | 记作正常基准 |
| 404 | 已经收到了 HTTP 响应 | 检查 URL、目录、文件名和大小写 |
| 连接失败 | 这次没有取得 HTTP 响应 | 对照终端 A 的进程、绑定地址和端口 |

本例传输的是 HTTP 明文，只演示本机请求。`python3 -m http.server` 适合临时试验，结束后停止进程。参见 [Python http.server 文档](https://docs.python.org/3/library/http.server.html)。

<a id="s2"></a>

## 002　SSL、TLS、HTTPS、SSH 各指什么

| 名称 | 用途 | 易混点 |
| --- | --- | --- |
| SSL | 较早的安全传输协议家族 | SSLv3 已被弃用。“SSL 证书”这一俗称仍常见 |
| TLS | 保护通信机密性和完整性，支持验证对端身份 | 现代 HTTPS 通常使用 TLS |
| HTTPS | 受 TLS 保护的 HTTP | 服务器证书验证通过后，应用仍可能返回 404 或 500 |
| SSH | 安全远程登录与命令执行等 | 使用独立的协议与主机密钥信任机制，不能把 `ssl` 和 `ssh` 当作同义词 |

以浏览器访问一个普通 HTTPS 网站为例，先定位服务并建立连接，在 TLS 握手中协商参数、验证服务端身份并建立会话密钥，然后交换受保护的 HTTP 数据。客户端通常会核对证书信任链、有效期和访问的主机名。

**诊断题**　明明网址正确，为什么换一台新装的虚拟机就提示证书尚未生效？先用 `date -u` 检查系统时钟，再检查证书有效期、主机名和本机信任库。跳过证书检查会失去身份验证，不能解决导致报错的原因。

参考 · [SSLv3 弃用说明](https://www.rfc-editor.org/rfc/rfc7568.html) · [TLS 1.3 规范](https://www.rfc-editor.org/rfc/rfc8446.html) · [curl 证书验证](https://curl.se/docs/sslcerts.html) · [Ubuntu OpenSSH](https://documentation.ubuntu.com/server/how-to/security/openssh-server/)

<a id="s3"></a>

## 003　Windows 用户怎样选择 WSL 和虚拟机

WSL 允许在 Windows 中运行 Linux 环境。WSL 2 在受管理的轻量虚拟机中使用 Linux 内核。WSL 1 和 WSL 2 实现不同，先查当前发行版使用哪一代。

在 **Windows PowerShell** 中执行以下查询。

```powershell
wsl.exe --list --verbose
wsl.exe --status
```

如果列表里某一项恰好叫 `Ubuntu`，才使用 `wsl.exe -d Ubuntu` 进入该发行版。进入 **Linux Bash** 后检查下面几项。

```bash
uname -r
grep '^PRETTY_NAME=' /etc/os-release
pwd
findmnt -T "$HOME" -o TARGET,SOURCE,FSTYPE
ps -p 1 -o comm=
```

- 练 Bash、文本处理、Vim、基本权限时，WSL 2 很方便。优先把练习文件放到 Linux 家目录或 `/tmp`，Windows 挂载目录的权限和大小写行为可能不同。
- 练 ISO 引导、安装器分区、完整虚拟机快照或多个虚拟网卡时，用独立虚拟机更容易直接观察这些对象。
- 练服务管理时先看 1 号进程。系统是否运行 systemd 取决于具体发行版和配置。

参考 · [WSL 基本命令](https://learn.microsoft.com/zh-cn/windows/wsl/basic-commands) · [两代 WSL 的差异](https://learn.microsoft.com/zh-cn/windows/wsl/compare-versions) · [跨文件系统工作](https://learn.microsoft.com/zh-cn/windows/wsl/filesystems)

<a id="s4"></a>

## 004　结课自测

1. 一个进程还在，为什么不能直接说网页正常？举出本章实验中的证据。
2. 访问 HTTPS 地址时，证书主机名不符和 HTTP 404 分别应该先查什么？
3. 在 PowerShell 里怎样知道有几个 Linux 发行版，怎样知道当前 Ubuntu 的版本？
4. 在 WSL 里练 `chmod`，结果与教程不同，应该先把实验移到哪里重试？

<details>
<summary>查看答案</summary>

1. 第一个终端一直在运行，第二个请求依然返回 404。程序状态、连接和具体资源是三个检查点。
2. 前者先核对访问域名和证书包含的名称。后者已经收到应用层应答，先核对请求路径与资源映射。
3. `wsl.exe -l -v` 能列出已安装发行版以及 WSL 代数，进入目标发行版后读取 `/etc/os-release` 才得到 Ubuntu 版本。
4. 在 Linux 文件系统上的新临时目录里以普通用户重复实验，结合 `findmnt -T .` 和 `id` 比较环境。

</details>

接下来可用 [综合实验](../practice/README.md) 把文件、权限、环境、日志分析和归档串起来。

[返回目录](../README.md)

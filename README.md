# crane-xray — Xray VLESS+WS 节点镜像（Crane Cloud 乌干达）

在 [cranecloud.io](https://cranecloud.io) 上部署一个 VLESS + WebSocket 节点。
容器内 Xray 监听 **8080**，WS 路径 **/tk-rail**，UUID 由环境变量传入。

> 状态：源码已就绪，**本地实测通过**（见下）。尚未构建镜像、未推送、未部署——
> 构建与推送需用户提供凭证后按「构建路径」一节操作。

## 文件清单

| 文件 | 说明 |
| --- | --- |
| `Dockerfile` | 多阶段构建：`ghcr.io/xtls/xray-core:latest` 拷二进制进 `alpine:3.20`，`EXPOSE 8080` |
| `config.json` | VLESS inbound，监听 `0.0.0.0:8080`，WS 路径占位符 `__WS_PATH__`，UUID 占位符 `__UUID__` |
| `entrypoint.sh` | 要求 `$UUID`，`$WS_PATH` 默认 `/tk-rail`，sed 注入后 `exec xray run` |
| `.github/workflows/docker-build-push.yml` | GitHub Actions 构建并推送到 Docker Hub（amd64），见「构建路径」 |
| `README.md` | 本文件 |

**文件里只有占位符，没有任何真实 UUID。** 真实 UUID 由用户在 Crane 面板以环境变量填入，
绝不写进仓库、镜像或聊天记录。

## 部署（Crane 面板）

- **镜像名**：`<dockerhub-username>/crane-xray:latest`
  （把 `<dockerhub-username>` 换成实际 Docker Hub 用户名；若改推 GHCR 则为
  `ghcr.io/<github-username>/crane-xray:latest`）
- **端口**：`8080`（容器监听端口；Crane 会分配 `*.renu-01.cranecloud.io` 域名并做 443 TLS 终结）
- **环境变量**：
  | 变量 | 必填 | 说明 |
  | --- | --- | --- |
  | `UUID` | 是 | VLESS 客户端 UUID（部署时在 Crane 面板填入真实值） |
  | `WS_PATH` | 否 | 默认 `/tk-rail`；不填即用默认值 |
- **订阅链接**（部署拿到域名后自行拼接，`<domain>` 为 Crane 分配的域名）：
  `vless://<UUID>@<domain>:443?encryption=none&security=tls&sni=<domain>&type=ws&host=<domain>&path=%2Ftk-rail#Crane-UG`

## 本地验证（2026-12-04 实测，已通过）

环境：本机 Linux x86_64，无 Docker/Podman。下载官方最新稳定版
**Xray 26.11.9**（`Xray-linux-64.zip`，`676eaf6`，go1.27.3 linux/amd64），
用改编后的 `config.json` 填入一个**临时测试 UUID**（仅本地测试用，不进仓库）实测：

```bash
# 1. 配置校验
./xray run -test -config test-config.json   # => Configuration OK. (exit 0)

# 2. 实际跑起来（监听 127.0.0.1:8080），再 curl
./xray run -config test-config.json &
curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8080/
# => 404  （根路径无服务，符合预期）

curl -s -o /dev/null -w "%{http_code}\n" \
  -H "Connection: Upgrade" -H "Upgrade: websocket" \
  -H "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==" -H "Sec-WebSocket-Version: 13" \
  http://127.0.0.1:8080/tk-rail
# => 101  （正确 WS 路径握手成功）

curl -s -o /dev/null -w "%{http_code}\n" \
  -H "Connection: Upgrade" -H "Upgrade: websocket" \
  -H "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==" -H "Sec-WebSocket-Version: 13" \
  http://127.0.0.1:8080/wrong
# => 404  （错误路径拒绝，符合预期）
```

另验证 `entrypoint.sh`：`sh -n` 语法通过；同款 sed 注入在临时副本上实测，
`__UUID__` / `__WS_PATH__` 均被正确替换为 UUID 与 `/tk-rail`。

注：Xray 26.11.9 启动时会打印一条 WS 传输已弃用（建议迁 XHTTP）的警告，
不影响本次 VLESS+WS 使用。

## 构建路径（无本地 Docker，如何构建 amd64 镜像并推 Docker Hub）

### 推荐：A. GitHub Actions（首选，零成本、零本地依赖）

- **为什么首选**：仓库公开时 Actions 分钟数免费不限量（私有仓免费 2,000 分钟/月）；
  GitHub 官方 runner 是 x86_64，无需 qemu 交叉编译，构建一次约 2–5 分钟；
  每次打 `v*` 标签自动构建推送，改配置只需改源码再打标签。
- **所需凭证**（全部由用户在网页上创建，助手不经手密码）：
  1. **GitHub 账号**：用户已有 GitHub 账号（用户名 `2720480371`）；新建仓库
     `crane-xray`（公开即可；公开仓镜像源码可见，但 UUID 不在仓库里，所以安全），
     把本目录 4 个文件推上去。
  2. **Docker Hub 账号**：需用户注册（免费，邮箱注册免卡；公开镜像仓库不限量，
     私有仓免费 1 个）。在 Docker Hub「Account Settings → Security → Access Tokens」
     新建一个 **Read & Write** 的 Access Token——**用 token，不用登录密码**。
  3. **GitHub 仓库 Secrets**（仓库 Settings → Secrets and variables → Actions → New repository secret）：
     `DOCKERHUB_USERNAME` = Docker Hub 用户名；`DOCKERHUB_TOKEN` = 上一步的 Access Token。
- **步骤**：
  1. 建 GitHub 仓库 `crane-xray`，推送本目录全部文件（含 `.github/workflows/`）。
  2. 按上表在仓库里加好两个 Secrets。
  3. 打标签并推送：`git tag v1.0.0 && git push origin v1.0.0`（或在 Actions 页点 Run workflow 手动跑）。
  4. 去 Actions 页确认绿勾，镜像即为 `<dockerhub-username>/crane-xray:latest`。
- **替代推送目标（可省 Docker Hub 账号）**：把登录步骤换成 GHCR
  （`docker/login-action` 用 `registry: ghcr.io`，用户名 `${{ github.actor }}`，
  密码 `${{ secrets.GITHUB_TOKEN }}`），镜像名为 `ghcr.io/2720480371/crane-xray:latest`；
  需在仓库 Settings → Actions → General 把 Workflow permissions 设为 Read and write，
  并把 GHCR 包设为 Public，Crane 才能免登录拉取。

### 备选：B. 用户自有 x86_64 服务器原生构建（Dotdotnetworks，0809.one）

- 用户已购 Dotdotnetworks 12C/8G 服务器（`103.141.0.196`，Ubuntu 24.04，x86_64），
  在上面装 Docker 后可直接原生构建 amd64 镜像，无需 qemu，几分钟完成。
- 步骤：`ssh` 上服务器 → `apt install docker.io`（或官方脚本）→ 把本目录传上去 →
  `docker login`（Docker Hub 用户名 + Access Token）→
  `docker build -t <dockerhub-username>/crane-xray:latest .` →
  `docker push <dockerhub-username>/crane-xray:latest`。
- 所需凭证：服务器 root SSH（用户已有）、Docker Hub 用户名 + Access Token（同 A）。
- 注意：该服务器在跑 NewAPI/sub2api 生产服务，构建只是临时占用少量 CPU/磁盘，
  构建完不留容器、不影响生产；不要在上面长期跑额外服务。

### 不推荐：C. Azure 学生 VM（ubuntu-centralus-vm）上交叉构建

- 该 VM 是 **ARM64**（Standard_B2pts_v2，2 核突发 / **1GB 内存**，Central US，`20.9.46.98`），
  构建 amd64 镜像必须用 `docker buildx + qemu-user-static` 模拟 x86_64。
- **可行性**：技术上可行，但不推荐——① qemu 模拟构建比原生慢 5–10 倍，
  这个小镜像也预计要 10–30 分钟；② 1GB 内存很紧张，Docker + buildx + qemu
  模拟容易 OOM（尤其 B2pts 是突发 CPU，积分耗尽后会被限速）；③ 还要在 VM 上装 Docker、
  配 buildx 构建器，步骤多、失败点多。
- 如坚持要走这条路，步骤：`ssh azureuser@20.9.46.98`（密钥已在本机
  `~/workspace/browser_downloads/sess-1571445049/`）→ 装 Docker → 
  `docker run --privileged --rm tonistiigi/binfmt --install amd64` →
  `docker buildx create --use` →
  `docker buildx build --platform linux/amd64 -t <dockerhub-username>/crane-xray:latest --push .`。
- 更合理的变通用法：如果 Crane 节点本身是 ARM64 架构，可直接在该 VM 上原生构建
  `linux/arm64` 镜像，几分钟完成——但 Crane 乌干达节点架构未确认，部署前需先确认，
  默认仍按 amd64。

### 其他免卡免费云构建（均不如 A）

- **GitLab CI**：免费 400 CI 分钟/月，同样可用，但要另建 GitLab 账号和仓库，多一套凭证。
- **Google Cloud Build**：每天 120 分钟免费构建，但须开通结算账号（虽不扣费仍需绑卡验证），不合“免卡”要求。
- **Docker Hub Automated Builds**：已于 2023 年停用，不可用。
- 结论：已有 GitHub 账号的前提下，A 路径凭证最少、步骤最少。

## 所需凭证清单（汇总，构建前由用户准备）

| 凭证 | 用途 | 状态 |
| --- | --- | --- |
| GitHub 账号 `2720480371` + 新建仓库 `crane-xray` | 托管源码、跑 Actions | 账号已有，仓库待建 |
| Docker Hub 账号（免费注册，免卡） | 存放镜像供 Crane 拉取 | 待用户注册（或改用 GHCR，见 A 节替代方案） |
| Docker Hub Access Token（Read & Write） | Actions 登录 Docker Hub 推送 | 待用户在 Docker Hub 网页创建 |
| GitHub 仓库 Secrets：`DOCKERHUB_USERNAME`、`DOCKERHUB_TOKEN` | 工作流读取凭证 | 待用户在仓库设置里添加 |
| 真实 UUID | 部署时填 Crane 环境变量 `UUID` | 用户已另外生成，**不要**放进仓库/镜像 |

构建与推送完成后，在 Crane 面板新建应用 → 选 Docker 镜像部署 →
填镜像名 `<dockerhub-username>/crane-xray:latest` → 端口 `8080` →
环境变量 `UUID=<真实值>`（`WS_PATH` 不填即默认 `/tk-rail`）→ 拿到
`*.renu-01.cranecloud.io` 域名后按上节拼接订阅链接，再用真实客户端连通验证
（应返回 204/101 且出口 IP 为乌干达坎帕拉）。

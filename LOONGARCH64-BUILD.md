# Grafana 龙芯架构（LoongArch64）构建指南

## 概述

本文档说明如何为龙芯（LoongArch64）架构构建 Grafana。

## 已完成的工作

### 1. 添加构建系统支持

已将 `linux/loong64` 添加到 Grafana 官方构建系统配置中：

**文件**: `pkg/build/daggerbuild/backend/distributions.go`

```go
// 第 68 行：架构定义已存在
DistLinuxLoong64 Distribution = "linux/loong64"

// 第 364 行：新增构建配置
DistLinuxLoong64: BuildOptsNoCGO,
```

### 2. 创建构建脚本

创建了自动化构建脚本 `build-loong64.sh`，可以：
- 编译龙芯版本的后端二进制文件
- 打包完整的发行版
- 生成版本信息
- 创建 tar.gz 压缩包

## 快速开始

### 方法一：使用构建脚本（推荐）

```bash
# 1. 仅构建后端（快速）
./build-loong64.sh

# 2. 构建完整版本（包含前端）
yarn install
yarn build
./build-loong64.sh
```

### 方法二：手动编译

```bash
# 编译后端
GOOS=linux GOARCH=loong64 CGO_ENABLED=0 go build -o bin/grafana-server ./pkg/cmd/grafana-server
GOOS=linux GOARCH=loong64 CGO_ENABLED=0 go build -o bin/grafana-cli ./pkg/cmd/grafana-cli

# 构建前端（可选）
yarn install
yarn build
```

## 构建输出

### 当前构建结果

```
二进制文件:
- bin/grafana (296MB) - LoongArch 64位 ELF 可执行文件（主程序，包含所有功能）
- bin/grafana-server (1.7MB) - LoongArch 64位 ELF 可执行文件（服务器程序）
- bin/grafana-cli (1.7MB) - LoongArch 64位 ELF 可执行文件（命令行工具）

发行包:
- dist/grafana-{version}-linux-loong64.tar.gz (约 97MB)
```

**二进制文件说明**:
- `grafana`: 主程序，包含完整功能，推荐使用
- `grafana-server`: 独立的服务器程序，轻量级
- `grafana-cli`: 命令行管理工具，用于插件管理等操作

### 发行包结构

```
grafana-loong64/
├── bin/
│   ├── grafana            # 主程序（推荐）
│   ├── grafana-server     # 服务器程序
│   └── grafana-cli        # 命令行工具
├── conf/
│   ├── defaults.ini       # 默认配置
│   ├── sample.ini         # 配置示例
│   └── provisioning/      # 预配置目录
├── data/                  # 数据目录
├── plugins/               # 插件目录
├── public/                # 前端资源（如已构建）
├── scripts/               # 辅助脚本
└── VERSION                # 版本信息
```

## 在龙芯系统上部署

### 1. 传输文件

```bash
# 使用 scp 传输到龙芯服务器
scp dist/grafana-*-linux-loong64.tar.gz user@loongarch-server:/tmp/
```

### 2. 解压安装

```bash
# 在龙芯系统上执行
cd /opt
sudo tar xzf /tmp/grafana-*-linux-loong64.tar.gz
sudo mv grafana-loong64 grafana
```

### 3. 配置

```bash
cd /opt/grafana
sudo cp conf/sample.ini conf/custom.ini
sudo vi conf/custom.ini  # 根据需要修改配置
```

### 4. 运行

```bash
# 方式 1: 使用主程序（推荐）
cd /opt/grafana
./bin/grafana server

# 方式 2: 使用独立服务器程序
cd /opt/grafana
./bin/grafana-server

# 或创建 systemd 服务
sudo vi /etc/systemd/system/grafana.service
```

### Systemd 服务配置示例

```ini
[Unit]
Description=Grafana Server
Documentation=https://grafana.com/docs/
After=network.target

[Service]
Type=simple
User=grafana
Group=grafana
WorkingDirectory=/opt/grafana
ExecStart=/opt/grafana/bin/grafana server \
  --config=/opt/grafana/conf/custom.ini \
  --homepath=/opt/grafana
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

启动服务：

```bash
sudo systemctl daemon-reload
sudo systemctl enable grafana
sudo systemctl start grafana
sudo systemctl status grafana
```

## 技术说明

### CGO 状态

当前构建使用 `CGO_ENABLED=0`，原因：
- 龙芯架构的交叉编译工具链配置复杂
- 纯 Go 编译可以生成静态链接的二进制文件
- 大部分 Grafana 功能不依赖 CGO

### 限制

1. **SQLite 支持**: 由于禁用了 CGO，SQLite 数据库驱动可能受限
2. **某些插件**: 依赖 C 库的插件可能无法使用
3. **性能**: 某些场景下性能可能略低于启用 CGO 的版本

### 前端资源

- **不包含前端**: 仅后端二进制，适合 API 服务器或开发测试
- **包含前端**: 完整的 Web UI，需要先运行 `yarn build`

## 验证构建

### 检查二进制文件

```bash
# 查看文件信息
file bin/grafana-server

# 预期输出:
# bin/grafana-server: ELF 64-bit LSB executable, LoongArch, version 1 (SYSV),
# statically linked, BuildID[sha1]=..., with debug_info, not stripped
```

### 测试运行

```bash
# 查看版本
./bin/grafana -v

# 或
./bin/grafana-server -v

# 查看帮助
./bin/grafana --help
```

## 未来改进

### 启用 CGO 支持

如需启用 CGO，需要：

1. 安装龙芯交叉编译工具链
2. 配置 CC 和 CXX 环境变量
3. 修改 `distributions.go` 使用适当的构建选项

示例配置：

```go
func BuildOptsStaticLoong64(distro Distribution, experiments []string, tags []string) *GoBuildOpts {
    os, _ := OSAndArch(distro)
    return &GoBuildOpts{
        CC:                "/toolchain/loongarch64-linux-musl-cross/bin/loongarch64-linux-musl-gcc",
        CXX:               "/toolchain/loongarch64-linux-musl-cross/bin/loongarch64-linux-musl-g++",
        ExperimentalFlags: experiments,
        OS:                os,
        Arch:              "loong64",
        CGOEnabled:        true,
    }
}
```

### 添加到 CI/CD

可以将龙芯构建添加到 GitHub Actions 或其他 CI 系统中，实现自动化构建。

## 故障排除

### 问题：前端资源缺失

**症状**: 访问 Web UI 显示空白页面

**解决方案**:
```bash
yarn install
yarn build
./build-loong64.sh
```

### 问题：权限错误

**症状**: `Permission denied` 错误

**解决方案**:
```bash
chmod +x bin/grafana-server
chmod +x bin/grafana-cli
```

### 问题：端口占用

**症状**: `bind: address already in use`

**解决方案**:
```bash
# 修改配置文件中的端口
vi conf/custom.ini

[server]
http_port = 3001  # 改为其他端口
```

## 参考资源

- [Grafana 官方文档](https://grafana.com/docs/)
- [Go 交叉编译](https://golang.org/doc/install/source#environment)
- [龙芯开源社区](https://github.com/loongson)

## 贡献

如果您改进了龙芯版本的构建流程，欢迎提交 Pull Request 到 Grafana 官方仓库。

## 许可证

Grafana 使用 AGPL-3.0 许可证。详见 LICENSE 文件。

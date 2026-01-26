#!/bin/bash
# Grafana 龙芯版本构建脚本
# Build script for Grafana LoongArch64 version

set -e

echo "=========================================="
echo "Grafana 龙芯版本构建脚本"
echo "Grafana LoongArch64 Build Script"
echo "=========================================="
echo ""

# 设置变量
ARCH="loong64"
OS="linux"
OUTPUT_DIR="dist/grafana"
VERSION=$(git describe --tags --always --dirty 2>/dev/null || echo "dev")

echo "版本 (Version): $VERSION"
echo "架构 (Architecture): $OS/$ARCH"
echo "输出目录 (Output): $OUTPUT_DIR"
echo ""

# 1. 构建后端
echo "步骤 1/4: 构建后端二进制文件..."
echo "Step 1/4: Building backend binaries..."
GOOS=$OS GOARCH=$ARCH CGO_ENABLED=0 go build -ldflags="-w -s" -o bin/grafana ./pkg/cmd/grafana
GOOS=$OS GOARCH=$ARCH CGO_ENABLED=0 go build -ldflags="-w -s" -o bin/grafana-server ./pkg/cmd/grafana-server
GOOS=$OS GOARCH=$ARCH CGO_ENABLED=0 go build -ldflags="-w -s" -o bin/grafana-cli ./pkg/cmd/grafana-cli
echo "✓ 后端构建完成"
echo ""

# 2. 检查前端资源
echo "步骤 2/4: 检查前端资源..."
echo "Step 2/4: Checking frontend assets..."
if [ ! -d "public/build" ]; then
    echo "警告: 前端资源未构建"
    echo "Warning: Frontend assets not built"
    echo "如需完整版本，请先运行: yarn install && yarn build"
    echo "For complete build, run: yarn install && yarn build"
    echo ""
    echo "继续创建仅后端的包..."
    echo "Continuing with backend-only package..."
    FRONTEND_BUILT=false
else
    echo "✓ 前端资源已存在"
    FRONTEND_BUILT=true
fi
echo ""

# 3. 创建发行目录结构
echo "步骤 3/4: 创建发行包目录结构..."
echo "Step 3/4: Creating distribution directory structure..."
rm -rf "$OUTPUT_DIR"
mkdir -p "$OUTPUT_DIR"/{bin,conf,data,plugins,public,scripts}

# 复制后端二进制
cp bin/grafana "$OUTPUT_DIR/bin/"
cp bin/grafana-server "$OUTPUT_DIR/bin/"
cp bin/grafana-cli "$OUTPUT_DIR/bin/"

# 复制配置文件
cp -r conf/* "$OUTPUT_DIR/conf/" 2>/dev/null || echo "注意: conf 目录不存在"

# 复制公共资源
if [ "$FRONTEND_BUILT" = true ]; then
    cp -r public/* "$OUTPUT_DIR/public/"
else
    # 只复制必要的静态文件
    mkdir -p "$OUTPUT_DIR/public"
    [ -d "public/img" ] && cp -r public/img "$OUTPUT_DIR/public/"
    [ -d "public/emails" ] && cp -r public/emails "$OUTPUT_DIR/public/"
    [ -f "public/robots.txt" ] && cp public/robots.txt "$OUTPUT_DIR/public/"
fi

# 复制脚本
[ -d "scripts" ] && cp -r scripts/* "$OUTPUT_DIR/scripts/" 2>/dev/null || true

# 创建版本信息文件
cat > "$OUTPUT_DIR/VERSION" << EOF
Version: $VERSION
Architecture: $OS/$ARCH
Build Date: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
CGO Enabled: false
Frontend Built: $FRONTEND_BUILT
EOF

echo "✓ 目录结构创建完成"
echo ""

# 4. 创建压缩包
echo "步骤 4/4: 创建压缩包..."
echo "Step 4/4: Creating archive..."
cd dist
tar czf "grafana-${VERSION}-${OS}-${ARCH}.tar.gz" "grafana"
cd ..

echo "✓ 压缩包创建完成"
echo ""

# 显示结果
echo "=========================================="
echo "构建完成！Build Complete!"
echo "=========================================="
echo ""
echo "二进制文件 (Binaries):"
ls -lh bin/grafana bin/grafana-server bin/grafana-cli
echo ""
echo "发行包 (Distribution):"
ls -lh "dist/grafana-${VERSION}-${OS}-${ARCH}.tar.gz"
echo ""
echo "安装说明 (Installation):"
echo "1. 将压缩包传输到龙芯系统"
echo "   Transfer the archive to your LoongArch system"
echo ""
echo "2. 解压: tar xzf grafana-${VERSION}-${OS}-${ARCH}.tar.gz"
echo "   Extract: tar xzf grafana-${VERSION}-${OS}-${ARCH}.tar.gz"
echo ""
echo "3. 运行: cd grafana && ./bin/grafana-server"
echo "   Run: cd grafana && ./bin/grafana-server"
echo ""

if [ "$FRONTEND_BUILT" = false ]; then
    echo "⚠️  注意: 此包不包含前端资源"
    echo "⚠️  Note: This package does not include frontend assets"
    echo ""
    echo "如需完整版本，请先构建前端:"
    echo "For complete version, build frontend first:"
    echo "  yarn install"
    echo "  yarn build"
    echo "  ./build-loong64.sh"
    echo ""
fi

#!/bin/bash
# EEP Web Build Script

set -e

echo "=== EEP Web Build ==="

# 检查 haxe
if ! command -v haxe &> /dev/null; then
    echo "Haxe not found. Please install Haxe 4.3+"
    exit 1
fi

# 检查 lime
if ! command -v lime &> /dev/null; then
    echo "Lime not found. Installing via haxelib..."
    haxelib install lime
fi

# 安装依赖
echo "Installing haxelib dependencies..."
haxelib install flixel
haxelib install flixel-addons
haxelib install hscript-improved
haxelib install format
haxelib install markdown
haxelib install funkin-modchart

# 清理之前的构建
echo "Cleaning previous build..."
rm -rf export/html5

# 编译到 HTML5
echo "Building for HTML5..."
lime build project.xml html5 -release -final

echo "=== Build Complete ==="
echo "Output: export/html5/"
echo "Open export/html5/index.html in a browser to test"
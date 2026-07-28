#!/bin/bash

# QuillQuip Setup Script
# Sets up the complete development environment for QuillQuip

set -e  # Exit on any error

echo "🚀 Setting up QuillQuip..."
echo "================================"

# Check if we're in the right directory
if [ ! -f "requirements.txt" ]; then
    echo "❌ Error: requirements.txt not found. Please run this script from the QuillQuip project root."
    exit 1
fi

# Check if Python 3.8+ is installed
echo "🐍 Checking Python installation..."
python3 --version >/dev/null 2>&1
if [ $? -ne 0 ]; then
    echo "❌ Python 3.8+ is required. Please install Python first."
    echo "   Visit: https://www.python.org/downloads/"
    exit 1
fi

PYTHON_VERSION=$(python3 -c "import sys; print('.'.join(map(str, sys.version_info[:2])))")
REQUIRED_VERSION="3.8"

if [ "$(printf '%s\n' "$REQUIRED_VERSION" "$PYTHON_VERSION" | sort -V | head -n1)" != "$REQUIRED_VERSION" ]; then
    echo "❌ Python $REQUIRED_VERSION or higher is required. Found: $PYTHON_VERSION"
    exit 1
fi

echo "✅ Python $PYTHON_VERSION found"

# Check if Xcode Command Line Tools are installed (for macOS app development)
echo "🔨 Checking Xcode Command Line Tools..."
xcode-select --version >/dev/null 2>&1
if [ $? -ne 0 ]; then
    echo "❌ Xcode Command Line Tools are required for macOS app development."
    echo "   Install with: xcode-select --install"
    exit 1
fi
echo "✅ Xcode Command Line Tools found"

# Create virtual environment
echo "📦 Creating Python virtual environment for QuillQuip..."
if [ -d "venv" ]; then
    echo "⚠️  Virtual environment already exists. Removing and recreating..."
    rm -rf venv
fi

python3 -m venv venv
source venv/bin/activate

echo "✅ Virtual environment created"

# Upgrade pip
echo "📥 Upgrading pip..."
pip install --upgrade pip

# Install Python dependencies
echo "📥 Installing QuillQuip Python dependencies..."
echo "   This may take several minutes for large packages like PyTorch..."

# Install dependencies with progress
pip install -r requirements.txt

echo "✅ Python dependencies installed"

# Create .env file if it doesn't exist
if [ ! -f ".env" ]; then
    echo "⚙️  Creating QuillQuip .env file..."
    if [ -f ".env.example" ]; then
        cp .env.example .env
    else
        cat > .env << EOL
HOST=127.0.0.1
PORT=8000
DEBUG=True
MODEL_NAME=Qwen/Qwen2.5-3B-Instruct
AUTO_SELECT_MODEL_BY_RAM=True
MIN_RAM_GB_FOR_3B=16.0
MAX_LENGTH=1024
TEMPERATURE=0.7
API_TIMEOUT=90
MAX_TEXT_LENGTH=5000
USE_4BIT_QUANTIZATION=False
ENABLE_MODEL_WARMUP=True
EOL
    fi
    echo "✅ .env file created"
else
    echo "⚠️  .env file already exists, skipping creation"
fi

# Create .gitignore if it doesn't exist
if [ ! -f ".gitignore" ]; then
    echo "📝 Creating .gitignore..."
    cat > .gitignore << EOL
# Python
__pycache__/
*.py[cod]
*$py.class
*.so
.Python
build/
develop-eggs/
dist/
downloads/
eggs/
.eggs/
lib/
lib64/
parts/
sdist/
var/
wheels/
*.egg-info/
.installed.cfg
*.egg

# Virtual Environment
venv/
env/
ENV/

# Environment Variables
.env
.env.local
.env.development
.env.test
.env.production

# IDE
.vscode/
.idea/
*.swp
*.swo
*~

# macOS
.DS_Store
.AppleDouble
.LSOverride

# Xcode
*.xcodeproj/project.xcworkspace/
*.xcodeproj/xcuserdata/
*.xcworkspace/xcuserdata/
DerivedData/
*.ipa
*.dSYM.zip
*.dSYM

# Model cache and data
.cache/
models/
*.bin
*.safetensors

# Logs
logs/
*.log

# Temporary files
tmp/
temp/
EOL
    echo "✅ .gitignore created"
fi

# Make scripts executable
echo "🔧 Making scripts executable..."
chmod +x scripts/*.sh
echo "✅ Scripts are now executable"

# Test the backend setup
echo "🧪 Testing QuillQuip backend setup..."
cd backend

# Quick import test
python3 -c "
try:
    import fastapi
    import torch
    import transformers
    print('✅ Core dependencies can be imported')
except ImportError as e:
    print(f'❌ Import error: {e}')
    exit(1)
"

cd ..

echo ""
echo "🎉 QuillQuip backend setup complete!"
echo "================================"
echo ""
echo "📋 Next steps:"
echo "1. 🚀 Start the QuillQuip backend:"
echo "   ./scripts/run_backend.sh"
echo ""
echo "2. 🍎 Set up the macOS app:"
echo "   - Open macos-app/QuillQuip.xcodeproj in Xcode"
echo "   - Select your development team"
echo "   - Build and run the QuillQuip app"
echo ""
echo "3. 🧪 Test the API:"
echo "   curl http://127.0.0.1:8000/health"
echo ""
echo "4. 📖 Access API documentation:"
echo "   http://127.0.0.1:8000/docs"
echo ""
echo "📚 For detailed instructions, check docs/ directory"
echo ""
echo "ℹ️  Default model: Qwen2.5-3B-Instruct (auto-falls back to 1.5B under 16GB RAM)."
echo "   Override MODEL_NAME in .env if you want a different Hugging Face instruct model."
echo ""
echo "🔧 To activate the virtual environment manually:"
echo "   source venv/bin/activate"
echo ""
echo "Happy coding with QuillQuip! 🎉"

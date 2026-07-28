#!/bin/bash

# Start the QuillQuip Backend
# This script starts the FastAPI server with the text processing model

set -e  # Exit on any error

echo "🚀 Starting QuillQuip Backend..."
echo "================================"

# Check if we're in the right directory
if [ ! -f "backend/main.py" ]; then
    echo "❌ Error: backend/main.py not found. Please run this script from the QuillQuip project root."
    exit 1
fi

# Check if virtual environment exists
if [ ! -d "venv" ]; then
    echo "❌ Virtual environment not found. Please run './scripts/setup.sh' first."
    exit 1
fi

# Activate virtual environment
echo "🐍 Activating virtual environment..."
source venv/bin/activate

# Check if backend dependencies are installed
echo "🔍 Checking dependencies..."
python3 -c "import fastapi, torch, transformers" 2>/dev/null
if [ $? -ne 0 ]; then
    echo "❌ Dependencies not installed. Run './scripts/setup.sh' first."
    exit 1
fi

# Check .env file
if [ ! -f ".env" ]; then
    echo "⚠️  .env file not found. Creating default configuration..."
    cat > .env << EOL
HOST=127.0.0.1
PORT=8000
DEBUG=True
MODEL_NAME=microsoft/DialoGPT-medium
MAX_LENGTH=512
TEMPERATURE=0.7
API_TIMEOUT=30
MAX_TEXT_LENGTH=2000
USE_4BIT_QUANTIZATION=True
COMPUTE_DTYPE=float16
EOL
fi

# Display system information
echo "💻 System Information:"
python3 -c "
import torch
import psutil
import platform

print(f'   OS: {platform.system()} {platform.release()}')
print(f'   Python: {platform.python_version()}')
print(f'   PyTorch: {torch.__version__}')
print(f'   CUDA Available: {torch.cuda.is_available()}')
if torch.cuda.is_available():
    print(f'   GPU: {torch.cuda.get_device_name(0)}')
    print(f'   GPU Memory: {torch.cuda.get_device_properties(0).total_memory // 1024**3}GB')

memory = psutil.virtual_memory()
print(f'   RAM: {memory.total // 1024**3}GB total, {memory.available // 1024**3}GB available')
"

echo ""
echo "🔧 Configuration:"
echo "   Host: $(grep '^HOST=' .env | cut -d'=' -f2)"
echo "   Port: $(grep '^PORT=' .env | cut -d'=' -f2)"
echo "   Model: $(grep '^MODEL_NAME=' .env | cut -d'=' -f2)"
echo "   Debug: $(grep '^DEBUG=' .env | cut -d'=' -f2)"
echo ""

# Start the backend server
echo "🌐 Starting QuillQuip API server..."
echo "   API URL: http://$(grep '^HOST=' .env | cut -d'=' -f2):$(grep '^PORT=' .env | cut -d'=' -f2)"
echo "   API Docs: http://$(grep '^HOST=' .env | cut -d'=' -f2):$(grep '^PORT=' .env | cut -d'=' -f2)/docs"
echo "   Health Check: http://$(grep '^HOST=' .env | cut -d'=' -f2):$(grep '^PORT=' .env | cut -d'=' -f2)/health"
echo ""
echo "⚠️  Model loading may take 30-60 seconds on first startup..."
echo "   Press Ctrl+C to stop the server"
echo ""

# Change to backend directory and start server
cd backend

# Start with Python module execution to ensure proper imports
python3 main.py

echo ""
echo "👋 QuillQuip Backend stopped."

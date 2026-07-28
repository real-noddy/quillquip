# QuillQuip Backend Production Dockerfile
# Multi-stage build for optimized production deployment

# Stage 1: Model Download and Preparation
FROM python:3.9-slim as model-stage

# Install git for model downloading
RUN apt-get update && apt-get install -y \
    git \
    git-lfs \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Set up working directory
WORKDIR /app

# Copy requirements for model download
COPY requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Download and prepare the model
RUN python -c "
from transformers import AutoTokenizer, AutoModelForCausalLM
import torch

model_name = 'Qwen/Qwen2.5-3B-Instruct'
print('Downloading model and tokenizer...')

# Download tokenizer
tokenizer = AutoTokenizer.from_pretrained(
    model_name,
    cache_dir='/app/models',
    trust_remote_code=True
)

# Download model
model = AutoModelForCausalLM.from_pretrained(
    model_name,
    cache_dir='/app/models',
    trust_remote_code=True,
    torch_dtype=torch.float16
)

print('Model downloaded successfully!')
"

# Stage 2: Production Image
FROM python:3.9-slim as production

# Set environment variables
ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1
ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies
RUN apt-get update && apt-get install -y \
    build-essential \
    curl \
    software-properties-common \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user for security
RUN groupadd -r quillquip && useradd -r -g quillquip quillquip

# Set up application directory
WORKDIR /app

# Copy requirements and install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy model files from model stage
COPY --from=model-stage /app/models /app/models

# Copy application code
COPY backend/ ./backend/
COPY scripts/ ./scripts/

# Set ownership
RUN chown -R quillquip:quillquip /app

# Create directories for logs and data
RUN mkdir -p /app/logs /app/data && \
    chown -R quillquip:quillquip /app/logs /app/data

# Switch to non-root user
USER quillquip

# Expose port
EXPOSE 8000

# Health check
HEALTHCHECK --interval=30s --timeout=30s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8000/health || exit 1

# Set default environment variables
ENV MODEL_NAME=Qwen/Qwen2.5-3B-Instruct
ENV MODEL_CACHE_DIR=/app/models
ENV LOG_LEVEL=INFO
ENV HOST=0.0.0.0
ENV PORT=8000
ENV USE_4BIT_QUANTIZATION=False

# Start command
CMD ["python", "-m", "backend.main"]

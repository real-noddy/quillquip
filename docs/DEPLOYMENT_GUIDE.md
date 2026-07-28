# QuillQuip Deployment Guide

## Table of Contents
1. [Overview](#overview)
2. [Deployment Environments](#deployment-environments)
3. [Prerequisites](#prerequisites)
4. [Backend Deployment](#backend-deployment)
5. [macOS App Distribution](#macos-app-distribution)
6. [Docker Deployment](#docker-deployment)
7. [Production Monitoring](#production-monitoring)
8. [Security Considerations](#security-considerations)
9. [Maintenance & Updates](#maintenance--updates)
10. [Troubleshooting](#troubleshooting)

## Overview

This guide covers the complete deployment process for QuillQuip, including both the backend AI service and the macOS application. QuillQuip can be deployed in several configurations depending on your needs.

### Architecture
- **Backend**: Python FastAPI service with AI model
- **Frontend**: Native SwiftUI macOS application
- **Communication**: Local HTTP API (localhost:8000)
- **Data**: All processing happens locally, no external dependencies

## Deployment Environments

### Development
- Single developer machine
- Direct execution of Python and Swift code
- Debug mode enabled
- Hot reloading and development tools

### Staging
- Production-like environment for testing
- Containers or system services
- Performance monitoring enabled
- Security hardening applied

### Production
- User-facing deployment
- Optimized for performance and stability
- Comprehensive monitoring and logging
- Automated updates and maintenance

## Prerequisites

### System Requirements

#### macOS (Required for all deployments)
- **macOS**: 12.0 (Monterey) or later
- **Xcode**: 14.0+ with Command Line Tools
- **Python**: 3.9 or later
- **Hardware**: 16GB RAM recommended, 50GB free disk space

#### Additional Tools
```bash
# Install Homebrew (if not already installed)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install required tools
brew install python@3.9 git git-lfs docker
```

### Code Signing Requirements (for distribution)
- **Apple Developer Account**: $99/year
- **Developer ID Application Certificate**: For app signing
- **Developer ID Installer Certificate**: For package signing
- **Notarization**: Apple ID with app-specific password

### Storage Requirements
- **Source Code**: 500MB
- **Dependencies**: 2GB
- **AI Models**: 10-20GB (depending on model choice)
- **Build Artifacts**: 5GB
- **Total**: ~30GB recommended free space

## Backend Deployment

### Method 1: System Service (Recommended for Production)

#### 1. Clone and Setup
```bash
# Clone repository
git clone https://github.com/your-org/quillquip.git
cd quillquip

# Create virtual environment
python3 -m venv venv
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt
```

#### 2. Configure Environment
```bash
# Create production configuration
cat > .env.production << EOF
MODEL_NAME=microsoft/DialoGPT-large
MODEL_CACHE_DIR=/opt/quillquip/models
LOG_FILE=/var/log/quillquip/backend.log
HOST=127.0.0.1
PORT=8000
DEBUG=false
ENABLE_PERFORMANCE_MONITORING=true
MEMORY_OPTIMIZATION_THRESHOLD=6000
EOF
```

#### 3. Deploy Backend
```bash
# Run deployment script
sudo ./deployment/scripts/deploy.sh production

# Verify service
curl http://localhost:8000/health
```

#### 4. macOS Service Configuration
```bash
# Copy service file
sudo cp deployment/macos/com.quillquip.backend.plist /Library/LaunchDaemons/

# Load and start service
sudo launchctl load /Library/LaunchDaemons/com.quillquip.backend.plist
sudo launchctl start com.quillquip.backend

# Verify service status
sudo launchctl list | grep quillquip
```

### Method 2: Manual Installation

#### 1. Create Installation Directory
```bash
sudo mkdir -p /opt/quillquip/{backend,models,logs,data}
sudo chown -R $(whoami):staff /opt/quillquip
```

#### 2. Install Backend
```bash
# Copy backend files
cp -r backend/ /opt/quillquip/
cp -r requirements.txt /opt/quillquip/

# Create virtual environment
cd /opt/quillquip
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

#### 3. Download AI Models
```bash
# Activate environment
source /opt/quillquip/venv/bin/activate

# Download models
python << EOF
from transformers import AutoTokenizer, AutoModelForCausalLM
import torch

model_name = "microsoft/DialoGPT-large"
cache_dir = "/opt/quillquip/models"

# Download tokenizer and model
tokenizer = AutoTokenizer.from_pretrained(model_name, cache_dir=cache_dir)
model = AutoModelForCausalLM.from_pretrained(
    model_name, 
    cache_dir=cache_dir,
    torch_dtype=torch.float16
)
print("Models downloaded successfully!")
EOF
```

#### 4. Start Backend Service
```bash
# Create startup script
cat > /opt/quillquip/start_backend.sh << 'EOF'
#!/bin/bash
cd /opt/quillquip
source venv/bin/activate
export PYTHONPATH=/opt/quillquip
export MODEL_CACHE_DIR=/opt/quillquip/models
export LOG_FILE=/opt/quillquip/logs/backend.log
exec python -m backend.main
EOF

chmod +x /opt/quillquip/start_backend.sh

# Start backend
/opt/quillquip/start_backend.sh
```

## macOS App Distribution

### Method 1: Build Installer Package (Recommended)

#### 1. Setup Code Signing
```bash
# Set environment variables (replace with your certificates)
export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAM_ID)"
export DEVELOPER_ID_INSTALLER="Developer ID Installer: Your Name (TEAM_ID)"
export DEVELOPMENT_TEAM="YOUR_TEAM_ID"
export APPLE_ID="your@email.com"
export APPLE_ID_PASSWORD="@keychain:AC_PASSWORD"  # App-specific password
```

#### 2. Build Installer
```bash
# Run installer build script
./scripts/build_macos_installer.sh

# Output will be in dist/QuillQuip-1.0.0.pkg
```

#### 3. Test Installer
```bash
# Install on test system
sudo installer -pkg dist/QuillQuip-1.0.0.pkg -target /

# Verify installation
ls -la /Applications/QuillQuip.app
launchctl list | grep quillquip
```

### Method 2: App Bundle Distribution

#### 1. Build App Bundle
```bash
# Build from Xcode
cd macos-app
xcodebuild -project QuillQuip.xcodeproj \
           -scheme QuillQuip \
           -configuration Release \
           -derivedDataPath build \
           -destination "generic/platform=macOS"

# App will be in build/Build/Products/Release/QuillQuip.app
```

#### 2. Code Sign App
```bash
# Sign the app bundle
codesign --force --deep --sign "$DEVELOPER_ID_APPLICATION" \
         --options runtime \
         --entitlements macos-app/QuillQuip/QuillQuip.entitlements \
         build/Build/Products/Release/QuillQuip.app

# Verify signature
codesign --verify --verbose build/Build/Products/Release/QuillQuip.app
```

#### 3. Create DMG (Optional)
```bash
# Create disk image
hdiutil create -size 100m -fs HFS+ -volname "QuillQuip" temp.dmg
hdiutil attach temp.dmg

# Copy app to mounted volume
cp -R build/Build/Products/Release/QuillQuip.app /Volumes/QuillQuip/

# Create final DMG
hdiutil detach /Volumes/QuillQuip
hdiutil convert temp.dmg -format UDZO -o dist/QuillQuip-1.0.0.dmg
rm temp.dmg
```

## Docker Deployment

### Development Environment

#### 1. Build Development Image
```bash
# Build backend image
docker build -f docker/Dockerfile -t quillquip-backend:dev .

# Run with development settings
docker run -d \
  --name quillquip-dev \
  -p 8000:8000 \
  -e DEBUG=true \
  -v $(pwd)/backend:/app/backend \
  quillquip-backend:dev
```

### Production Environment

#### 1. Production Deployment
```bash
# Deploy with docker-compose
cd docker
docker-compose -f docker-compose.yml up -d

# Check status
docker-compose ps
docker-compose logs quillquip-backend
```

#### 2. Configure Reverse Proxy
```bash
# Start with nginx proxy
docker-compose -f docker-compose.yml up -d nginx

# Verify proxy is working
curl -H "Host: localhost" http://localhost/health
```

### Scaling and Load Balancing

#### 1. Multiple Backend Instances
```yaml
# docker-compose.scale.yml
version: '3.8'
services:
  quillquip-backend:
    deploy:
      replicas: 3
    ports:
      - "8000-8002:8000"
```

#### 2. Load Balancer Configuration
```nginx
# nginx load balancer
upstream quillquip_backends {
    server 127.0.0.1:8000;
    server 127.0.0.1:8001;
    server 127.0.0.1:8002;
}

server {
    location / {
        proxy_pass http://quillquip_backends;
    }
}
```

## Production Monitoring

### Health Monitoring

#### 1. Health Check Script
```bash
#!/bin/bash
# health_check.sh

HEALTH_URL="http://localhost:8000/health"
LOG_FILE="/var/log/quillquip/health_check.log"

response=$(curl -s -w "%{http_code}" "$HEALTH_URL")
status_code="${response: -3}"

if [ "$status_code" = "200" ]; then
    echo "$(date): Backend healthy" >> "$LOG_FILE"
else
    echo "$(date): Backend unhealthy (HTTP $status_code)" >> "$LOG_FILE"
    # Restart service
    launchctl stop com.quillquip.backend
    sleep 5
    launchctl start com.quillquip.backend
fi
```

#### 2. Cron Job Setup
```bash
# Add to crontab
echo "*/5 * * * * /opt/quillquip/health_check.sh" | crontab -
```

### Performance Monitoring

#### 1. Prometheus Configuration
```yaml
# monitoring/prometheus.yml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'quillquip-backend'
    static_configs:
      - targets: ['localhost:8000']
    metrics_path: '/metrics'
```

#### 2. Grafana Dashboard
```json
{
  "dashboard": {
    "title": "QuillQuip Performance",
    "panels": [
      {
        "title": "Response Time",
        "type": "graph",
        "targets": [
          {
            "expr": "quillquip_response_time_seconds"
          }
        ]
      },
      {
        "title": "Memory Usage",
        "type": "graph",
        "targets": [
          {
            "expr": "quillquip_memory_usage_bytes"
          }
        ]
      }
    ]
  }
}
```

### Log Management

#### 1. Log Rotation
```bash
# /etc/newsyslog.d/quillquip.conf (macOS)
/opt/quillquip/logs/backend.log    root:wheel    644  7    100  *    GZ

# Restart newsyslog
sudo launchctl stop com.apple.newsyslogd
sudo launchctl start com.apple.newsyslogd
```

#### 2. Centralized Logging
```bash
# Forward logs to central server
tail -f /opt/quillquip/logs/backend.log | \
  nc your-log-server.com 514
```

## Security Considerations

### Network Security

#### 1. Firewall Configuration
```bash
# Allow only localhost connections
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --add /opt/quillquip/venv/bin/python
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --blockapp /opt/quillquip/venv/bin/python
```

#### 2. Port Binding
```python
# Ensure backend only binds to localhost
if __name__ == "__main__":
    uvicorn.run(
        "main:app",
        host="127.0.0.1",  # Never 0.0.0.0 in production
        port=8000,
        reload=False
    )
```

### File System Security

#### 1. Directory Permissions
```bash
# Secure installation directory
sudo chown -R root:wheel /opt/quillquip
sudo chmod -R 755 /opt/quillquip
sudo chmod 700 /opt/quillquip/models  # Restrict model access
```

#### 2. Service User
```bash
# Create dedicated service user (Linux)
sudo useradd -r -s /bin/false -d /opt/quillquip quillquip
sudo chown -R quillquip:quillquip /opt/quillquip/logs
sudo chown -R quillquip:quillquip /opt/quillquip/data
```

### Code Signing Verification

#### 1. Verify App Signature
```bash
# Check app signature
codesign --verify --verbose /Applications/QuillQuip.app
spctl --assess --verbose /Applications/QuillQuip.app
```

#### 2. Verify Backend Integrity
```bash
# Check backend file integrity
shasum -a 256 /opt/quillquip/backend/*.py > checksums.txt
shasum -c checksums.txt
```

## Maintenance & Updates

### Automated Updates

#### 1. Update Script
```bash
#!/bin/bash
# update_quillquip.sh

CURRENT_VERSION=$(curl -s http://localhost:8000/version | jq -r '.version')
LATEST_VERSION=$(curl -s https://api.quillquip.com/version | jq -r '.latest')

if [ "$CURRENT_VERSION" != "$LATEST_VERSION" ]; then
    echo "Update available: $CURRENT_VERSION -> $LATEST_VERSION"
    
    # Download update
    curl -L -o /tmp/quillquip-update.pkg \
         "https://releases.quillquip.com/QuillQuip-${LATEST_VERSION}.pkg"
    
    # Verify signature
    pkgutil --check-signature /tmp/quillquip-update.pkg
    
    # Install update
    sudo installer -pkg /tmp/quillquip-update.pkg -target /
    
    # Restart services
    sudo launchctl stop com.quillquip.backend
    sudo launchctl start com.quillquip.backend
    
    echo "Update completed successfully"
fi
```

#### 2. Scheduled Updates
```bash
# Add to crontab for weekly updates
echo "0 2 * * 0 /opt/quillquip/update_quillquip.sh" | crontab -
```

### Backup Procedures

#### 1. Configuration Backup
```bash
#!/bin/bash
# backup_config.sh

BACKUP_DIR="/opt/quillquip/backups/$(date +%Y%m%d)"
mkdir -p "$BACKUP_DIR"

# Backup configuration
cp -r /opt/quillquip/backend/config "$BACKUP_DIR/"
cp /Library/LaunchDaemons/com.quillquip.backend.plist "$BACKUP_DIR/"

# Create archive
tar -czf "$BACKUP_DIR.tar.gz" -C /opt/quillquip/backups "$(basename "$BACKUP_DIR")"
rm -rf "$BACKUP_DIR"

echo "Configuration backed up to $BACKUP_DIR.tar.gz"
```

#### 2. Model Backup
```bash
# Backup AI models (large files)
rsync -av --progress /opt/quillquip/models/ /backup/quillquip/models/
```

### Performance Tuning

#### 1. Model Optimization
```python
# backend/config/settings.py
class Settings:
    # Optimize for production
    TORCH_COMPILE = True
    ENABLE_QUANTIZATION = True
    MAX_CONCURRENT_REQUESTS = 10
    MEMORY_OPTIMIZATION_THRESHOLD = 6000
```

#### 2. System Optimization
```bash
# Increase file descriptor limits
echo "quillquip soft nofile 65536" >> /etc/security/limits.conf
echo "quillquip hard nofile 65536" >> /etc/security/limits.conf

# Optimize Python performance
export PYTHONOPTIMIZE=2
export PYTHONDONTWRITEBYTECODE=1
```

## Troubleshooting

### Common Issues

#### 1. Backend Won't Start
```bash
# Check Python environment
source /opt/quillquip/venv/bin/activate
python -c "import torch; print(torch.__version__)"

# Check dependencies
pip check

# Check model files
ls -la /opt/quillquip/models/

# Check permissions
ls -la /opt/quillquip/
```

#### 2. High Memory Usage
```bash
# Monitor memory usage
ps aux | grep python
sudo dtrace -n 'pid$target::malloc:entry { @[ustack()] = sum(arg0); }' -p $(pgrep python)

# Check model loading
curl http://localhost:8000/api/v1/model-status
```

#### 3. Slow Response Times
```bash
# Check system load
top -o cpu
iostat 1

# Check API performance
curl -w "@curl-format.txt" -o /dev/null -s http://localhost:8000/health

# Profile backend
python -m cProfile -o profile.prof backend/main.py
```

### Debugging Tools

#### 1. Log Analysis
```bash
# Real-time log monitoring
tail -f /opt/quillquip/logs/backend.log | grep ERROR

# Log aggregation
grep "$(date +%Y-%m-%d)" /opt/quillquip/logs/backend.log | \
  grep -E "(ERROR|CRITICAL)" > today_errors.log
```

#### 2. Performance Profiling
```python
# Add to backend for debugging
import cProfile
import pstats

def profile_endpoint():
    profiler = cProfile.Profile()
    profiler.enable()
    
    # Your code here
    
    profiler.disable()
    stats = pstats.Stats(profiler)
    stats.sort_stats('cumulative').print_stats(10)
```

#### 3. Memory Debugging
```bash
# Monitor memory leaks
valgrind --tool=memcheck --leak-check=full python backend/main.py

# Python memory profiling
python -m memory_profiler backend/main.py
```

### Recovery Procedures

#### 1. Service Recovery
```bash
# Complete service restart
sudo launchctl unload /Library/LaunchDaemons/com.quillquip.backend.plist
sleep 5
sudo launchctl load /Library/LaunchDaemons/com.quillquip.backend.plist

# Force kill if hung
sudo pkill -f "python.*backend"
```

#### 2. Database Recovery (if applicable)
```bash
# Clear cache and restart
rm -rf /opt/quillquip/data/cache/*
sudo launchctl restart com.quillquip.backend
```

#### 3. Full Reinstallation
```bash
# Backup user data
cp -r /Users/Shared/QuillQuip /tmp/quillquip_backup

# Uninstall
sudo launchctl unload /Library/LaunchDaemons/com.quillquip.backend.plist
sudo rm -rf /opt/quillquip
sudo rm -f /Library/LaunchDaemons/com.quillquip.backend.plist

# Reinstall
sudo installer -pkg QuillQuip-1.0.0.pkg -target /

# Restore user data
cp -r /tmp/quillquip_backup/* /Users/Shared/QuillQuip/
```

---

*This deployment guide is for QuillQuip version 1.0.0. For the latest deployment instructions, visit [quillquip.com/docs/deployment](https://quillquip.com/docs/deployment).*

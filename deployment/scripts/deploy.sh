#!/bin/bash

# QuillQuip Production Deployment Script
# Comprehensive deployment for both development and production environments

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
DEPLOYMENT_TYPE="${1:-development}"
TARGET_PLATFORM="${2:-$(uname -s | tr '[:upper:]' '[:lower:]')}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Deployment configurations
declare -A DEPLOYMENT_CONFIGS
DEPLOYMENT_CONFIGS[development]="development"
DEPLOYMENT_CONFIGS[staging]="staging"
DEPLOYMENT_CONFIGS[production]="production"

# Check if deployment type is valid
if [[ ! "${DEPLOYMENT_CONFIGS[$DEPLOYMENT_TYPE]+_}" ]]; then
    log_error "Invalid deployment type: $DEPLOYMENT_TYPE"
    log_info "Valid types: ${!DEPLOYMENT_CONFIGS[*]}"
    exit 1
fi

log_info "Starting QuillQuip deployment..."
log_info "Deployment type: $DEPLOYMENT_TYPE"
log_info "Target platform: $TARGET_PLATFORM"
log_info "Project directory: $PROJECT_DIR"

# Pre-deployment checks
check_prerequisites() {
    log_info "Checking prerequisites..."
    
    # Check if running as root for production
    if [[ "$DEPLOYMENT_TYPE" == "production" && "$EUID" -ne 0 ]]; then
        log_error "Production deployment must be run as root"
        exit 1
    fi
    
    # Check Python version
    if ! command -v python3 &> /dev/null; then
        log_error "Python 3 is required but not installed"
        exit 1
    fi
    
    local python_version=$(python3 --version | cut -d' ' -f2 | cut -d'.' -f1-2)
    if [[ "$(printf '%s\n' "3.9" "$python_version" | sort -V | head -n1)" != "3.9" ]]; then
        log_error "Python 3.9 or higher is required (found: $python_version)"
        exit 1
    fi
    
    # Check disk space (need at least 10GB for models)
    local available_space=$(df "$PROJECT_DIR" | awk 'NR==2 {print $4}')
    local required_space=10485760  # 10GB in KB
    
    if [[ "$available_space" -lt "$required_space" ]]; then
        log_error "Insufficient disk space. Need at least 10GB, available: $(($available_space / 1024 / 1024))GB"
        exit 1
    fi
    
    log_success "Prerequisites check passed"
}

# Setup directories and permissions
setup_directories() {
    log_info "Setting up directories..."
    
    case "$TARGET_PLATFORM" in
        "darwin")
            # macOS directories
            INSTALL_DIR="/Applications/QuillQuip.app/Contents/Resources"
            LOG_DIR="/Users/Shared/QuillQuip/logs"
            DATA_DIR="/Users/Shared/QuillQuip/data"
            MODEL_DIR="/Users/Shared/QuillQuip/models"
            ;;
        "linux")
            # Linux directories
            INSTALL_DIR="/opt/quillquip"
            LOG_DIR="/var/log/quillquip"
            DATA_DIR="/opt/quillquip/data"
            MODEL_DIR="/opt/quillquip/models"
            ;;
        *)
            log_error "Unsupported platform: $TARGET_PLATFORM"
            exit 1
            ;;
    esac
    
    # Create directories
    mkdir -p "$INSTALL_DIR" "$LOG_DIR" "$DATA_DIR" "$MODEL_DIR"
    
    # Set permissions based on platform and deployment type
    if [[ "$TARGET_PLATFORM" == "linux" ]]; then
        # Create quillquip user if it doesn't exist
        if ! id "quillquip" &>/dev/null; then
            useradd -r -s /bin/false -d "$INSTALL_DIR" quillquip
        fi
        
        chown -R quillquip:quillquip "$INSTALL_DIR" "$LOG_DIR" "$DATA_DIR" "$MODEL_DIR"
        chmod 755 "$INSTALL_DIR" "$DATA_DIR" "$MODEL_DIR"
        chmod 775 "$LOG_DIR"
    elif [[ "$TARGET_PLATFORM" == "darwin" ]]; then
        # Create _quillquip user if it doesn't exist (for production)
        if [[ "$DEPLOYMENT_TYPE" == "production" ]] && ! dscl . -read /Users/_quillquip &>/dev/null; then
            dscl . -create /Users/_quillquip
            dscl . -create /Users/_quillquip UserShell /usr/bin/false
            dscl . -create /Users/_quillquip RealName "QuillQuip Service"
            dscl . -create /Users/_quillquip UniqueID 299
            dscl . -create /Users/_quillquip PrimaryGroupID 299
        fi
        
        if [[ "$DEPLOYMENT_TYPE" == "production" ]]; then
            chown -R _quillquip:_quillquip "$LOG_DIR" "$DATA_DIR" "$MODEL_DIR"
        fi
    fi
    
    log_success "Directories setup completed"
}

# Install Python dependencies
install_dependencies() {
    log_info "Installing Python dependencies..."
    
    # Create virtual environment
    if [[ ! -d "$INSTALL_DIR/venv" ]]; then
        python3 -m venv "$INSTALL_DIR/venv"
    fi
    
    # Activate virtual environment
    source "$INSTALL_DIR/venv/bin/activate"
    
    # Upgrade pip
    pip install --upgrade pip
    
    # Install dependencies
    pip install -r "$PROJECT_DIR/requirements.txt"
    
    # Install additional production dependencies
    if [[ "$DEPLOYMENT_TYPE" == "production" ]]; then
        pip install gunicorn supervisor prometheus_client
    fi
    
    log_success "Dependencies installed"
}

# Copy application files
deploy_application() {
    log_info "Deploying application files..."
    
    # Copy backend code
    cp -r "$PROJECT_DIR/backend" "$INSTALL_DIR/"
    
    # Copy configuration files
    mkdir -p "$INSTALL_DIR/config"
    
    # Create environment-specific configuration
    cat > "$INSTALL_DIR/config/production.env" << EOF
MODEL_NAME=Qwen/Qwen2.5-3B-Instruct
AUTO_SELECT_MODEL_BY_RAM=True
USE_4BIT_QUANTIZATION=False
MODEL_CACHE_DIR=$MODEL_DIR
LOG_FILE=$LOG_DIR/backend.log
HOST=127.0.0.1
PORT=8000
DEBUG=false
DEPLOYMENT_TYPE=$DEPLOYMENT_TYPE
ENABLE_PERFORMANCE_MONITORING=true
API_TIMEOUT=90
MAX_TEXT_LENGTH=5000
EOF
    
    # Set appropriate permissions
    if [[ "$TARGET_PLATFORM" == "linux" ]]; then
        chown -R quillquip:quillquip "$INSTALL_DIR/backend" "$INSTALL_DIR/config"
    fi
    
    log_success "Application deployed"
}

# Download and setup model
setup_model() {
    log_info "Setting up AI model..."
    
    # Activate virtual environment
    source "$INSTALL_DIR/venv/bin/activate"
    
    # Download model using Python script
    python3 << EOF
import os
from transformers import AutoTokenizer, AutoModelForCausalLM
import torch

model_name = "Qwen/Qwen2.5-3B-Instruct"
cache_dir = "$MODEL_DIR"

print("Downloading tokenizer...")
tokenizer = AutoTokenizer.from_pretrained(
    model_name,
    cache_dir=cache_dir,
    trust_remote_code=True
)

print("Downloading model...")
model = AutoModelForCausalLM.from_pretrained(
    model_name,
    cache_dir=cache_dir,
    trust_remote_code=True,
    torch_dtype=torch.float16
)

print("Model setup completed successfully!")
EOF
    
    # Set model directory permissions
    if [[ "$TARGET_PLATFORM" == "linux" ]]; then
        chown -R quillquip:quillquip "$MODEL_DIR"
    fi
    
    log_success "Model setup completed"
}

# Configure system service
configure_service() {
    log_info "Configuring system service..."
    
    case "$TARGET_PLATFORM" in
        "darwin")
            # macOS launchd service
            local plist_file="/Library/LaunchDaemons/com.quillquip.backend.plist"
            cp "$PROJECT_DIR/deployment/macos/com.quillquip.backend.plist" "$plist_file"
            
            # Update paths in plist
            sed -i '' "s|/Applications/QuillQuip.app/Contents/Resources|$INSTALL_DIR|g" "$plist_file"
            sed -i '' "s|/Users/Shared/QuillQuip|$DATA_DIR/..|g" "$plist_file"
            
            # Load and start service
            launchctl unload "$plist_file" 2>/dev/null || true
            launchctl load "$plist_file"
            launchctl start com.quillquip.backend
            ;;
            
        "linux")
            # Linux systemd service
            local service_file="/etc/systemd/system/quillquip-backend.service"
            cp "$PROJECT_DIR/deployment/linux/quillquip-backend.service" "$service_file"
            
            # Update paths in service file
            sed -i "s|/opt/quillquip|$INSTALL_DIR|g" "$service_file"
            sed -i "s|/var/log/quillquip|$LOG_DIR|g" "$service_file"
            
            # Reload systemd and start service
            systemctl daemon-reload
            systemctl enable quillquip-backend
            systemctl start quillquip-backend
            ;;
    esac
    
    log_success "System service configured"
}

# Setup monitoring
setup_monitoring() {
    if [[ "$DEPLOYMENT_TYPE" != "production" ]]; then
        return 0
    fi
    
    log_info "Setting up monitoring..."
    
    # Create monitoring configuration
    mkdir -p "$INSTALL_DIR/monitoring"
    
    # Setup log rotation
    case "$TARGET_PLATFORM" in
        "darwin")
            # macOS newsyslog configuration
            cat > "/etc/newsyslog.d/quillquip.conf" << EOF
# QuillQuip log rotation
$LOG_DIR/backend.log    quillquip:quillquip    644  7    100  *    GZ
$LOG_DIR/backend.out.log quillquip:quillquip   644  7    100  *    GZ
$LOG_DIR/backend.err.log quillquip:quillquip   644  7    100  *    GZ
EOF
            ;;
            
        "linux")
            # Linux logrotate configuration
            cat > "/etc/logrotate.d/quillquip" << EOF
$LOG_DIR/*.log {
    daily
    missingok
    rotate 30
    compress
    delaycompress
    notifempty
    create 644 quillquip quillquip
    postrotate
        systemctl reload quillquip-backend
    endscript
}
EOF
            ;;
    esac
    
    log_success "Monitoring setup completed"
}

# Verify deployment
verify_deployment() {
    log_info "Verifying deployment..."
    
    # Wait for service to start
    sleep 10
    
    # Check if service is running
    local service_status=false
    case "$TARGET_PLATFORM" in
        "darwin")
            if launchctl list | grep -q "com.quillquip.backend"; then
                service_status=true
            fi
            ;;
        "linux")
            if systemctl is-active --quiet quillquip-backend; then
                service_status=true
            fi
            ;;
    esac
    
    if [[ "$service_status" == "false" ]]; then
        log_error "Service is not running"
        exit 1
    fi
    
    # Test API endpoint
    local health_check_retries=12
    local health_check_success=false
    
    for ((i=1; i<=health_check_retries; i++)); do
        if curl -s -f "http://127.0.0.1:8000/health" > /dev/null; then
            health_check_success=true
            break
        fi
        log_info "Waiting for API to be ready... ($i/$health_check_retries)"
        sleep 5
    done
    
    if [[ "$health_check_success" == "false" ]]; then
        log_error "API health check failed"
        exit 1
    fi
    
    # Test text processing
    local test_response=$(curl -s -X POST "http://127.0.0.1:8000/api/v1/process-text" \
        -H "Content-Type: application/json" \
        -d '{"text": "Test deployment", "operation": "refine"}')
    
    if echo "$test_response" | grep -q "success"; then
        log_success "Text processing test passed"
    else
        log_warning "Text processing test failed, but service is running"
    fi
    
    log_success "Deployment verification completed"
}

# Cleanup function
cleanup() {
    if [[ -n "${INSTALL_DIR:-}" ]]; then
        # Cleanup temporary files
        rm -f "$INSTALL_DIR"/*.tmp 2>/dev/null || true
    fi
}

# Main deployment flow
main() {
    trap cleanup EXIT
    
    log_info "Starting QuillQuip $DEPLOYMENT_TYPE deployment on $TARGET_PLATFORM"
    
    check_prerequisites
    setup_directories
    install_dependencies
    deploy_application
    setup_model
    configure_service
    setup_monitoring
    verify_deployment
    
    log_success "🎉 QuillQuip deployment completed successfully!"
    log_info "API is available at: http://127.0.0.1:8000"
    log_info "Health check: http://127.0.0.1:8000/health"
    log_info "Documentation: http://127.0.0.1:8000/docs"
    
    # Display service management commands
    case "$TARGET_PLATFORM" in
        "darwin")
            log_info "Service management commands:"
            log_info "  Start:   sudo launchctl start com.quillquip.backend"
            log_info "  Stop:    sudo launchctl stop com.quillquip.backend"
            log_info "  Status:  sudo launchctl list | grep quillquip"
            log_info "  Logs:    tail -f $LOG_DIR/backend.log"
            ;;
        "linux")
            log_info "Service management commands:"
            log_info "  Start:   sudo systemctl start quillquip-backend"
            log_info "  Stop:    sudo systemctl stop quillquip-backend"
            log_info "  Status:  sudo systemctl status quillquip-backend"
            log_info "  Logs:    sudo journalctl -u quillquip-backend -f"
            ;;
    esac
}

# Script usage
usage() {
    echo "Usage: $0 [deployment_type] [platform]"
    echo ""
    echo "Arguments:"
    echo "  deployment_type    development|staging|production (default: development)"
    echo "  platform          darwin|linux (default: auto-detect)"
    echo ""
    echo "Examples:"
    echo "  $0 development"
    echo "  $0 production linux"
    echo "  $0 staging darwin"
}

# Handle script arguments
if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

# Run main deployment
main "$@"

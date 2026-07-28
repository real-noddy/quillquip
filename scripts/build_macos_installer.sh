#!/bin/bash

# QuillQuip macOS Installer Builder
# Creates a comprehensive .pkg installer for QuillQuip with both backend and macOS app

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
DIST_DIR="$PROJECT_DIR/dist"
VERSION="1.0.0"
BUNDLE_ID="com.quillquip.QuillQuip"

# Developer identity for code signing (set your own)
DEVELOPER_ID_APPLICATION="${DEVELOPER_ID_APPLICATION:-}"
DEVELOPER_ID_INSTALLER="${DEVELOPER_ID_INSTALLER:-}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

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

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."
    
    # Check if we're on macOS
    if [[ "$(uname)" != "Darwin" ]]; then
        log_error "This script must be run on macOS"
        exit 1
    fi
    
    # Check Xcode command line tools
    if ! xcode-select -p &>/dev/null; then
        log_error "Xcode command line tools are required"
        log_info "Install with: xcode-select --install"
        exit 1
    fi
    
    # Check for required tools
    local required_tools=("pkgbuild" "productbuild" "codesign" "xcrun")
    for tool in "${required_tools[@]}"; do
        if ! command -v "$tool" &>/dev/null; then
            log_error "$tool is required but not found"
            exit 1
        fi
    done
    
    # Check Python 3
    if ! command -v python3 &>/dev/null; then
        log_error "Python 3 is required"
        exit 1
    fi
    
    log_success "Prerequisites check passed"
}

# Clean and create build directories
setup_build_environment() {
    log_info "Setting up build environment..."
    
    # Clean previous builds
    rm -rf "$BUILD_DIR" "$DIST_DIR"
    
    # Create directory structure
    mkdir -p "$BUILD_DIR"/{backend,app,installer,scripts}
    mkdir -p "$DIST_DIR"
    
    log_success "Build environment ready"
}

# Build the macOS app
build_macos_app() {
    log_info "Building macOS application..."
    
    local app_build_dir="$BUILD_DIR/app"
    local xcode_project="$PROJECT_DIR/macos-app/QuillQuip.xcodeproj"
    
    # Build for both Intel and Apple Silicon (universal binary)
    xcrun xcodebuild \
        -project "$xcode_project" \
        -scheme "QuillQuip" \
        -configuration Release \
        -destination "generic/platform=macOS" \
        -archivePath "$app_build_dir/QuillQuip.xcarchive" \
        archive \
        DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-}" \
        CODE_SIGN_IDENTITY="${DEVELOPER_ID_APPLICATION:-}"
    
    # Export the app
    cat > "$app_build_dir/ExportOptions.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>teamID</key>
    <string>${DEVELOPMENT_TEAM:-}</string>
</dict>
</plist>
EOF
    
    xcrun xcodebuild \
        -exportArchive \
        -archivePath "$app_build_dir/QuillQuip.xcarchive" \
        -exportPath "$app_build_dir" \
        -exportOptionsPlist "$app_build_dir/ExportOptions.plist"
    
    # Copy app to final location
    cp -R "$app_build_dir/QuillQuip.app" "$BUILD_DIR/QuillQuip.app"
    
    log_success "macOS application built"
}

# Prepare backend components
prepare_backend() {
    log_info "Preparing backend components..."
    
    local backend_build_dir="$BUILD_DIR/backend"
    
    # Create virtual environment
    python3 -m venv "$backend_build_dir/venv"
    source "$backend_build_dir/venv/bin/activate"
    
    # Install dependencies
    pip install --upgrade pip
    pip install -r "$PROJECT_DIR/requirements.txt"
    
    # Copy backend code
    cp -r "$PROJECT_DIR/backend" "$backend_build_dir/"
    
    # Create backend launcher script
    cat > "$backend_build_dir/launch_backend.sh" << 'EOF'
#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"
source venv/bin/activate
export PYTHONPATH="$SCRIPT_DIR"
export MODEL_CACHE_DIR="/Users/Shared/QuillQuip/models"
export LOG_FILE="/Users/Shared/QuillQuip/logs/backend.log"
exec python -m backend.main
EOF
    chmod +x "$backend_build_dir/launch_backend.sh"
    
    log_success "Backend prepared"
}

# Download and prepare AI model
prepare_model() {
    log_info "Preparing AI model..."
    
    local model_dir="$BUILD_DIR/models"
    mkdir -p "$model_dir"
    
    # Activate virtual environment
    source "$BUILD_DIR/backend/venv/bin/activate"
    
    # Download model
    python3 << EOF
import os
from transformers import AutoTokenizer, AutoModelForCausalLM
import torch

model_name = "microsoft/DialoGPT-large"
cache_dir = "$model_dir"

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

print("Model download completed!")
EOF
    
    log_success "AI model prepared"
}

# Create installer scripts
create_installer_scripts() {
    log_info "Creating installer scripts..."
    
    local scripts_dir="$BUILD_DIR/installer/scripts"
    mkdir -p "$scripts_dir"
    
    # Pre-install script
    cat > "$scripts_dir/preinstall" << 'EOF'
#!/bin/bash

# Stop existing QuillQuip services
launchctl unload /Library/LaunchDaemons/com.quillquip.backend.plist 2>/dev/null || true

# Create shared directories
mkdir -p "/Users/Shared/QuillQuip"/{logs,data,models}

# Create service user
if ! dscl . -read /Users/_quillquip &>/dev/null; then
    dscl . -create /Users/_quillquip
    dscl . -create /Users/_quillquip UserShell /usr/bin/false
    dscl . -create /Users/_quillquip RealName "QuillQuip Service"
    dscl . -create /Users/_quillquip UniqueID 299
    dscl . -create /Users/_quillquip PrimaryGroupID 299
fi

exit 0
EOF

    # Post-install script
    cat > "$scripts_dir/postinstall" << 'EOF'
#!/bin/bash

# Set permissions
chown -R _quillquip:_quillquip "/Users/Shared/QuillQuip"
chmod 755 "/Users/Shared/QuillQuip"
chmod 775 "/Users/Shared/QuillQuip/logs"

# Copy models to shared location if they don't exist
if [ -d "$2/models" ] && [ ! -d "/Users/Shared/QuillQuip/models/models--microsoft--DialoGPT-large" ]; then
    cp -r "$2/models"/* "/Users/Shared/QuillQuip/models/"
    chown -R _quillquip:_quillquip "/Users/Shared/QuillQuip/models"
fi

# Install and start the backend service
cp "$2/com.quillquip.backend.plist" "/Library/LaunchDaemons/"
launchctl load "/Library/LaunchDaemons/com.quillquip.backend.plist"

# Open QuillQuip app for the user
open -a QuillQuip

exit 0
EOF

    # Make scripts executable
    chmod +x "$scripts_dir"/*
    
    log_success "Installer scripts created"
}

# Create installer package components
create_package_components() {
    log_info "Creating package components..."
    
    local payload_dir="$BUILD_DIR/installer/payload"
    mkdir -p "$payload_dir"/{Applications,usr/local/quillquip}
    
    # Copy QuillQuip.app to Applications
    cp -R "$BUILD_DIR/QuillQuip.app" "$payload_dir/Applications/"
    
    # Copy backend to installation location
    cp -R "$BUILD_DIR/backend" "$payload_dir/usr/local/quillquip/"
    
    # Copy models
    cp -R "$BUILD_DIR/models" "$payload_dir/usr/local/quillquip/"
    
    # Copy service configuration
    cp "$PROJECT_DIR/deployment/macos/com.quillquip.backend.plist" "$payload_dir/usr/local/quillquip/"
    
    # Update plist paths
    sed -i '' 's|/Applications/QuillQuip.app/Contents/Resources|/usr/local/quillquip|g' \
        "$payload_dir/usr/local/quillquip/com.quillquip.backend.plist"
    
    log_success "Package components created"
}

# Sign code if certificates are available
sign_code() {
    if [[ -z "$DEVELOPER_ID_APPLICATION" ]]; then
        log_warning "No code signing identity provided, skipping code signing"
        return 0
    fi
    
    log_info "Signing code..."
    
    # Sign the app
    codesign --force --deep --sign "$DEVELOPER_ID_APPLICATION" \
        --options runtime \
        --entitlements "$PROJECT_DIR/macos-app/QuillQuip/QuillQuip.entitlements" \
        "$BUILD_DIR/installer/payload/Applications/QuillQuip.app"
    
    # Sign backend executables
    find "$BUILD_DIR/installer/payload/usr/local/quillquip" -type f -name "*.so" -exec \
        codesign --force --sign "$DEVELOPER_ID_APPLICATION" {} \;
    
    log_success "Code signing completed"
}

# Build the installer package
build_installer() {
    log_info "Building installer package..."
    
    local component_pkg="$BUILD_DIR/QuillQuip-Component.pkg"
    local final_pkg="$DIST_DIR/QuillQuip-${VERSION}.pkg"
    
    # Build component package
    pkgbuild \
        --root "$BUILD_DIR/installer/payload" \
        --scripts "$BUILD_DIR/installer/scripts" \
        --identifier "$BUNDLE_ID" \
        --version "$VERSION" \
        --install-location "/" \
        "$component_pkg"
    
    # Create distribution XML
    cat > "$BUILD_DIR/distribution.xml" << EOF
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="1">
    <title>QuillQuip</title>
    <organization>$BUNDLE_ID</organization>
    <domains enable_localSystem="true"/>
    <options customize="never" require-scripts="false" hostArchitectures="x86_64,arm64"/>
    
    <welcome file="welcome.html"/>
    <license file="license.txt"/>
    <readme file="readme.html"/>
    
    <pkg-ref id="$BUNDLE_ID"/>
    
    <choices-outline>
        <line choice="default">
            <line choice="$BUNDLE_ID"/>
        </line>
    </choices-outline>
    
    <choice id="default"/>
    <choice id="$BUNDLE_ID" visible="false">
        <pkg-ref id="$BUNDLE_ID"/>
    </choice>
    
    <pkg-ref id="$BUNDLE_ID" version="$VERSION" onConclusion="none">$component_pkg</pkg-ref>
</installer-gui-script>
EOF
    
    # Create installer resources
    local resources_dir="$BUILD_DIR/installer/resources"
    mkdir -p "$resources_dir"
    
    # Welcome message
    cat > "$resources_dir/welcome.html" << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <title>Welcome to QuillQuip</title>
    <style>
        body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; margin: 20px; }
        h1 { color: #007AFF; }
    </style>
</head>
<body>
    <h1>Welcome to QuillQuip</h1>
    <p>QuillQuip is an AI-powered writing assistant that works seamlessly across all your macOS applications.</p>
    <p>This installer will:</p>
    <ul>
        <li>Install the QuillQuip application</li>
        <li>Set up the backend AI service</li>
        <li>Download required AI models</li>
        <li>Configure system integration</li>
    </ul>
    <p><strong>Note:</strong> The installation requires administrator privileges and will download approximately 2GB of AI model data.</p>
</body>
</html>
EOF
    
    # License
    cat > "$resources_dir/license.txt" << 'EOF'
QuillQuip License Agreement

Copyright (c) 2024 QuillQuip

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
EOF
    
    # Readme
    cat > "$resources_dir/readme.html" << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <title>QuillQuip Setup Complete</title>
    <style>
        body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; margin: 20px; }
        h1 { color: #007AFF; }
        .important { background: #f0f0f0; padding: 10px; border-radius: 5px; }
    </style>
</head>
<body>
    <h1>Installation Complete!</h1>
    <p>QuillQuip has been successfully installed on your Mac.</p>
    
    <h2>Getting Started</h2>
    <ol>
        <li>QuillQuip will request accessibility permissions</li>
        <li>Grant these permissions in System Preferences</li>
        <li>Select text in any application to see QuillQuip suggestions</li>
    </ol>
    
    <div class="important">
        <h3>Important</h3>
        <p>QuillQuip requires accessibility permissions to detect text selection across applications. This is essential for the app to function properly.</p>
    </div>
    
    <h2>Support</h2>
    <p>For help and documentation, visit: <a href="https://quillquip.com/docs">quillquip.com/docs</a></p>
</body>
</html>
EOF
    
    # Build final installer
    productbuild \
        --distribution "$BUILD_DIR/distribution.xml" \
        --resources "$resources_dir" \
        --package-path "$BUILD_DIR" \
        ${DEVELOPER_ID_INSTALLER:+--sign "$DEVELOPER_ID_INSTALLER"} \
        "$final_pkg"
    
    log_success "Installer package created: $final_pkg"
}

# Notarize the installer (if credentials are available)
notarize_installer() {
    if [[ -z "${APPLE_ID:-}" || -z "${APPLE_ID_PASSWORD:-}" ]]; then
        log_warning "Apple ID credentials not provided, skipping notarization"
        return 0
    fi
    
    log_info "Notarizing installer..."
    
    local final_pkg="$DIST_DIR/QuillQuip-${VERSION}.pkg"
    
    # Submit for notarization
    local request_uuid=$(xcrun altool \
        --notarize-app \
        --primary-bundle-id "$BUNDLE_ID" \
        --username "$APPLE_ID" \
        --password "$APPLE_ID_PASSWORD" \
        --file "$final_pkg" \
        2>&1 | grep "RequestUUID" | awk '{print $3}')
    
    if [[ -z "$request_uuid" ]]; then
        log_error "Failed to submit for notarization"
        return 1
    fi
    
    log_info "Notarization submitted with UUID: $request_uuid"
    log_info "Waiting for notarization to complete..."
    
    # Wait for notarization to complete
    local status="in progress"
    while [[ "$status" == "in progress" ]]; do
        sleep 30
        status=$(xcrun altool \
            --notarization-info "$request_uuid" \
            --username "$APPLE_ID" \
            --password "$APPLE_ID_PASSWORD" \
            2>&1 | grep "Status:" | awk '{print $2}')
        
        log_info "Notarization status: $status"
    done
    
    if [[ "$status" == "success" ]]; then
        # Staple the notarization
        xcrun stapler staple "$final_pkg"
        log_success "Notarization completed and stapled"
    else
        log_error "Notarization failed"
        return 1
    fi
}

# Create checksums and metadata
create_release_metadata() {
    log_info "Creating release metadata..."
    
    local final_pkg="$DIST_DIR/QuillQuip-${VERSION}.pkg"
    
    # Create checksums
    shasum -a 256 "$final_pkg" > "$DIST_DIR/QuillQuip-${VERSION}.pkg.sha256"
    
    # Create release info
    cat > "$DIST_DIR/release-info.json" << EOF
{
    "version": "$VERSION",
    "build_date": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
    "platform": "macOS",
    "min_os_version": "12.0",
    "architectures": ["x86_64", "arm64"],
    "file_size": $(stat -f%z "$final_pkg"),
    "sha256": "$(cat "$DIST_DIR/QuillQuip-${VERSION}.pkg.sha256" | cut -d' ' -f1)",
    "installer_type": "pkg",
    "components": [
        "QuillQuip.app",
        "Backend AI Service",
        "AI Models",
        "System Integration"
    ]
}
EOF
    
    log_success "Release metadata created"
}

# Main build function
main() {
    log_info "Starting QuillQuip macOS installer build..."
    log_info "Version: $VERSION"
    
    check_prerequisites
    setup_build_environment
    build_macos_app
    prepare_backend
    prepare_model
    create_installer_scripts
    create_package_components
    sign_code
    build_installer
    notarize_installer
    create_release_metadata
    
    log_success "🎉 QuillQuip installer build completed!"
    log_info "Installer location: $DIST_DIR/QuillQuip-${VERSION}.pkg"
    log_info "File size: $(du -h "$DIST_DIR/QuillQuip-${VERSION}.pkg" | cut -f1)"
    
    # Display next steps
    echo ""
    log_info "Next steps:"
    log_info "1. Test the installer on a clean macOS system"
    log_info "2. Verify all functionality works correctly"
    log_info "3. Upload to distribution platform"
    
    # Display signing status
    if [[ -n "$DEVELOPER_ID_APPLICATION" ]]; then
        log_success "✅ Code signed with: $DEVELOPER_ID_APPLICATION"
    else
        log_warning "⚠️  Not code signed - users will see security warnings"
    fi
    
    if [[ -n "${APPLE_ID:-}" ]]; then
        log_success "✅ Notarized for Gatekeeper"
    else
        log_warning "⚠️  Not notarized - users will need to manually allow installation"
    fi
}

# Script help
usage() {
    echo "Usage: $0 [options]"
    echo ""
    echo "Environment Variables:"
    echo "  DEVELOPER_ID_APPLICATION   Code signing identity for application"
    echo "  DEVELOPER_ID_INSTALLER     Code signing identity for installer"
    echo "  DEVELOPMENT_TEAM           Team ID for code signing"
    echo "  APPLE_ID                  Apple ID for notarization"
    echo "  APPLE_ID_PASSWORD         App-specific password for notarization"
    echo ""
    echo "Example:"
    echo "  DEVELOPER_ID_APPLICATION='Developer ID Application: Your Name (TEAMID)' \\"
    echo "  APPLE_ID='your@email.com' \\"
    echo "  APPLE_ID_PASSWORD='@keychain:AC_PASSWORD' \\"
    echo "  $0"
}

# Handle script arguments
if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

# Run main build
main "$@"

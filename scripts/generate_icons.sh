#!/bin/bash

# QuillQuip Icon Generation Script
# Converts the SVG template to all required macOS icon sizes

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
DOCS_DIR="$PROJECT_DIR/docs"
ASSETS_DIR="$PROJECT_DIR/macos-app/QuillQuip/Assets.xcassets/AppIcon.appiconset"
SVG_TEMPLATE="$DOCS_DIR/icon_template.svg"

echo -e "${BLUE}🦙 QuillQuip Icon Generation Script${NC}"
echo "============================================"

# Check if SVG template exists
if [ ! -f "$SVG_TEMPLATE" ]; then
    echo -e "${RED}❌ SVG template not found at: $SVG_TEMPLATE${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Found SVG template${NC}"

# Check for required tools
check_tool() {
    if command -v $1 &> /dev/null; then
        echo -e "${GREEN}✅ $1 found${NC}"
        return 0
    else
        echo -e "${YELLOW}⚠️  $1 not found${NC}"
        return 1
    fi
}

echo ""
echo "Checking for conversion tools..."

INKSCAPE_AVAILABLE=false
IMAGEMAGICK_AVAILABLE=false
RSVG_AVAILABLE=false

if check_tool "inkscape"; then
    INKSCAPE_AVAILABLE=true
fi

if check_tool "convert"; then
    IMAGEMAGICK_AVAILABLE=true
fi

if check_tool "rsvg-convert"; then
    RSVG_AVAILABLE=true
fi

# Determine which tool to use
CONVERSION_TOOL=""
if $INKSCAPE_AVAILABLE; then
    CONVERSION_TOOL="inkscape"
elif $RSVG_AVAILABLE; then
    CONVERSION_TOOL="rsvg-convert"
elif $IMAGEMAGICK_AVAILABLE; then
    CONVERSION_TOOL="imagemagick"
else
    echo ""
    echo -e "${RED}❌ No suitable conversion tool found!${NC}"
    echo ""
    echo "Please install one of the following:"
    echo "1. Inkscape (recommended): brew install inkscape"
    echo "2. librsvg: brew install librsvg"
    echo "3. ImageMagick: brew install imagemagick"
    echo ""
    exit 1
fi

echo -e "${GREEN}✅ Using $CONVERSION_TOOL for conversion${NC}"

# Create output directory if it doesn't exist
mkdir -p "$ASSETS_DIR"

# Icon sizes for macOS
declare -A ICON_SIZES=(
    ["16"]="16x16"
    ["32"]="32x32"
    ["64"]="64x64"
    ["128"]="128x128"
    ["256"]="256x256"
    ["512"]="512x512"
    ["1024"]="1024x1024"
)

echo ""
echo "Generating icon files..."

# Function to convert using inkscape
convert_with_inkscape() {
    local size=$1
    local output_file=$2
    
    inkscape "$SVG_TEMPLATE" \
        --export-type=png \
        --export-filename="$output_file" \
        --export-width=$size \
        --export-height=$size \
        --export-background-opacity=0 \
        > /dev/null 2>&1
}

# Function to convert using rsvg-convert
convert_with_rsvg() {
    local size=$1
    local output_file=$2
    
    rsvg-convert -w $size -h $size -b transparent -o "$output_file" "$SVG_TEMPLATE"
}

# Function to convert using ImageMagick
convert_with_imagemagick() {
    local size=$1
    local output_file=$2
    
    convert -background transparent "$SVG_TEMPLATE" -resize "${size}x${size}" "$output_file"
}

# Generate each icon size
for size in "${!ICON_SIZES[@]}"; do
    output_file="$ASSETS_DIR/${size}.png"
    dimension="${ICON_SIZES[$size]}"
    
    echo -n "Generating ${dimension} (${size}.png)... "
    
    case $CONVERSION_TOOL in
        "inkscape")
            convert_with_inkscape $size "$output_file"
            ;;
        "rsvg-convert")
            convert_with_rsvg $size "$output_file"
            ;;
        "imagemagick")
            convert_with_imagemagick $size "$output_file"
            ;;
    esac
    
    if [ -f "$output_file" ]; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${RED}❌${NC}"
    fi
done

echo ""
echo "Optimizing PNG files..."

# Optimize PNGs if pngcrush is available
if command -v pngcrush &> /dev/null; then
    for size in "${!ICON_SIZES[@]}"; do
        png_file="$ASSETS_DIR/${size}.png"
        if [ -f "$png_file" ]; then
            echo -n "Optimizing ${size}.png... "
            pngcrush -q "$png_file" "${png_file}.tmp" && mv "${png_file}.tmp" "$png_file"
            echo -e "${GREEN}✅${NC}"
        fi
    done
elif command -v optipng &> /dev/null; then
    echo "Using optipng for optimization..."
    optipng -quiet "$ASSETS_DIR/*.png"
else
    echo -e "${YELLOW}⚠️  No PNG optimization tool found (optional)${NC}"
    echo "Consider installing: brew install pngcrush"
fi

echo ""
echo "Verifying generated files..."

# Verify all files were created
all_created=true
for size in "${!ICON_SIZES[@]}"; do
    output_file="$ASSETS_DIR/${size}.png"
    if [ -f "$output_file" ]; then
        file_size=$(ls -lh "$output_file" | awk '{print $5}')
        echo -e "${GREEN}✅ ${size}.png (${file_size})${NC}"
    else
        echo -e "${RED}❌ ${size}.png missing${NC}"
        all_created=false
    fi
done

echo ""
if $all_created; then
    echo -e "${GREEN}🎉 All icon files generated successfully!${NC}"
    echo ""
    echo "Next steps:"
    echo "1. Open Xcode and build QuillQuip"
    echo "2. Check that icons appear correctly in:"
    echo "   • Xcode navigator"
    echo "   • Finder (when app is built)"
    echo "   • Dock (when app is running)"
    echo "   • Menu bar"
    echo ""
    echo "Files created in:"
    echo "$ASSETS_DIR"
else
    echo -e "${RED}❌ Some icon files failed to generate${NC}"
    echo "Check the errors above and try again."
    exit 1
fi

# Optional: Preview the icons
echo ""
echo "Would you like to preview the icons? (y/n)"
read -r preview_response

if [[ $preview_response =~ ^[Yy]$ ]]; then
    if command -v open &> /dev/null; then
        echo "Opening icon preview..."
        open "$DOCS_DIR/icon_preview.html"
    else
        echo "Open the following file in your browser:"
        echo "$DOCS_DIR/icon_preview.html"
    fi
fi

echo ""
echo -e "${BLUE}🦙 Icon generation complete!${NC}"

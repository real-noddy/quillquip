#!/bin/bash
# Manual checklist for QuillQuip Accessibility + selection detection

echo "QuillQuip Accessibility Checklist"
echo "================================="
echo ""

echo "Prerequisites:"
echo "  - Backend running: ./scripts/run_backend.sh"
echo "  - App running (menu bar pencil icon)"
echo "  - Accessibility enabled for QuillQuip"
echo ""

echo "1. Accessibility permissions"
echo "   - System Settings → Privacy & Security → Accessibility → QuillQuip ON"
echo "   - If rebuilt, re-grant permission for the new binary"
echo ""

echo "2. Mouse selection"
echo "   Test in: TextEdit, Notes, Safari/Chrome fields, Messages, Xcode"
echo "   - Drag-select text"
echo "   - Confirm tooltip appears near selection"
echo ""

echo "3. Keyboard selection"
echo "   - Shift+Arrow / Cmd+Shift+Arrow selections"
echo "   - Confirm tooltip still appears"
echo ""

echo "4. Operations"
echo "   - Refine / Rephrase / Shorten / Extend each return a result"
echo "   - Replace updates the selection when the host app allows it"
echo ""

echo "5. Backend health"
echo "   curl http://127.0.0.1:8000/health"
echo ""

echo "6. Failure cases to verify"
echo "   - Backend stopped → clear connection error"
echo "   - Accessibility off → guidance to enable it"
echo "   - Password fields → no replacement"
echo ""

echo "Done when selection → tooltip → local rewrite → replace works in at least"
echo "TextEdit and Notes with the backend healthy."

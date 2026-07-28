# QuillQuip Troubleshooting Guide

A comprehensive troubleshooting guide for common QuillQuip issues and their solutions.

## Quick Diagnostics

Before diving into specific issues, run these quick checks:

1. **System Check**: QuillQuip Menu → Test Accessibility
2. **Backend Check**: QuillQuip Menu → Check Backend  
3. **Version Check**: QuillQuip Menu → About QuillQuip
4. **Permissions Check**: System Preferences → Security & Privacy → Privacy → Accessibility

## Common Issues

### 🚫 Accessibility Permission Issues

#### Issue: "Accessibility Permission Required" Error
**Symptoms:**
- Red warning icon in menu bar
- "Accessibility Required" status
- Tooltip not appearing when selecting text

**Solutions:**
1. **Grant Permissions Manually:**
   - Open System Preferences → Security & Privacy → Privacy
   - Select "Accessibility" from the left sidebar
   - Click the lock to make changes (enter admin password)
   - Check the box next to "QuillQuip"

2. **Reset Permissions:**
   - Uncheck QuillQuip in Accessibility preferences
   - Restart QuillQuip
   - Grant permissions when prompted

3. **Force Permission Dialog:**
   - QuillQuip Menu → Enable Accessibility
   - Follow the system prompts

**Prevention:**
- Don't revoke accessibility permissions while QuillQuip is running
- Keep QuillQuip updated to maintain compatibility

#### Issue: Permission Granted But Still Not Working
**Symptoms:**
- QuillQuip shows as enabled in System Preferences
- Still getting permission errors

**Solutions:**
1. **Restart Both:**
   - Quit QuillQuip completely
   - Restart QuillQuip
   - Test text selection

2. **Check for System Updates:**
   - Apple Menu → About This Mac → Software Update
   - Install any pending macOS updates
   - Restart and test

3. **Reset System Preferences:**
   - Remove QuillQuip from Accessibility list
   - Restart Mac
   - Re-add QuillQuip permissions

### 🔌 Backend Connection Issues

#### Issue: "Backend Offline" Status
**Symptoms:**
- Red status indicator in menu bar
- "Cannot Connect to QuillQuip Backend" errors
- Operations fail with connection errors

**Solutions:**
1. **Restart Backend Service:**
   - Quit QuillQuip completely (⌘Q)
   - Wait 10 seconds
   - Restart QuillQuip
   - Wait for backend to initialize (up to 60 seconds)

2. **Check Network Configuration:**
   - Preferences → AI Settings
   - Verify endpoint is: `http://127.0.0.1:8000`
   - Test with "Test Connection" button

3. **Verify Port Availability:**
   - Open Terminal
   - Run: `lsof -i :8000`
   - If another process is using port 8000, restart your Mac

4. **Check Firewall Settings:**
   - System Preferences → Security & Privacy → Firewall
   - Ensure QuillQuip is allowed through firewall
   - Or temporarily disable firewall for testing

**Advanced Diagnostics:**
```bash
# Check if backend is running
curl http://127.0.0.1:8000/health

# Expected response: {"status":"healthy","model_loaded":true}
```

#### Issue: Slow Backend Responses
**Symptoms:**
- Long processing times (>10 seconds)
- Frequent timeout errors
- High CPU usage

**Solutions:**
1. **Increase Timeout:**
   - Preferences → AI Settings → Request Timeout
   - Increase to 60 seconds
   - Test with shorter text first

2. **Free System Resources:**
   - Close unnecessary applications
   - Check Activity Monitor for memory usage
   - Restart Mac if memory is low

3. **Model Loading Issues:**
   - First startup takes 30-60 seconds for model loading
   - Wait for "Backend: Connected" status
   - Don't attempt operations during model loading

### 📝 Text Detection Issues

#### Issue: Tooltip Not Appearing
**Symptoms:**
- Text selection doesn't trigger tooltip
- No response when selecting text
- Tooltip delay too long

**Solutions:**
1. **Check Selection Requirements:**
   - Select at least 3 characters of text
   - Ensure text contains alphanumeric characters
   - Avoid selecting only symbols or whitespace

2. **Adjust Tooltip Settings:**
   - Preferences → General → Tooltip Delay
   - Reduce delay to 0.1 seconds for testing
   - Enable "Show tooltip automatically"

3. **Test Different Applications:**
   - Try TextEdit (known compatible)
   - Test in Safari address bar
   - Check if issue is app-specific

4. **Restart Text Monitoring:**
   - QuillQuip Menu → Pause QuillQuip
   - Wait 2 seconds
   - QuillQuip Menu → Start QuillQuip

#### Issue: Tooltip Appears in Wrong Location
**Symptoms:**
- Tooltip appears far from selected text
- Tooltip appears off-screen
- Tooltip position inconsistent

**Solutions:**
1. **Change Positioning Mode:**
   - Preferences → Appearance → Tooltip Position
   - Try "Smart Positioning" for automatic adjustment
   - Use "Near Cursor" for consistent placement

2. **Screen Configuration:**
   - Ensure QuillQuip works on primary display first
   - Test with single monitor configuration
   - Check display scaling settings

### 🔄 Text Replacement Issues

#### Issue: "Text Replacement Failed" Errors
**Symptoms:**
- Processed text doesn't replace selected text
- Error message appears
- Text is copied to clipboard instead

**Solutions:**
1. **Application Compatibility:**
   - Some apps don't allow programmatic text replacement
   - Use "Copy" button and paste manually (⌘V)
   - Test in TextEdit to confirm QuillQuip functionality

2. **Security Software Interference:**
   - Temporarily disable antivirus/security software
   - Check for clipboard monitoring tools
   - Restart Mac to clear system caches

3. **Text Field Protection:**
   - Password fields and secure inputs block replacement
   - Some web forms prevent programmatic changes
   - Try selecting text in different context

**Workaround:**
- Use QuillQuip's "Copy" feature
- Manually paste with ⌘V
- Process text in TextEdit, then copy to target app

### ⚡ Performance Issues

#### Issue: High Memory Usage
**Symptoms:**
- QuillQuip using >2GB RAM
- System slowdown
- "System Resources Low" warnings

**Solutions:**
1. **Restart QuillQuip:**
   - Quit QuillQuip (⌘Q)
   - Wait 10 seconds
   - Restart application

2. **Clear Caches:**
   - Preferences → Advanced → Clear API Cache
   - Restart QuillQuip
   - Monitor memory usage in Activity Monitor

3. **Adjust Settings:**
   - Preferences → AI Settings → Disable Caching
   - Reduce Max Text Length to 1000 characters
   - Test if memory usage improves

#### Issue: Slow Processing
**Symptoms:**
- Operations take >10 seconds
- Frequent timeouts
- Laggy interface

**Solutions:**
1. **System Resources:**
   - Close other applications
   - Check CPU usage in Activity Monitor
   - Ensure 4GB+ free RAM available

2. **Text Length:**
   - Process shorter text segments (<500 words)
   - Break large documents into sections
   - Check if speed improves with shorter text

3. **Model Issues:**
   - Wait for complete model loading (first run)
   - Restart QuillQuip to reload model
   - Check Console.app for model errors

### 🎛️ Settings & Configuration Issues

#### Issue: Settings Not Saving
**Symptoms:**
- Preferences reset on restart
- Changes don't persist
- Default settings always load

**Solutions:**
1. **Permissions Issue:**
   - Check that QuillQuip can write to ~/Library
   - Run Disk Utility First Aid
   - Restart Mac

2. **Corrupted Preferences:**
   - Quit QuillQuip
   - Delete: ~/Library/Preferences/com.quillquip.preferences.plist
   - Restart QuillQuip and reconfigure

3. **Reset All Settings:**
   - Preferences → Advanced → Reset All Settings
   - Reconfigure your preferences
   - Test saving individual settings

#### Issue: Keyboard Shortcuts Not Working
**Symptoms:**
- Operation shortcuts (R, P, S, E) don't work
- Global shortcuts not responding
- Conflicts with other applications

**Solutions:**
1. **Shortcut Conflicts:**
   - Check System Preferences → Keyboard → Shortcuts
   - Look for conflicts with QuillQuip shortcuts
   - Change conflicting system shortcuts

2. **Reset Shortcuts:**
   - Preferences → Shortcuts → Reset to Defaults
   - Test with default shortcuts first
   - Customize one at a time

3. **Application Focus:**
   - Ensure tooltip has focus when using shortcuts
   - Click in tooltip area before using shortcuts
   - Some apps may capture key events

## Advanced Troubleshooting

### Debug Mode

Enable comprehensive debugging:
1. Preferences → Advanced → Enable Debug Mode
2. Restart QuillQuip
3. Check Console.app for detailed logs
4. Look for errors under "QuillQuip" in log search

### Console Logs

To view QuillQuip logs:
1. Open Console.app
2. Search for "QuillQuip" or "com.quillquip"
3. Look for error messages and warnings
4. Note timestamps of issues

Common log patterns:
- `❌ QuillQuip Error`: Application errors
- `⚠️ Accessibility`: Permission issues  
- `🔌 Backend`: Connection problems
- `📝 Text`: Processing issues

### Performance Monitoring

Enable performance tracking:
1. Preferences → Advanced → Enable Performance Monitoring
2. Use QuillQuip Menu → View Performance
3. Check for memory leaks or CPU spikes
4. Monitor API response times

### Network Diagnostics

Test backend connectivity:
```bash
# Test basic connectivity
ping 127.0.0.1

# Test specific port
telnet 127.0.0.1 8000

# Test HTTP endpoint
curl -v http://127.0.0.1:8000/health
```

## Application-Specific Issues

### Microsoft Office
**Common Issues:**
- Text replacement may fail in protected documents
- Compatibility mode can interfere

**Solutions:**
- Save document in modern format (.docx, .xlsx)
- Disable protected view in Office settings
- Use copy/paste workflow

### Web Browsers
**Common Issues:**
- Some websites block text replacement
- JavaScript interference

**Solutions:**
- Test in private/incognito mode
- Disable browser extensions temporarily
- Use copy/paste for secure forms

### Adobe Creative Suite
**Common Issues:**
- Limited accessibility API support
- Text replacement not supported

**Solutions:**
- Process text in TextEdit first
- Copy results to Adobe applications
- Use Adobe's built-in text tools

### Terminal Applications
**Common Issues:**
- Command-line tools don't support text replacement
- Special character handling

**Solutions:**
- Copy processed text to clipboard
- Paste manually into terminal
- Be careful with command syntax

## System Compatibility

### macOS Versions
- **macOS 12+ (Monterey)**: Fully supported
- **macOS 11 (Big Sur)**: Limited support, some features may not work
- **macOS 10.15 and earlier**: Not supported

### Hardware Requirements
- **Intel Macs**: Supported, slower model loading
- **Apple Silicon**: Optimal performance
- **Memory**: 8GB minimum, 16GB recommended
- **Storage**: 20GB free space required

### Common macOS Issues

#### Gatekeeper Warnings
If you see "QuillQuip cannot be opened":
1. Control-click QuillQuip in Applications
2. Select "Open" from context menu
3. Click "Open" in security dialog

#### Notarization Issues
For "Developer cannot be verified" errors:
1. System Preferences → Security & Privacy → General
2. Click "Open Anyway" for QuillQuip
3. Restart QuillQuip

## When to Contact Support

Contact support if you experience:
- Crashes that persist after restart
- Data loss or corruption
- Security concerns
- Issues not covered in this guide

### Information to Include
When contacting support, provide:
- macOS version and hardware details
- QuillQuip version number
- Detailed steps to reproduce the issue
- Console logs if available
- System performance information

### Support Channels
- **GitHub Issues**: For bugs and feature requests
- **Email Support**: For urgent issues
- **Community Forum**: For general questions and tips

## Prevention Tips

### Regular Maintenance
- Restart QuillQuip weekly
- Keep macOS updated
- Monitor system resources
- Clear caches monthly

### Best Practices
- Grant only necessary permissions
- Use recommended settings initially
- Test changes in safe environments
- Keep backups of important work

### Performance Optimization
- Close unused applications
- Monitor memory usage
- Use appropriate text lengths
- Optimize system for AI workloads

---

*This troubleshooting guide is updated regularly. Check the documentation website for the latest version.*

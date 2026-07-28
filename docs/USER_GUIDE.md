# QuillQuip User Guide

A comprehensive guide to using QuillQuip, the AI-powered writing assistant for macOS.

## Table of Contents

- [Getting Started](#getting-started)
- [Basic Usage](#basic-usage)
- [Advanced Features](#advanced-features)
- [Customization](#customization)
- [Troubleshooting](#troubleshooting)
- [Tips & Best Practices](#tips--best-practices)

## Getting Started

### Installation & Setup

1. **Download & Install**
   - Download QuillQuip from the official website
   - Open the `.dmg` file and drag QuillQuip to Applications
   - Launch QuillQuip from Applications or Launchpad

2. **Grant Permissions**
   - When prompted, click "Enable Accessibility"
   - In System Preferences, check the box next to QuillQuip
   - Return to QuillQuip and verify permissions are granted

3. **First Launch**
   - QuillQuip will appear in your menu bar (pencil icon)
   - The backend service will start automatically
   - Wait for the status indicator to turn green

### Interface Overview

#### Menu Bar Icon
The QuillQuip menu bar icon changes to reflect the current status:
- 🟢 **Blue pencil**: Ready and operational
- 🟡 **Orange gear**: Processing text
- 🔴 **Red warning**: Issue requires attention
- ⚫ **Gray power**: QuillQuip is disabled

#### Tooltip Window
When you select text, a tooltip appears with:
- **Header**: QuillQuip branding and close button
- **Text Preview**: Shows your selected text
- **Operation Buttons**: Four AI operations to choose from
- **Result Area**: Displays processed text and action buttons

## Basic Usage

### Selecting and Processing Text

1. **Select Text**: Highlight any text in any application
2. **Wait for Tooltip**: QuillQuip tooltip appears after a brief delay
3. **Choose Operation**: Click one of the four operation buttons
4. **Review Result**: Check the AI-generated result
5. **Apply or Try Again**: Replace text or try a different operation

### The Four Operations

#### Refine ✨
**Purpose**: Improve grammar, clarity, and style while preserving meaning

**Best For**:
- Professional emails and documents
- Reports and presentations
- Academic writing
- Business communications

**Example**:
- **Input**: "The meeting didnt go good and we need to talk about the issues that came up."
- **Output**: "The meeting didn't go well, and we need to discuss the issues that arose."

#### Rephrase 🔄
**Purpose**: Rewrite text using different words and sentence structures

**Best For**:
- Avoiding repetitive language
- Creative writing variations
- Improving flow and readability
- Finding alternative expressions

**Example**:
- **Input**: "We need to discuss this matter urgently."
- **Output**: "This issue requires immediate attention and conversation."

#### Shorten ⬇️
**Purpose**: Make text more concise while preserving key information

**Best For**:
- Reducing verbose content
- Meeting character limits
- Creating summaries
- Improving readability

**Example**:
- **Input**: "I am writing to inform you that we will be having a meeting next week to discuss the project."
- **Output**: "We'll meet next week to discuss the project."

#### Extend ⬆️
**Purpose**: Add details, examples, and explanations to expand content

**Best For**:
- Developing brief ideas
- Adding context and examples
- Meeting minimum word counts
- Providing comprehensive explanations

**Example**:
- **Input**: "The project was successful."
- **Output**: "The project was highly successful, exceeding our initial goals and delivering results ahead of schedule with positive stakeholder feedback."

### Working with Results

After processing text, you have several options:

- **Replace Text**: Directly replaces selected text in the original application
- **Copy**: Copies result to clipboard for manual pasting
- **Try Another**: Returns to operation selection for different processing

## Advanced Features

### Keyboard Shortcuts

#### Global Shortcuts
- **Show Tooltip**: Configurable shortcut to manually show tooltip
- **Enable/Disable**: Toggle QuillQuip on/off

#### Tooltip Shortcuts
When tooltip is visible, use these single-key shortcuts:
- `R` - Refine operation
- `P` - Rephrase operation
- `S` - Shorten operation
- `E` - Extend operation
- `Esc` - Close tooltip
- `⌘,` - Open Preferences

### Activity Tracking

QuillQuip tracks your usage patterns and provides insights:

#### Recent Activity
- View last 10 operations in menu bar
- See operation type, application, and timestamp
- Track success/failure rates

#### Statistics
- Total operations performed
- Success rate percentage
- Average processing time
- Operation breakdown by type
- Application usage patterns

### Performance Monitoring

Access performance information via the menu bar:

#### System Status
- **Accessibility**: Permission status and health
- **Monitoring**: Text selection detection status
- **Backend**: API connection and response time
- **Tooltip System**: Current operation status

#### Debug Information
Enable in Preferences > Advanced > Debug Mode:
- Detailed system information
- Memory usage statistics
- API response metrics
- Error logs and diagnostics

## Customization

### General Preferences

#### QuillQuip Control
- **Enable QuillQuip**: Master on/off switch
- **Start at Login**: Automatic startup with macOS
- **Show Tooltip Automatically**: Auto-show on text selection

#### Tooltip Behavior
- **Tooltip Delay**: Adjust delay before showing (0.1-2.0 seconds)
- **Auto-hide After**: Set automatic hide timer (5s/10s/15s/Never)

### AI Settings

#### API Configuration
- **Endpoint**: Backend server URL (default: http://127.0.0.1:8000)
- **Timeout**: Maximum wait time for responses (10-60 seconds)
- **Max Text Length**: Character limit for processing (100-50,000)

#### Performance Settings
- **Enable Caching**: Cache responses to improve speed
- **Cache Duration**: How long to keep cached results

### Appearance Customization

#### Tooltip Positioning
- **Near Cursor**: Show close to text selection
- **Fixed Position**: Always at same screen location
- **Smart Positioning**: Automatically avoid screen edges

#### Visual Style
- **Theme**: Auto (system), Light, or Dark mode
- **Blur Intensity**: Background effect strength (0-100%)
- **Button Style**: Rounded, Square, or Pills
- **Show Shortcuts**: Display keyboard shortcuts on buttons

### Keyboard Shortcuts

#### Customization
- Set global shortcut for showing tooltip
- Customize operation shortcuts (single characters)
- Reset all shortcuts to defaults

#### Best Practices
- Choose shortcuts that don't conflict with other apps
- Use memorable letters related to operation names
- Test shortcuts in different applications

### Advanced Settings

#### Logging & Debug
- **Logging Level**: Off, Error, Info, or Debug
- **Performance Monitoring**: Track detailed metrics
- **Debug Mode**: Show additional diagnostic information

#### System Integration
- **Test Accessibility**: Verify permissions and functionality
- **Clear Cache**: Remove stored API responses
- **Reset Settings**: Return all preferences to defaults

## Troubleshooting

### Common Issues

#### Tooltip Not Appearing
**Symptoms**: No tooltip when selecting text
**Solutions**:
1. Check accessibility permissions in System Preferences
2. Verify QuillQuip is enabled (not paused) in menu bar
3. Ensure text selection is at least 3 characters
4. Try different applications to isolate the issue

#### Backend Connection Issues
**Symptoms**: "Backend Offline" status or connection errors
**Solutions**:
1. Use "Check Backend" in menu bar to test connection
2. Verify API endpoint in Preferences > AI Settings
3. Restart QuillQuip to restart backend service
4. Check Console.app for error messages

#### Slow Performance
**Symptoms**: Long processing times or timeouts
**Solutions**:
1. Increase timeout in Preferences > AI Settings
2. Clear API cache in Preferences > Advanced
3. Check memory usage in Activity Monitor
4. Restart QuillQuip to free resources

#### Text Replacement Failures
**Symptoms**: "Text replacement failed" errors
**Solutions**:
1. Verify accessibility permissions are still granted
2. Use "Copy" button and paste manually with ⌘V
3. Try in different applications to identify compatibility issues
4. Check that target application allows programmatic text changes

### Application Compatibility

#### Fully Compatible
Applications that support all QuillQuip features:
- TextEdit, Pages, Keynote
- Microsoft Word, PowerPoint, Excel
- Messages, Mail, Notes
- Slack, Discord, Telegram
- Safari, Chrome, Firefox
- VS Code, Xcode, Sublime Text

#### Partially Compatible
Applications with limited text replacement support:
- Adobe Creative Suite applications
- Terminal and command-line tools
- Some web applications
- Protected or encrypted text fields

#### Workarounds for Incompatible Apps
1. Use "Copy" button instead of "Replace Text"
2. Manually paste with ⌘V after copying
3. Process text in a compatible app first, then copy

### Performance Optimization

#### Memory Management
- **Monitor Usage**: Check Activity Monitor for memory consumption
- **Restart Regularly**: Restart QuillQuip after extended use
- **Close Unused Apps**: Free system memory for better performance
- **Adjust Settings**: Reduce cache duration or disable caching

#### Response Time Optimization
- **Local Processing**: Ensure backend is running locally
- **Network Issues**: Check for VPN or firewall interference
- **System Load**: Close CPU-intensive applications
- **Model Loading**: Allow time for initial model loading (60 seconds)

## Tips & Best Practices

### Optimal Usage Patterns

#### Text Selection
- **Size**: Select 10-500 words for best results
- **Context**: Include enough context for meaningful processing
- **Complete Thoughts**: Select complete sentences or paragraphs
- **Quality**: Start with reasonably well-written text

#### Operation Selection
- **Refine First**: Try Refine for general improvements
- **Specific Goals**: Use Rephrase for variety, Shorten for brevity, Extend for detail
- **Iterative Process**: Apply multiple operations in sequence
- **Compare Results**: Try different operations to see variations

### Workflow Integration

#### Email Writing
1. Draft your email normally
2. Select and refine key paragraphs
3. Use Shorten for concise communication
4. Apply Rephrase to avoid repetition

#### Document Editing
1. Write complete sections first
2. Use Refine for professional polish
3. Apply Extend to underdeveloped points
4. Use Shorten for executive summaries

#### Creative Writing
1. Write freely without self-editing
2. Use Rephrase for alternative expressions
3. Apply Extend to develop ideas
4. Use Refine for final polish

### Productivity Tips

#### Keyboard-First Workflow
1. Enable global shortcut for tooltip
2. Memorize operation shortcuts (R, P, S, E)
3. Use Escape to quickly dismiss tooltip
4. Learn to work without mouse/trackpad

#### Batch Processing
1. Process similar content types together
2. Learn patterns in AI suggestions
3. Build muscle memory for common operations
4. Use activity tracking to optimize workflow

#### Time Management
1. Set appropriate timeout values
2. Use caching for repeated similar text
3. Process during low-system-load periods
4. Plan around model loading times

### Privacy & Security

#### Data Protection
- All processing happens locally on your Mac
- No text data is transmitted over the internet
- Cached responses are stored locally only
- Activity tracking doesn't store actual text content

#### Permission Management
- Grant only necessary accessibility permissions
- Regularly review granted permissions
- Understand what accessibility access allows
- Revoke permissions if you stop using QuillQuip

#### Best Practices
- Use QuillQuip on trusted, personal devices only
- Be mindful of sensitive content in shared environments
- Regularly update QuillQuip for security improvements
- Report any security concerns to the development team

## Getting Help

### Built-in Resources
- **Menu Bar Diagnostics**: Use "Test Accessibility" and "Check Backend"
- **Debug Information**: Enable in Preferences > Advanced
- **Performance Monitoring**: Track system health and usage

### Community Support
- **GitHub Issues**: Report bugs and request features
- **Discussions**: Ask questions and share tips
- **Documentation**: Comprehensive guides and references

### Professional Support
- **Email Support**: For urgent issues and enterprise needs
- **Custom Solutions**: Tailored implementations for organizations
- **Training**: Onboarding and workflow optimization

---

*This user guide covers QuillQuip version 1.0. For the latest updates and features, visit the official documentation website.*

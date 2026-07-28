# QuillQuip - AI-Powered Writing Assistant for macOS

[![macOS](https://img.shields.io/badge/macOS-12.0%2B-blue)](https://developer.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.5%2B-orange)](https://swift.org)
[![License](https://img.shields.io/badge/License-MIT-green)](LICENSE)

QuillQuip is a native macOS writing assistant that provides intelligent, contextual text improvements that work seamlessly across all applications while maintaining complete user privacy through local processing.

![QuillQuip Interface](docs/images/quillquip-hero.png)

## ✨ Features

### 🎯 Core Functionality
- **System-wide Text Enhancement**: Works in any macOS application - from Messages to Microsoft Word
- **Four AI Operations**: Refine, Rephrase, Shorten, and Extend text with context-aware processing
- **Privacy-First**: All processing happens locally using GPT-OSS 20B model - no data leaves your Mac
- **Real-time Detection**: Automatically detects text selection and shows contextual tooltip

### 🚀 Advanced Features
- **Smart Positioning**: Tooltip intelligently positions to avoid screen edges and selected text
- **Application Detection**: Optimizes suggestions based on the current application context
- **Performance Monitoring**: Built-in analytics and debugging tools
- **Comprehensive Preferences**: Extensive customization options for power users
- **Activity Tracking**: Monitor usage patterns and success rates

### 🔧 Technical Features
- **Local AI Model**: GPT-OSS 20B with 4-bit quantization for memory efficiency
- **Fast Processing**: Sub-3-second response times for typical operations
- **Robust Error Handling**: Comprehensive error messages with actionable solutions
- **Memory Efficient**: Target <8GB RAM usage with intelligent resource management

## 🚀 Quick Start

### Installation

1. **Download QuillQuip**: Get the latest release from [GitHub Releases](https://github.com/yourusername/quillquip/releases)
2. **Install**: Open the `.dmg` file and drag QuillQuip to your Applications folder
3. **Enable Accessibility**: Grant accessibility permissions when prompted
4. **Start Backend**: The backend service will start automatically

### First Use

1. **Select Text**: Highlight any text in any application
2. **See Tooltip**: QuillQuip tooltip appears automatically
3. **Choose Operation**: Click Refine, Rephrase, Shorten, or Extend
4. **Apply Changes**: Review the result and click "Replace Text"

![Quick Start Guide](docs/images/quick-start.gif)

## 📖 User Guide

### Text Operations

| Operation | Description | Best For |
|-----------|-------------|----------|
| **Refine** | Improve grammar, clarity, and style | Professional documents, emails, reports |
| **Rephrase** | Rewrite with different words and structure | Avoiding repetition, creative writing |
| **Shorten** | Make text more concise and focused | Long paragraphs, verbose content |
| **Extend** | Add details, examples, and explanations | Brief notes, incomplete thoughts |

### Keyboard Shortcuts

- **Show Tooltip**: Configurable global shortcut (default: none)
- **Operation Shortcuts** (when tooltip is visible):
  - `R` - Refine
  - `P` - Rephrase  
  - `S` - Shorten
  - `E` - Extend
- **Escape** - Hide tooltip
- **⌘,** - Open Preferences

### Settings & Preferences

Access comprehensive settings via **QuillQuip menu → Preferences** or `⌘,`:

#### General Tab
- Enable/disable QuillQuip
- Configure startup behavior
- Adjust tooltip timing and auto-hide settings

#### AI Settings Tab
- Configure backend endpoint
- Set request timeouts
- Manage text length limits
- Control response caching

#### Appearance Tab
- Choose tooltip positioning
- Select app theme (Auto/Light/Dark)
- Customize visual effects
- Configure button styles

#### Shortcuts Tab
- Set global shortcuts
- Customize operation keys
- Reset to defaults

#### Advanced Tab
- Enable debug mode
- Configure logging levels
- Performance monitoring
- System diagnostics

## 🔧 Technical Details

### System Requirements

- **macOS**: 12.0 (Monterey) or later
- **Memory**: 8GB RAM minimum, 16GB recommended
- **Storage**: 20GB free space for model files
- **Architecture**: Intel Mac or Apple Silicon

### Architecture Overview

```
┌─────────────────┐    ┌──────────────────┐
│   macOS App     │    │  Python Backend  │
│   (SwiftUI)     │◄──►│    (FastAPI)     │
└─────────────────┘    └──────────────────┘
         │                       │
         ▼                       ▼
┌─────────────────┐    ┌──────────────────┐
│ Accessibility   │    │  GPT-OSS 20B     │
│     APIs        │    │     Model        │
└─────────────────┘    └──────────────────┘
```

### Privacy & Security

- **Local Processing**: All text analysis happens on your Mac
- **No Network Calls**: No data transmitted to external servers
- **Minimal Permissions**: Only accessibility permissions required
- **Open Source**: Full source code available for audit

### Performance Specifications

- **Model Loading**: <60 seconds on Apple Silicon, <120 seconds on Intel
- **Response Time**: <3 seconds for typical operations
- **Memory Usage**: <8GB for backend, <100MB for frontend
- **Concurrent Requests**: Supports 5+ simultaneous operations

## 🛠️ Development

### Building from Source

1. **Clone Repository**:
   ```bash
   git clone https://github.com/yourusername/quillquip.git
   cd quillquip
   ```

2. **Setup Backend**:
   ```bash
   cd backend
   python -m venv venv
   source venv/bin/activate
   pip install -r requirements.txt
   ```

3. **Setup Frontend**:
   ```bash
   cd macos-app
   open QuillQuip.xcodeproj
   ```

4. **Run Development**:
   ```bash
   # Terminal 1: Start backend
   cd backend && python main.py
   
   # Terminal 2: Build and run macOS app in Xcode
   ```

### Project Structure

```
quillquip/
├── backend/                 # Python FastAPI backend
│   ├── main.py             # Application entry point
│   ├── models/             # AI model handling
│   ├── api/                # REST API endpoints
│   └── config/             # Configuration management
├── macos-app/              # SwiftUI macOS application
│   └── QuillQuip/
│       ├── QuillQuipApp.swift
│       ├── AccessibilityManager.swift
│       ├── APIClient.swift
│       └── PreferencesWindow.swift
├── docs/                   # Documentation
├── scripts/                # Build and deployment scripts
└── README.md              # This file
```

### Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

See [CONTRIBUTING.md](CONTRIBUTING.md) for detailed guidelines.

## 📊 Monitoring & Analytics

QuillQuip includes comprehensive monitoring capabilities:

### Performance Metrics
- **Response Times**: Track API latency and processing speed
- **Memory Usage**: Monitor system and application memory
- **Success Rates**: Track operation success and failure rates
- **System Health**: Monitor thermal state and resource pressure

### Activity Tracking
- **Usage Patterns**: See which operations you use most
- **Application Analytics**: Track usage across different apps
- **Time Series Data**: Historical performance and usage data

### Debug Mode
Enable in Preferences > Advanced for:
- Detailed logging
- System diagnostics
- Performance profiling
- Error reporting

## 🚨 Troubleshooting

### Common Issues

#### QuillQuip Not Detecting Text Selection
- **Solution**: Enable accessibility permissions in System Preferences > Security & Privacy > Privacy > Accessibility
- **Check**: Ensure QuillQuip is enabled and not paused in the menu bar

#### Backend Connection Failed
- **Solution**: Check that the backend service is running
- **Command**: Test connection via QuillQuip menu → Check Backend
- **Endpoint**: Verify API endpoint in Preferences > AI Settings

#### Slow Performance
- **Memory**: Check memory usage in Activity Monitor
- **Solution**: Restart QuillQuip or increase timeout settings
- **Resources**: Close unused applications to free resources

#### Text Replacement Not Working
- **Permissions**: Verify accessibility permissions are granted
- **Fallback**: Text is copied to clipboard if replacement fails
- **Applications**: Some apps may block programmatic text replacement

### Getting Help

1. **Built-in Diagnostics**: Use QuillQuip menu → Test Accessibility
2. **Debug Information**: Enable debug mode in Preferences > Advanced
3. **Log Files**: Check Console.app for QuillQuip logs
4. **Community Support**: Visit [GitHub Issues](https://github.com/yourusername/quillquip/issues)

### Reporting Issues

When reporting issues, please include:
- macOS version and hardware details
- QuillQuip version
- Steps to reproduce the issue
- Console logs (if applicable)
- System performance information

## 🎯 Roadmap

### Version 1.1 (Next Release)
- [ ] Enhanced application compatibility
- [ ] Batch text processing
- [ ] Custom AI model support
- [ ] Improved performance optimizations

### Version 2.0 (Future)
- [ ] Custom operation parameters
- [ ] Writing style profiles
- [ ] Integration with popular writing tools
- [ ] Team collaboration features

### Long-term Vision
- [ ] Multi-language support
- [ ] Advanced AI capabilities
- [ ] Enterprise features
- [ ] iOS companion app

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- **GPT-OSS Community**: For the excellent 20B model
- **Apple**: For the robust accessibility APIs
- **FastAPI Team**: For the excellent Python framework
- **SwiftUI Community**: For inspiration and best practices

## 📞 Support

- **Documentation**: [User Guide](docs/USER_GUIDE.md)
- **Issues**: [GitHub Issues](https://github.com/yourusername/quillquip/issues)
- **Discussions**: [GitHub Discussions](https://github.com/yourusername/quillquip/discussions)
- **Email**: support@quillquip.app

---

**QuillQuip** - Transform your writing with AI, privately and securely on your Mac.

Made with ❤️ for the macOS community.
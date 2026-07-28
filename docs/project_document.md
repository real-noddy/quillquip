# QuillQuip Project Document

## Executive Summary

QuillQuip is a macOS writing assistant that provides contextual text improvement suggestions (Refine, Rephrase, Shorten, Extend) system-wide across all applications. The application uses a local Python FastAPI backend running GPT-OSS 20B model for privacy-focused text processing, coupled with a SwiftUI macOS app that integrates with system accessibility APIs.

## Technical Architecture

### System Overview
- **Local-First Architecture**: All processing happens on-device for maximum privacy
- **Two-Component Design**: Backend service + macOS application
- **System Integration**: Works across all macOS applications via accessibility APIs
- **Memory Efficient**: 4-bit quantized model reduces resource requirements

### Backend Architecture (Python FastAPI)

#### Core Components
```
Backend Service (Port 8000)
├── FastAPI Application (main.py)
├── Model Handler (text_processor.py)
├── API Routes (routes.py)
├── Configuration (settings.py)
└── Utilities (helpers.py)
```

#### Model Integration
- **Model**: GPT-OSS 20B with 4-bit quantization using bitsandbytes
- **Memory Usage**: Target <8GB RAM with quantization
- **Performance**: <3 seconds response time for typical operations
- **Concurrency**: Support 5+ simultaneous requests
- **Startup**: 30-60 seconds model loading time

#### API Design
```python
# Text Processing Endpoint
POST /api/v1/process-text
{
    "text": "Original text to process",
    "operation": "refine|rephrase|shorten|extend"
}

# Response Format
{
    "original_text": "Input text",
    "processed_text": "AI-generated result",
    "operation": "refine"
}

# Health Check
GET /health
{
    "status": "healthy",
    "model_loaded": true
}
```

### Frontend Architecture (SwiftUI macOS)

#### Core Components
```
QuillQuip.app
├── QuillQuipApp.swift (Main entry point)
├── AccessibilityManager.swift (System integration)
├── APIClient.swift (Backend communication)
├── TooltipView.swift (User interface)
├── TextSelectionMonitor.swift (Event detection)
└── ContentView.swift (Settings interface)
```

#### System Integration
- **Accessibility API**: AXObserver for text selection monitoring
- **Global Event Monitoring**: NSEvent for system-wide detection
- **Menu Bar App**: Background service with LSUIElement
- **Permissions**: Accessibility permissions required

#### User Interface Flow
1. User selects text in any application
2. QuillQuip detects selection via accessibility API
3. Tooltip appears with 4 operation buttons
4. User clicks operation → API call to backend
5. Loading state → AI processing → Result display
6. User can apply change or cancel

## Data Flow Architecture

### Text Processing Pipeline
```
Text Selection → Accessibility API → QuillQuip App → API Client → FastAPI Backend → GPT-OSS 20B → Response Processing → UI Update → Text Replacement
```

### Communication Protocol
- **Transport**: HTTP REST API over localhost
- **Security**: Localhost-only connections (127.0.0.1:8000)
- **Error Handling**: Comprehensive retry logic and fallbacks
- **Caching**: Response caching to avoid duplicate processing

## Development Phases

### Phase 1: Foundation (4-6 hours)
- FastAPI backend with basic model loading
- SwiftUI app with API client
- Health check integration
- Basic text processing endpoints

### Phase 2: Accessibility Integration (6-8 hours)
- System-wide text selection detection
- Accessibility permissions handling
- Cross-application compatibility testing
- Event monitoring and coordinate tracking

### Phase 3: Model Optimization (4-6 hours)
- GPT-OSS 20B integration and tuning
- Advanced prompt engineering
- Performance optimization and caching
- Memory management improvements

### Phase 4: User Interface (3-4 hours)
- Tooltip design and implementation
- Loading states and animations
- Error handling and user feedback
- Keyboard shortcuts and accessibility

### Phase 5: Text Replacement (6-8 hours)
- Cross-application text replacement
- Formatting preservation
- Application-specific handling
- Edge case management

### Phase 6: Configuration (3-4 hours)
- Preferences interface
- Settings persistence
- Menu bar enhancements
- Performance monitoring

### Phase 7: Deployment (4-6 hours)
- Distribution packaging
- Service installation
- Testing and optimization
- Documentation completion

## Technical Specifications

### System Requirements
- **Development**: macOS 12.0+, Xcode 14+, Python 3.9+
- **Runtime**: 8GB RAM minimum, 16GB recommended
- **Storage**: 10-20GB for model and application files
- **Permissions**: Accessibility access required

### Performance Targets
- **Model Loading**: <60 seconds (Apple Silicon), <120 seconds (Intel)
- **Processing Time**: <3 seconds per operation
- **Memory Usage**: <8GB backend, <100MB frontend
- **Response Accuracy**: >90% user satisfaction with suggestions
- **Compatibility**: >95% success rate across common applications

### Security & Privacy
- **Local Processing**: No external API calls or data transmission
- **Accessibility Scope**: Only selected text, no full document access
- **Data Retention**: No persistent storage of user text
- **Network**: Localhost-only communication

## Risk Assessment & Mitigation

### Technical Risks
1. **Memory Constraints**: Model requires significant RAM
   - *Mitigation*: 4-bit quantization, memory monitoring
2. **Accessibility Permissions**: Users may deny access
   - *Mitigation*: Clear onboarding, graceful degradation
3. **Application Compatibility**: Text replacement may fail
   - *Mitigation*: Multiple fallback strategies, extensive testing

### Performance Risks
1. **Model Loading Time**: Long startup delays
   - *Mitigation*: Background loading, progress indicators
2. **Processing Latency**: User expectations for speed
   - *Mitigation*: Caching, model optimization, async processing

### User Experience Risks
1. **Complexity**: Two-component system may confuse users
   - *Mitigation*: Automated installer, clear documentation
2. **Resource Usage**: High memory/CPU consumption
   - *Mitigation*: Efficient implementation, user controls

## Quality Assurance Strategy

### Testing Framework
- **Unit Tests**: Backend API endpoints and model processing
- **Integration Tests**: Frontend-backend communication
- **Accessibility Tests**: Cross-application compatibility
- **Performance Tests**: Memory usage and response times
- **User Acceptance Tests**: Real-world usage scenarios

### Testing Applications
- **Text Editors**: TextEdit, Pages, Word, Notion
- **Browsers**: Safari, Chrome, Firefox, Edge
- **Communication**: Messages, Slack, Discord, Mail
- **Development**: Xcode, VS Code, Terminal

## Deployment Strategy

### Distribution Architecture
- **Single Installer**: QuillQuip.pkg containing both components
- **Backend Service**: Automatic systemd/launchd configuration
- **Application**: Standard macOS .app bundle
- **Updates**: Integrated auto-updater for both components

### Installation Process
1. Download QuillQuip installer package
2. Run installer (sets up backend + macOS app)
3. Launch QuillQuip and grant accessibility permissions
4. Backend automatically starts as system service
5. Ready for use across all applications

## Success Metrics

### Technical Metrics
- **Uptime**: >99.5% backend availability
- **Performance**: <3 seconds average processing time
- **Memory**: <8GB peak usage during normal operation
- **Compatibility**: >95% success rate across tested applications

### User Experience Metrics
- **Setup Time**: <5 minutes from download to functional
- **Error Rate**: <1% failure rate for text operations
- **User Satisfaction**: >4.5/5 rating for suggestion quality
- **Adoption**: Successful daily use by target users

## Maintenance & Support

### Logging & Monitoring
- **Backend**: Structured logging with loguru
- **Frontend**: OS logging for debugging
- **Performance**: Memory and CPU usage tracking
- **Errors**: Comprehensive error reporting and analytics

### Update Strategy
- **Model Updates**: New model versions via package updates
- **Feature Updates**: App Store or direct distribution
- **Security Updates**: Automatic security patch mechanism
- **User Communication**: Clear update notifications and changelogs

This technical architecture ensures QuillQuip delivers a privacy-focused, high-performance writing assistance experience while maintaining system integration and user experience standards expected of native macOS applications.
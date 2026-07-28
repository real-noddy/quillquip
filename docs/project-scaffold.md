# QuillQuip - Complete Project Scaffold

## Project Overview

QuillQuip is a macOS writing assistant that provides contextual text refinement options (Refine, Rephrase, Shorten, Extend) anywhere you're typing. The system uses a local FastAPI backend with HuggingFace Transformers running GPT-OSS 20B model, and a Swift macOS app with accessibility features.

## Project Structure

```
quillquip/
├── README.md
├── .cursorrules
├── .gitignore
├── requirements.txt
├── backend/
│   ├── __init__.py
│   ├── main.py
│   ├── models/
│   │   ├── __init__.py
│   │   └── text_processor.py
│   ├── api/
│   │   ├── __init__.py
│   │   └── routes.py
│   ├── config/
│   │   ├── __init__.py
│   │   └── settings.py
│   └── utils/
│       ├── __init__.py
│       └── helpers.py
├── macos-app/
│   ├── QuillQuip.xcodeproj
│   ├── QuillQuip/
│   │   ├── QuillQuipApp.swift
│   │   ├── ContentView.swift
│   │   ├── AccessibilityManager.swift
│   │   ├── TextSelectionMonitor.swift
│   │   ├── TooltipView.swift
│   │   ├── APIClient.swift
│   │   └── Info.plist
│   └── QuillQuip.entitlements
├── scripts/
│   ├── setup.sh
│   ├── install_dependencies.sh
│   └── run_backend.sh
└── docs/
    ├── SETUP.md
    ├── API.md
    └── CURSOR_PROMPTS.md
```

## Key Files Content

### .cursorrules
```
# QuillQuip Project Rules

## Project Context
This is QuillQuip, a macOS writing assistant that provides contextual text editing suggestions using a local GPT-OSS 20B model. The project consists of:
1. Python FastAPI backend with HuggingFace Transformers
2. Swift macOS app with accessibility features
3. Local model inference for privacy

## Coding Standards
- Use type hints in Python
- Follow PEP 8 for Python code
- Use Swift 5+ features and SwiftUI for UI
- Implement proper error handling and logging
- Use async/await patterns where appropriate

## Architecture Principles
- Keep the backend lightweight and fast
- Minimize memory usage for model inference
- Use 4-bit quantization for GPT-OSS 20B
- Implement proper accessibility permissions
- Cache model responses when possible

## File Organization
- Backend: FastAPI with modular structure
- Frontend: SwiftUI with accessibility integration
- Models: HuggingFace Transformers with bitsandbytes
- Configuration: Environment-based settings

## Development Workflow
1. Start with backend API development
2. Test model inference locally
3. Build macOS accessibility integration
4. Implement tooltip UI
5. Connect frontend to backend
6. Test system-wide functionality

## Common Tasks
- When adding new text operations, update both API routes and Swift enums
- Always test accessibility permissions before UI features
- Use proper memory management for model inference
- Implement graceful fallbacks for API failures
```

### requirements.txt
```
fastapi==0.104.1
uvicorn[standard]==0.24.0
transformers==4.35.2
torch==2.1.1
bitsandbytes==0.41.3
accelerate==0.24.1
pydantic==2.5.0
python-multipart==0.0.6
aiofiles==23.2.1
loguru==0.7.2
python-dotenv==1.0.0
httpx==0.25.2
```

### backend/main.py
```python
#!/usr/bin/env python3
"""
QuillQuip Backend API
Main FastAPI application entry point
"""

import asyncio
import logging
from contextlib import asynccontextmanager
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from loguru import logger
import uvicorn

from config.settings import Settings
from models.text_processor import TextProcessor
from api.routes import router

# Global model instance
text_processor = None

@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan manager"""
    global text_processor
    logger.info("Starting QuillQuip Backend...")
    
    # Initialize the model
    text_processor = TextProcessor()
    await text_processor.initialize()
    
    # Store in app state for access in routes
    app.state.text_processor = text_processor
    
    logger.info("QuillQuip Backend ready!")
    yield
    
    logger.info("Shutting down QuillQuip Backend...")
    if text_processor:
        await text_processor.cleanup()

# Create FastAPI app
app = FastAPI(
    title="QuillQuip API",
    description="Local text processing API for QuillQuip macOS writing assistant",
    version="1.0.0",
    lifespan=lifespan
)

# Add CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # In production, specify QuillQuip macOS app
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Include API routes
app.include_router(router, prefix="/api/v1")

@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {"status": "healthy", "model_loaded": text_processor is not None}

if __name__ == "__main__":
    settings = Settings()
    uvicorn.run(
        "main:app",
        host=settings.HOST,
        port=settings.PORT,
        reload=settings.DEBUG,
        log_level="info"
    )
```

### backend/models/text_processor.py
```python
"""
QuillQuip Text Processing Model Handler
Manages GPT-OSS 20B model loading and inference
"""

import torch
from transformers import (
    AutoTokenizer, 
    AutoModelForCausalLM, 
    BitsAndBytesConfig
)
from loguru import logger
import asyncio
from typing import Dict, Optional
import gc

class TextProcessor:
    """Handles text processing operations using GPT-OSS 20B for QuillQuip"""
    
    def __init__(self):
        self.model = None
        self.tokenizer = None
        self.device = "cuda" if torch.cuda.is_available() else "cpu"
        self.model_name = "microsoft/DialoGPT-medium"  # Placeholder - replace with actual GPT-OSS 20B
        
    async def initialize(self):
        """Initialize the model and tokenizer"""
        try:
            logger.info("Loading tokenizer for QuillQuip...")
            self.tokenizer = AutoTokenizer.from_pretrained(self.model_name)
            
            # 4-bit quantization config
            quantization_config = BitsAndBytesConfig(
                load_in_4bit=True,
                bnb_4bit_compute_dtype=torch.float16,
                bnb_4bit_use_double_quant=True,
                bnb_4bit_quant_type="nf4"
            )
            
            logger.info("Loading QuillQuip model with 4-bit quantization...")
            self.model = AutoModelForCausalLM.from_pretrained(
                self.model_name,
                quantization_config=quantization_config,
                device_map="auto",
                trust_remote_code=True
            )
            
            logger.info("QuillQuip model loaded successfully!")
            
        except Exception as e:
            logger.error(f"Failed to initialize QuillQuip model: {e}")
            raise
    
    async def process_text(self, text: str, operation: str) -> str:
        """Process text with specified operation"""
        if not self.model or not self.tokenizer:
            raise RuntimeError("QuillQuip model not initialized")
        
        prompt = self._create_prompt(text, operation)
        
        try:
            # Tokenize input
            inputs = self.tokenizer.encode(prompt, return_tensors="pt")
            
            # Generate response
            with torch.no_grad():
                outputs = self.model.generate(
                    inputs,
                    max_length=inputs.shape[1] + 100,
                    num_return_sequences=1,
                    temperature=0.7,
                    do_sample=True,
                    pad_token_id=self.tokenizer.eos_token_id
                )
            
            # Decode response
            response = self.tokenizer.decode(outputs[0], skip_special_tokens=True)
            
            # Extract the generated part
            generated_text = response[len(prompt):].strip()
            
            return generated_text
            
        except Exception as e:
            logger.error(f"QuillQuip text processing failed: {e}")
            return f"Error processing text: {str(e)}"
    
    def _create_prompt(self, text: str, operation: str) -> str:
        """Create appropriate prompt based on operation"""
        prompts = {
            "refine": f"Please refine and improve this text while keeping the same meaning:\n\n{text}\n\nRefined version:",
            "rephrase": f"Please rephrase this text in a different way:\n\n{text}\n\nRephrased version:",
            "shorten": f"Please make this text more concise and shorter:\n\n{text}\n\nShortened version:",
            "extend": f"Please expand and elaborate on this text with more details:\n\n{text}\n\nExtended version:"
        }
        
        return prompts.get(operation, prompts["refine"])
    
    async def cleanup(self):
        """Clean up QuillQuip model resources"""
        if self.model:
            del self.model
        if self.tokenizer:
            del self.tokenizer
        gc.collect()
        if torch.cuda.is_available():
            torch.cuda.empty_cache()
```

### backend/api/routes.py
```python
"""
API Routes for QuillQuip
"""

from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel
from typing import Literal
import asyncio

router = APIRouter()

class TextProcessRequest(BaseModel):
    text: str
    operation: Literal["refine", "rephrase", "shorten", "extend"]

class TextProcessResponse(BaseModel):
    original_text: str
    processed_text: str
    operation: str

@router.post("/process-text", response_model=TextProcessResponse)
async def process_text(request: TextProcessRequest, app_request: Request):
    """Process text with specified operation using QuillQuip"""
    
    if not request.text.strip():
        raise HTTPException(status_code=400, detail="Text cannot be empty")
    
    try:
        text_processor = app_request.app.state.text_processor
        processed_text = await text_processor.process_text(
            request.text, 
            request.operation
        )
        
        return TextProcessResponse(
            original_text=request.text,
            processed_text=processed_text,
            operation=request.operation
        )
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.get("/operations")
async def get_available_operations():
    """Get list of available QuillQuip text operations"""
    return {
        "operations": [
            {"id": "refine", "name": "Refine", "description": "Improve and polish the text"},
            {"id": "rephrase", "name": "Rephrase", "description": "Rewrite in different words"},
            {"id": "shorten", "name": "Shorten", "description": "Make the text more concise"},
            {"id": "extend", "name": "Extend", "description": "Add more details and expand"}
        ]
    }
```

### backend/config/settings.py
```python
"""
QuillQuip Application Configuration
"""

from pydantic_settings import BaseSettings
from typing import Optional

class Settings(BaseSettings):
    """QuillQuip application settings"""
    
    # Server settings
    HOST: str = "127.0.0.1"
    PORT: int = 8000
    DEBUG: bool = True
    
    # Model settings
    MODEL_NAME: str = "microsoft/DialoGPT-medium"  # Replace with GPT-OSS 20B
    MAX_LENGTH: int = 512
    TEMPERATURE: float = 0.7
    
    # API settings
    API_TIMEOUT: int = 30
    MAX_TEXT_LENGTH: int = 2000
    
    class Config:
        env_file = ".env"
```

### macos-app/QuillQuip/QuillQuipApp.swift
```swift
//
//  QuillQuipApp.swift
//  QuillQuip
//

import SwiftUI
import AppKit

@main
struct QuillQuipApp: App {
    @StateObject private var accessibilityManager = AccessibilityManager()
    @StateObject private var textMonitor = TextSelectionMonitor()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(accessibilityManager)
                .environmentObject(textMonitor)
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
    }
}
```

### macos-app/QuillQuip/AccessibilityManager.swift
```swift
//
//  AccessibilityManager.swift
//  QuillQuip
//

import Foundation
import AppKit
import ApplicationServices

class AccessibilityManager: ObservableObject {
    @Published var hasPermissions = false
    @Published var isMonitoring = false
    
    init() {
        checkPermissions()
    }
    
    func checkPermissions() {
        hasPermissions = AXIsProcessTrusted()
    }
    
    func requestPermissions() {
        let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue(): true] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        hasPermissions = trusted
    }
    
    func startMonitoring() {
        guard hasPermissions else {
            requestPermissions()
            return
        }
        
        isMonitoring = true
        // Implementation for global text selection monitoring
        setupGlobalEventMonitor()
    }
    
    func stopMonitoring() {
        isMonitoring = false
        // Stop event monitoring
    }
    
    private func setupGlobalEventMonitor() {
        // Monitor for text selection events across all applications
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp, .keyUp]) { event in
            // Handle text selection detection
            DispatchQueue.main.async {
                self.handleTextSelectionEvent()
            }
        }
    }
    
    private func handleTextSelectionEvent() {
        // Check if text is selected and show QuillQuip tooltip if needed
        if let selectedText = getSelectedText() {
            NotificationCenter.default.post(
                name: .textSelected,
                object: nil,
                userInfo: ["text": selectedText]
            )
        }
    }
    
    private func getSelectedText() -> String? {
        // Implementation to get selected text using Accessibility API
        // This is a complex implementation that requires careful handling
        // of different applications and their accessibility elements
        
        let systemWideElement = AXUIElementCreateSystemWide()
        var focusedElement: AXUIElement?
        
        let result = AXUIElementCopyAttributeValue(
            systemWideElement,
            kAXFocusedUIElementAttribute,
            UnsafeMutablePointer(&focusedElement)
        )
        
        guard result == .success, let element = focusedElement else {
            return nil
        }
        
        var selectedText: AnyObject?
        let textResult = AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextAttribute,
            &selectedText
        )
        
        if textResult == .success, let text = selectedText as? String, !text.isEmpty {
            return text
        }
        
        return nil
    }
}

extension Notification.Name {
    static let textSelected = Notification.Name("textSelected")
}
```

### macos-app/QuillQuip/APIClient.swift
```swift
//
//  APIClient.swift
//  QuillQuip
//

import Foundation

class APIClient: ObservableObject {
    static let shared = APIClient()
    
    private let baseURL = "http://127.0.0.1:8000/api/v1"
    private let session = URLSession.shared
    
    enum TextOperation: String, CaseIterable {
        case refine = "refine"
        case rephrase = "rephrase"
        case shorten = "shorten"
        case extend = "extend"
        
        var displayName: String {
            switch self {
            case .refine: return "Refine"
            case .rephrase: return "Rephrase"
            case .shorten: return "Shorten"
            case .extend: return "Extend"
            }
        }
    }
    
    struct ProcessTextRequest: Codable {
        let text: String
        let operation: String
    }
    
    struct ProcessTextResponse: Codable {
        let originalText: String
        let processedText: String
        let operation: String
        
        enum CodingKeys: String, CodingKey {
            case originalText = "original_text"
            case processedText = "processed_text"
            case operation
        }
    }
    
    func processText(_ text: String, operation: TextOperation) async throws -> String {
        guard let url = URL(string: "\(baseURL)/process-text") else {
            throw APIError.invalidURL
        }
        
        let request = ProcessTextRequest(text: text, operation: operation.rawValue)
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(request)
        
        let (data, response) = try await session.data(for: urlRequest)
        
        guard let httpResponse = response as? HTTPURLResponse,
              200...299 ~= httpResponse.statusCode else {
            throw APIError.serverError
        }
        
        let processResponse = try JSONDecoder().decode(ProcessTextResponse.self, from: data)
        return processResponse.processedText
    }
    
    func checkHealth() async -> Bool {
        guard let url = URL(string: "http://127.0.0.1:8000/health") else {
            return false
        }
        
        do {
            let (_, response) = try await session.data(from: url)
            if let httpResponse = response as? HTTPURLResponse {
                return httpResponse.statusCode == 200
            }
        } catch {
            print("QuillQuip health check failed: \(error)")
        }
        
        return false
    }
}

enum APIError: Error {
    case invalidURL
    case serverError
    case decodingError
}
```

### scripts/setup.sh
```bash
#!/bin/bash

# QuillQuip Setup Script

echo "🚀 Setting up QuillQuip..."

# Check if Python 3.8+ is installed
python3 --version >/dev/null 2>&1
if [ $? -ne 0 ]; then
    echo "❌ Python 3.8+ is required. Please install Python first."
    exit 1
fi

# Check if Xcode is installed
xcode-select --version >/dev/null 2>&1
if [ $? -ne 0 ]; then
    echo "❌ Xcode Command Line Tools are required. Please install Xcode."
    exit 1
fi

# Create virtual environment
echo "📦 Creating Python virtual environment for QuillQuip..."
python3 -m venv venv
source venv/bin/activate

# Install Python dependencies
echo "📥 Installing QuillQuip Python dependencies..."
pip install --upgrade pip
pip install -r requirements.txt

# Create .env file if it doesn't exist
if [ ! -f .env ]; then
    echo "⚙️ Creating QuillQuip .env file..."
    cat > .env << EOL
HOST=127.0.0.1
PORT=8000
DEBUG=True
MODEL_NAME=microsoft/DialoGPT-medium
MAX_LENGTH=512
TEMPERATURE=0.7
EOL
fi

echo "✅ QuillQuip backend setup complete!"
echo ""
echo "Next steps:"
echo "1. Open the project in Cursor IDE"
echo "2. Run './scripts/run_backend.sh' to start the QuillQuip backend"
echo "3. Open macos-app/QuillQuip.xcodeproj in Xcode"
echo "4. Build and run the QuillQuip macOS app"
echo ""
echo "📚 Check docs/SETUP.md for detailed instructions"
```

### scripts/run_backend.sh
```bash
#!/bin/bash

# Start the QuillQuip Backend

echo "🚀 Starting QuillQuip Backend..."

# Activate virtual environment
source venv/bin/activate

# Check if backend dependencies are installed
python3 -c "import fastapi" 2>/dev/null
if [ $? -ne 0 ]; then
    echo "❌ Dependencies not installed. Run './scripts/setup.sh' first."
    exit 1
fi

# Start the backend server
cd backend
echo "🌐 QuillQuip Backend starting at http://127.0.0.1:8000"
echo "📖 API docs at http://127.0.0.1:8000/docs"
echo ""
python3 main.py
```

## Setup Instructions

### 1. Initial Setup
```bash
# Clone/create the project structure
mkdir quillquip
cd quillquip

# Copy all files from this scaffold
# Run setup script
chmod +x scripts/*.sh
./scripts/setup.sh
```

### 2. Backend Development
```bash
# Start QuillQuip backend
./scripts/run_backend.sh

# Test QuillQuip API
curl http://127.0.0.1:8000/health
```

### 3. macOS App Development
1. Open `macos-app/QuillQuip.xcodeproj` in Xcode
2. Enable necessary entitlements for accessibility
3. Request accessibility permissions
4. Build and run QuillQuip

### 4. Model Integration
Replace the placeholder model with actual GPT-OSS 20B:
- Update `MODEL_NAME` in settings
- Adjust tokenizer and model loading
- Test inference performance

## Cursor IDE Integration

This QuillQuip project is optimized for Cursor IDE with:
- Comprehensive `.cursorrules` file
- Modular code structure
- Type hints and documentation
- Clear separation of concerns
- Ready-to-use development workflow

## Next Steps

1. **Test the scaffold** - Set up the basic QuillQuip structure
2. **Model integration** - Replace with actual GPT-OSS 20B
3. **Accessibility refinement** - Improve text selection detection
4. **UI polish** - Design better tooltips and interactions
5. **Performance optimization** - Optimize model inference
6. **Error handling** - Add robust error handling
7. **Testing** - Add comprehensive tests
8. **Distribution** - Package QuillQuip for distribution

This scaffold provides everything you need to start building QuillQuip with Cursor IDE and the grok-code-fast-1 model!
#!/usr/bin/env python3
"""
QuillQuip Backend API
Main FastAPI application entry point with async lifespan management
"""

import asyncio
import logging
import sys
import os
from contextlib import asynccontextmanager
from fastapi import FastAPI, HTTPException, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from loguru import logger
import uvicorn

# Add backend directory to Python path
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from config.settings import settings
from models.text_processor import TextProcessor
from api.routes import router
from utils.helpers import get_system_info, performance_monitor

# Global model instance
text_processor = None

# Configure loguru logger
logger.remove()  # Remove default handler
logger.add(
    sys.stdout,
    format="<green>{time:YYYY-MM-DD HH:mm:ss}</green> | <level>{level: <8}</level> | <cyan>{name}</cyan>:<cyan>{function}</cyan>:<cyan>{line}</cyan> - <level>{message}</level>",
    level="INFO"
)

@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan manager for QuillQuip"""
    global text_processor
    
    logger.info("🚀 Starting QuillQuip Backend...")
    logger.info(f"Model: {settings.MODEL_NAME}")
    logger.info(f"Server: {settings.HOST}:{settings.PORT}")
    logger.info(f"Debug mode: {settings.DEBUG}")
    
    # Log system information
    system_info = get_system_info()
    logger.info(f"System Info: {system_info}")
    
    try:
        # Initialize the text processor
        logger.info("Initializing QuillQuip text processor...")
        text_processor = TextProcessor()
        await text_processor.initialize()
        
        # Store in app state for access in routes
        app.state.text_processor = text_processor
        app.state.performance_monitor = performance_monitor
        
        logger.info("✅ QuillQuip Backend ready!")
        
    except Exception as e:
        logger.error(f"❌ Failed to initialize QuillQuip: {e}")
        # Continue running even if model fails to load for debugging
        app.state.text_processor = None
    
    yield
    
    logger.info("🛑 Shutting down QuillQuip Backend...")
    if text_processor:
        await text_processor.cleanup()
    logger.info("✅ QuillQuip shutdown completed")

# Create FastAPI app
app = FastAPI(
    title="QuillQuip API",
    description="Local text processing API for QuillQuip macOS writing assistant",
    version="1.0.0",
    lifespan=lifespan,
    docs_url="/docs" if settings.DEBUG else None,
    redoc_url="/redoc" if settings.DEBUG else None
)

# Add CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # In production, specify QuillQuip macOS app origin
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Global exception handler
@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    """Global exception handler for unhandled errors"""
    logger.error(f"Unhandled exception: {exc}")
    
    if settings.DEBUG:
        import traceback
        error_detail = f"{str(exc)}\n\nTraceback:\n{traceback.format_exc()}"
    else:
        error_detail = "An internal error occurred"
    
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={
            "detail": error_detail,
            "type": "internal_server_error"
        }
    )

# Include API routes
app.include_router(router, prefix="/api/v1", tags=["Text Processing"])

@app.get("/", tags=["Root"])
async def root():
    """Root endpoint with API information"""
    return {
        "name": "QuillQuip API",
        "version": "1.0.0",
        "description": "Local text processing API for QuillQuip macOS writing assistant",
        "status": "running",
        "docs_url": "/docs" if settings.DEBUG else "disabled",
        "endpoints": {
            "health": "/health",
            "process_text": "/api/v1/process-text",
            "operations": "/api/v1/operations",
            "model_status": "/api/v1/model-status"
        }
    }

@app.get("/health", tags=["Health"])
async def health_check():
    """Health check endpoint with detailed system status"""
    global text_processor
    
    try:
        # Basic health info
        health_data = {
            "status": "healthy",
            "timestamp": asyncio.get_event_loop().time(),
            "model_loaded": text_processor is not None and getattr(text_processor, 'is_initialized', False),
            "version": "1.0.0"
        }
        
        # Add detailed model status if available
        if text_processor and hasattr(text_processor, 'health_check'):
            try:
                model_health = await text_processor.health_check()
                health_data["model_status"] = model_health
            except Exception as e:
                health_data["model_status"] = {"error": str(e)}
        
        # Add system information
        health_data["system"] = get_system_info()
        
        # Add performance statistics
        if hasattr(app.state, 'performance_monitor'):
            health_data["performance"] = app.state.performance_monitor.get_stats()
        
        return health_data
        
    except Exception as e:
        logger.error(f"Health check error: {e}")
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content={
                "status": "unhealthy",
                "error": str(e),
                "timestamp": asyncio.get_event_loop().time()
            }
        )

@app.get("/ping", tags=["Health"])
async def ping():
    """Simple ping endpoint for quick health checks"""
    return {"ping": "pong", "timestamp": asyncio.get_event_loop().time()}

@app.get("/system-info", tags=["System"])
async def system_info():
    """Get detailed system information"""
    if not settings.DEBUG:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="System info endpoint only available in debug mode"
        )
    
    return get_system_info()

# Request logging middleware
@app.middleware("http")
async def log_requests(request: Request, call_next):
    """Log all HTTP requests"""
    start_time = asyncio.get_event_loop().time()
    
    # Log request
    logger.info(f"📨 {request.method} {request.url.path}")
    
    try:
        response = await call_next(request)
        
        # Log response
        process_time = asyncio.get_event_loop().time() - start_time
        logger.info(f"📤 {request.method} {request.url.path} - {response.status_code} ({process_time:.3f}s)")
        
        # Add timing header
        response.headers["X-Process-Time"] = str(process_time)
        
        return response
        
    except Exception as e:
        process_time = asyncio.get_event_loop().time() - start_time
        logger.error(f"❌ {request.method} {request.url.path} - Error: {e} ({process_time:.3f}s)")
        raise

if __name__ == "__main__":
    logger.info("🚀 Starting QuillQuip Backend Server...")
    
    try:
        uvicorn.run(
            "main:app",
            host=settings.HOST,
            port=settings.PORT,
            reload=settings.DEBUG,
            log_level="info",
            access_log=settings.DEBUG,
            reload_excludes=["*.pyc", "__pycache__/*"] if settings.DEBUG else []
        )
    except KeyboardInterrupt:
        logger.info("👋 QuillQuip Backend stopped by user")
    except Exception as e:
        logger.error(f"❌ Failed to start QuillQuip Backend: {e}")
        sys.exit(1)

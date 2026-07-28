"""
API Routes for QuillQuip
Enhanced Phase 3 endpoints with text analysis, batch processing, previews, and monitoring
"""

from fastapi import APIRouter, HTTPException, Request, status, BackgroundTasks
from pydantic import BaseModel, Field, validator
from typing import Literal, Dict, Any, List, Optional, Union
import asyncio
import time
import json
from loguru import logger

from config.settings import settings
from utils.helpers import performance_monitor, get_memory_usage

router = APIRouter()

# Enhanced Request Models

class TextProcessRequest(BaseModel):
    """Request model for text processing"""
    text: str = Field(..., min_length=1, max_length=settings.MAX_TEXT_LENGTH, description="Text to process")
    operation: Literal["refine", "rephrase", "shorten", "extend"] = Field(..., description="Operation to perform")
    include_metadata: bool = Field(default=False, description="Include processing metadata in response")
    
    @validator('text')
    def validate_text(cls, v):
        if not v.strip():
            raise ValueError('Text cannot be empty or whitespace only')
        return v.strip()

class BatchProcessRequest(BaseModel):
    """Enhanced batch process request model"""
    texts: List[str] = Field(..., max_items=settings.MAX_BATCH_SIZE, description="List of texts to process")
    operation: Literal["refine", "rephrase", "shorten", "extend"] = Field(..., description="Operation to perform")
    include_metadata: bool = Field(default=False, description="Include processing metadata in response")
    
    @validator('texts')
    def validate_texts(cls, v):
        if not v:
            raise ValueError('At least one text must be provided')
        return [text.strip() for text in v if text.strip()]

class TextAnalysisRequest(BaseModel):
    """Request model for text analysis"""
    text: str = Field(..., min_length=1, max_length=settings.MAX_TEXT_LENGTH, description="Text to analyze")

class OperationPreviewRequest(BaseModel):
    """Request model for operation preview"""
    text: str = Field(..., min_length=1, max_length=settings.MAX_TEXT_LENGTH, description="Text to preview")
    operation: Literal["refine", "rephrase", "shorten", "extend"] = Field(..., description="Operation to preview")

# Enhanced Response Models

class TextProcessResponse(BaseModel):
    """Enhanced response model for text processing"""
    original_text: str
    processed_text: str
    operation: str
    processing_time: float
    success: bool = True
    confidence_score: Optional[float] = None
    detected_text_type: Optional[str] = None
    metadata: Optional[Dict[str, Any]] = None

class BatchProcessResponse(BaseModel):
    """Response model for batch processing"""
    results: List[TextProcessResponse]
    errors: List[Dict[str, Any]]
    summary: Dict[str, Any]
    total_processing_time: float

class TextAnalysisResponse(BaseModel):
    """Response model for text analysis"""
    analysis: Dict[str, Any]
    recommendations: List[str]
    processing_time: float

class OperationPreviewResponse(BaseModel):
    """Response model for operation preview"""
    preview: Dict[str, Any]
    processing_time: float

class ErrorResponse(BaseModel):
    """Error response model"""
    detail: str
    error_code: str
    success: bool = False
    timestamp: float

class OperationInfo(BaseModel):
    """Enhanced operation information model"""
    id: str
    name: str
    description: str
    best_for: str
    estimated_time: str

# Core Processing Endpoints

@router.post(
    "/process-text", 
    response_model=TextProcessResponse,
    responses={
        400: {"model": ErrorResponse, "description": "Bad Request"},
        500: {"model": ErrorResponse, "description": "Internal Server Error"}
    },
    summary="Process text with QuillQuip",
    description="Process text using the specified operation with enhanced features and metadata"
)
async def process_text(request: TextProcessRequest, app_request: Request):
    """Enhanced text processing with confidence scoring and metadata"""
    
    start_time = time.time()
    
    try:
        # Get text processor from app state
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        if not text_processor:
            logger.error("Text processor not available")
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="QuillQuip text processor not available"
            )
        
        if not text_processor.is_initialized:
            logger.error("Text processor not initialized")
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="QuillQuip model not ready"
            )
        
        logger.info(f"Processing text with operation: {request.operation}")
        
        # Process the text with enhanced features
        result = await text_processor.process_text(
            request.text, 
            request.operation
        )
        
        processing_time = time.time() - start_time
        
        # Handle different result types
        if isinstance(result, str):
            # Legacy string response
            if result.startswith("Error"):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=result
                )
            
            response = TextProcessResponse(
                original_text=request.text,
                processed_text=result,
                operation=request.operation,
                processing_time=processing_time
            )
        else:
            # Enhanced ProcessingResult object
            if not result.success:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=result.error_message or "Processing failed"
                )
            
            response = TextProcessResponse(
                original_text=result.original_text,
                processed_text=result.processed_text,
                operation=result.operation,
                processing_time=result.processing_time,
                confidence_score=result.confidence_score if request.include_metadata else None,
                detected_text_type=result.text_type.value if request.include_metadata else None,
                metadata=result.metadata if request.include_metadata else None
            )
        
        logger.info(f"Successfully processed text in {processing_time:.2f}s")
        return response
        
    except HTTPException:
        raise
    except Exception as e:
        processing_time = time.time() - start_time
        logger.error(f"Unexpected error processing text: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Internal server error: {str(e)}"
        )

@router.post(
    "/batch-process",
    response_model=BatchProcessResponse,
    summary="Batch process multiple texts",
    description="Process multiple texts with the same operation efficiently"
)
async def batch_process_text(
    request: BatchProcessRequest,
    app_request: Request,
    background_tasks: BackgroundTasks
):
    """Enhanced batch processing with detailed results and error handling"""
    
    start_time = time.time()
    
    try:
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        if not text_processor or not text_processor.is_initialized:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="QuillQuip text processor not available"
            )
        
        logger.info(f"Batch processing {len(request.texts)} texts with operation: {request.operation}")
        
        # Process batch
        results = await text_processor.batch_process(request.texts, request.operation)
        
        # Convert results to response format
        response_results = []
        errors = []
        
        for i, result in enumerate(results):
            if result.success:
                response_results.append(TextProcessResponse(
                    original_text=result.original_text,
                    processed_text=result.processed_text,
                    operation=result.operation,
                    processing_time=result.processing_time,
                    confidence_score=result.confidence_score if request.include_metadata else None,
                    detected_text_type=result.text_type.value if request.include_metadata else None,
                    metadata=result.metadata if request.include_metadata else None
                ))
            else:
                errors.append({
                    "index": i,
                    "error": result.error_message,
                    "original_text": result.original_text
                })
        
        total_processing_time = time.time() - start_time
        
        # Create summary
        summary = {
            "total_texts": len(request.texts),
            "successful": len(response_results),
            "failed": len(errors),
            "success_rate": len(response_results) / len(request.texts) if request.texts else 0,
            "operation": request.operation,
            "avg_processing_time": sum(r.processing_time for r in response_results) / len(response_results) if response_results else 0
        }
        
        # Log performance metrics in background
        if settings.ENABLE_PERFORMANCE_MONITORING:
            background_tasks.add_task(
                _log_batch_performance, 
                request.operation, 
                len(request.texts), 
                len(response_results), 
                total_processing_time
            )
        
        logger.info(f"Batch processing completed: {summary}")
        
        return BatchProcessResponse(
            results=response_results,
            errors=errors,
            summary=summary,
            total_processing_time=total_processing_time
        )
        
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Batch processing error: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Batch processing failed: {str(e)}"
        )

# Text Analysis Endpoints

@router.post(
    "/analyze-text",
    response_model=TextAnalysisResponse,
    summary="Analyze text properties",
    description="Get detailed analysis of text including readability, complexity, and type detection"
)
async def analyze_text(request: TextAnalysisRequest, app_request: Request):
    """Analyze text properties and provide insights"""
    
    start_time = time.time()
    
    try:
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        if not text_processor or not text_processor.is_initialized:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="QuillQuip text processor not available"
            )
        
        logger.info("Analyzing text properties")
        
        # Perform analysis
        analysis = await text_processor.analyze_text(request.text)
        
        # Generate recommendations based on analysis
        recommendations = _generate_text_recommendations(analysis, request.text)
        
        processing_time = time.time() - start_time
        
        logger.info(f"Text analysis completed in {processing_time:.2f}s")
        
        return TextAnalysisResponse(
            analysis=analysis,
            recommendations=recommendations,
            processing_time=processing_time
        )
        
    except Exception as e:
        logger.error(f"Text analysis error: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Text analysis failed: {str(e)}"
        )

@router.post(
    "/preview-operation",
    response_model=OperationPreviewResponse,
    summary="Preview operation effects",
    description="Preview what an operation would do without actually processing the text"
)
async def preview_operation(request: OperationPreviewRequest, app_request: Request):
    """Preview operation effects without full processing"""
    
    start_time = time.time()
    
    try:
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        if not text_processor or not text_processor.is_initialized:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="QuillQuip text processor not available"
            )
        
        logger.info(f"Previewing operation: {request.operation}")
        
        # Get operation preview
        preview = await text_processor.preview_operation(request.text, request.operation)
        
        processing_time = time.time() - start_time
        
        logger.info(f"Operation preview completed in {processing_time:.2f}s")
        
        return OperationPreviewResponse(
            preview=preview,
            processing_time=processing_time
        )
        
    except Exception as e:
        logger.error(f"Operation preview error: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Operation preview failed: {str(e)}"
        )

# Information and Configuration Endpoints

@router.get(
    "/operations",
    response_model=Dict[str, Any],
    summary="Get available operations",
    description="Get enhanced list of available QuillQuip text processing operations"
)
async def get_available_operations(app_request: Request):
    """Get enhanced list of available QuillQuip text operations"""
    
    try:
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        
        if text_processor and hasattr(text_processor, 'get_available_operations'):
            operations = text_processor.get_available_operations()
        else:
            # Enhanced fallback operations
            operations = [
                {
                    "id": "refine",
                    "name": "Refine",
                    "description": "Improve grammar, clarity, and style",
                    "best_for": "Professional documents, emails, reports",
                    "estimated_time": "2-3 seconds"
                },
                {
                    "id": "rephrase",
                    "name": "Rephrase",
                    "description": "Rewrite with different words and structure",
                    "best_for": "Avoiding repetition, creative writing",
                    "estimated_time": "3-4 seconds"
                },
                {
                    "id": "shorten",
                    "name": "Shorten",
                    "description": "Make text more concise and focused",
                    "best_for": "Long paragraphs, verbose content",
                    "estimated_time": "2-3 seconds"
                },
                {
                    "id": "extend",
                    "name": "Extend",
                    "description": "Add details, examples, and explanations",
                    "best_for": "Brief notes, incomplete thoughts",
                    "estimated_time": "3-5 seconds"
                }
            ]
        
        return {
            "operations": operations,
            "total_count": len(operations),
            "supported_languages": ["en"],  # Currently English only
            "max_text_length": settings.MAX_TEXT_LENGTH,
            "max_batch_size": settings.MAX_BATCH_SIZE,
            "features": {
                "text_analysis": settings.ENABLE_TEXT_ANALYSIS,
                "batch_processing": settings.ENABLE_BATCH_PROCESSING,
                "operation_preview": settings.ENABLE_OPERATION_PREVIEW,
                "confidence_scoring": settings.ENABLE_CONFIDENCE_SCORING,
                "context_detection": settings.ENABLE_CONTEXT_DETECTION
            }
        }
        
    except Exception as e:
        logger.error(f"Error getting operations: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to retrieve operations"
        )

@router.get(
    "/model-status",
    summary="Get model status",
    description="Get detailed status information about the QuillQuip model and system"
)
async def get_model_status(app_request: Request):
    """Get enhanced model status with comprehensive information"""
    
    try:
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        
        if not text_processor:
            return {
                "model_loaded": False,
                "status": "not_available",
                "message": "Text processor not available",
                "timestamp": time.time()
            }
        
        # Get comprehensive health info
        if hasattr(text_processor, 'health_check'):
            health_info = await text_processor.health_check()
        else:
            health_info = {
                "model_loaded": text_processor.is_initialized if hasattr(text_processor, 'is_initialized') else False
            }
        
        # Add system information
        health_info.update({
            "status": "ready" if health_info.get("model_loaded", False) else "not_ready",
            "timestamp": time.time(),
            "system_memory": get_memory_usage(),
            "settings": {
                "max_text_length": settings.MAX_TEXT_LENGTH,
                "max_concurrent_requests": settings.MAX_CONCURRENT_REQUESTS,
                "enable_caching": settings.ENABLE_RESPONSE_CACHE,
                "enable_quantization": settings.should_use_quantization
            }
        })
        
        return health_info
        
    except Exception as e:
        logger.error(f"Error getting model status: {e}")
        return {
            "model_loaded": False,
            "status": "error",
            "message": str(e),
            "timestamp": time.time()
        }

# Performance and Monitoring Endpoints

@router.get(
    "/performance",
    summary="Get performance metrics",
    description="Get detailed performance statistics and monitoring data"
)
async def get_performance_metrics(app_request: Request):
    """Get comprehensive performance metrics"""
    
    try:
        # Get performance monitor stats
        performance_stats = {}
        if hasattr(app_request.app.state, 'performance_monitor'):
            performance_stats = app_request.app.state.performance_monitor.get_stats()
        
        # Get system metrics
        system_metrics = get_memory_usage()
        
        # Get text processor specific metrics
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        processor_metrics = {}
        
        if text_processor and hasattr(text_processor, 'health_check'):
            health_info = await text_processor.health_check()
            processor_metrics = health_info.get('performance_stats', {})
        
        metrics = {
            "performance_monitoring": performance_stats,
            "system_metrics": system_metrics,
            "processor_metrics": processor_metrics,
            "timestamp": time.time(),
            "uptime_seconds": time.time() - getattr(app_request.app.state, 'start_time', time.time())
        }
        
        return metrics
        
    except Exception as e:
        logger.error(f"Error getting performance metrics: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to retrieve performance metrics: {str(e)}"
        )

@router.get(
    "/cache-info",
    summary="Get cache information",
    description="Get detailed information about response caching"
)
async def get_cache_info(app_request: Request):
    """Get cache statistics and information"""
    
    try:
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        
        if not text_processor:
            return {"error": "Text processor not available"}
        
        cache_info = {
            "enabled": settings.ENABLE_RESPONSE_CACHE,
            "max_size": settings.MAX_CACHE_SIZE,
            "ttl_seconds": settings.CACHE_TTL_SECONDS,
            "current_size": 0,
            "hit_rate": "unknown"
        }
        
        if hasattr(text_processor, 'cache'):
            cache_info["current_size"] = text_processor.cache.size()
        
        return cache_info
        
    except Exception as e:
        logger.error(f"Error getting cache info: {e}")
        return {"error": str(e)}

# Debug and Administrative Endpoints

@router.post(
    "/debug/clear-cache",
    summary="Clear response cache",
    description="Clear all cached responses (debug endpoint)"
)
async def clear_cache(app_request: Request):
    """Clear response cache for debugging"""
    
    if not settings.DEBUG:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Debug endpoints only available in debug mode"
        )
    
    try:
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        
        if text_processor and hasattr(text_processor, 'cache'):
            text_processor.cache.clear()
            logger.info("Response cache cleared")
            return {"message": "Cache cleared successfully", "timestamp": time.time()}
        else:
            return {"message": "No cache to clear", "timestamp": time.time()}
        
    except Exception as e:
        logger.error(f"Error clearing cache: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to clear cache: {str(e)}"
        )

@router.post(
    "/debug/memory-cleanup",
    summary="Force memory cleanup",
    description="Force garbage collection and GPU memory cleanup (debug endpoint)"
)
async def force_memory_cleanup(app_request: Request):
    """Force memory cleanup for debugging"""
    
    if not settings.DEBUG:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Debug endpoints only available in debug mode"
        )
    
    try:
        import gc
        import torch
        
        # Get memory before cleanup
        memory_before = get_memory_usage()
        
        # Force garbage collection
        gc.collect()
        
        # Clear GPU cache if available
        if torch.cuda.is_available():
            torch.cuda.empty_cache()
        
        # Get memory after cleanup
        memory_after = get_memory_usage()
        
        logger.info("Forced memory cleanup completed")
        
        return {
            "message": "Memory cleanup completed",
            "memory_before": memory_before,
            "memory_after": memory_after,
            "timestamp": time.time()
        }
        
    except Exception as e:
        logger.error(f"Error during memory cleanup: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Memory cleanup failed: {str(e)}"
        )

@router.get(
    "/debug/system-info",
    summary="Get detailed system information",
    description="Get comprehensive system and model information (debug endpoint)"
)
async def get_debug_system_info(app_request: Request):
    """Get detailed system information for debugging"""
    
    if not settings.DEBUG:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Debug endpoints only available in debug mode"
        )
    
    try:
        text_processor = getattr(app_request.app.state, 'text_processor', None)
        
        system_info = {
            "model_info": {},
            "system_resources": get_memory_usage(),
            "settings": {
                "model_name": settings.MODEL_NAME,
                "device": settings.get_device,
                "quantization": settings.should_use_quantization,
                "max_text_length": settings.MAX_TEXT_LENGTH,
                "max_concurrent": settings.MAX_CONCURRENT_REQUESTS
            },
            "features": {
                "caching": settings.ENABLE_RESPONSE_CACHE,
                "performance_monitoring": settings.ENABLE_PERFORMANCE_MONITORING,
                "text_analysis": settings.ENABLE_TEXT_ANALYSIS,
                "batch_processing": settings.ENABLE_BATCH_PROCESSING
            },
            "timestamp": time.time()
        }
        
        if text_processor:
            system_info["model_info"] = {
                "initialized": text_processor.is_initialized,
                "warming_up": getattr(text_processor, 'is_warming_up', False),
                "active_requests": getattr(text_processor, 'active_requests', 0),
                "model_name": getattr(text_processor, 'model_name', 'unknown'),
                "device": str(getattr(text_processor, 'device', 'unknown'))
            }
        
        return system_info
        
    except Exception as e:
        logger.error(f"Error getting debug system info: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to get system info: {str(e)}"
        )

# Helper Functions

def _generate_text_recommendations(analysis: Dict[str, Any], text: str) -> List[str]:
    """Generate recommendations based on text analysis"""
    recommendations = []
    
    word_count = analysis.get('word_count', 0)
    readability = analysis.get('readability_score', 0.5)
    complexity = analysis.get('complexity_score', 0.5)
    detected_type = analysis.get('detected_type', 'unknown')
    
    # Word count recommendations
    if word_count < 10:
        recommendations.append("Text is quite short - consider 'extend' to add more detail")
    elif word_count > 100:
        recommendations.append("Text is lengthy - consider 'shorten' to make it more concise")
    
    # Readability recommendations
    if readability < 0.3:
        recommendations.append("Text has low readability - 'refine' can help improve clarity")
    elif readability > 0.8:
        recommendations.append("Text has excellent readability")
    
    # Complexity recommendations
    if complexity > 0.7:
        recommendations.append("Text is quite complex - 'simplify' or 'rephrase' might help")
    elif complexity < 0.3:
        recommendations.append("Text is simple - 'extend' could add more depth")
    
    # Type-specific recommendations
    if detected_type == 'email':
        recommendations.append("For emails, 'refine' often works best to maintain professional tone")
    elif detected_type == 'code':
        recommendations.append("For code documentation, 'rephrase' can improve clarity")
    elif detected_type == 'academic':
        recommendations.append("For academic text, 'refine' can enhance precision and clarity")
    
    return recommendations

async def _log_batch_performance(operation: str, total_texts: int, successful: int, total_time: float):
    """Log batch processing performance metrics"""
    try:
        performance_monitor.record_processing(f"batch_{operation}", total_time, successful == total_texts)
        
        logger.info(
            f"Batch Performance: {operation} | "
            f"Texts: {total_texts} | "
            f"Successful: {successful} | "
            f"Total Time: {total_time:.3f}s | "
            f"Avg Time: {total_time/total_texts:.3f}s per text"
        )
    except Exception as e:
        logger.error(f"Error logging batch performance: {e}")

# Legacy endpoint for backward compatibility
@router.post(
    "/process",
    response_model=TextProcessResponse,
    summary="Process text (legacy)",
    description="Legacy endpoint for backward compatibility"
)
async def legacy_process_text(request: TextProcessRequest, app_request: Request):
    """Legacy process text endpoint for backward compatibility"""
    return await process_text(request, app_request)
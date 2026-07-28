"""
QuillQuip Utility Functions
Helper functions for text processing and system operations
"""

import re
import time
import psutil
import torch
from typing import Dict, Any, List, Optional
from loguru import logger
import hashlib

def sanitize_text(text: str) -> str:
    """Sanitize input text for processing"""
    if not text:
        return ""
    
    # Remove excessive whitespace
    text = re.sub(r'\s+', ' ', text.strip())
    
    # Remove potentially problematic characters
    text = re.sub(r'[^\w\s\.,!?;:\'"()-]', '', text)
    
    return text

def estimate_processing_time(text_length: int, operation: str) -> float:
    """Estimate processing time based on text length and operation"""
    base_time = 1.0  # Base processing time in seconds
    
    # Adjust based on operation complexity
    operation_multipliers = {
        "refine": 1.2,
        "rephrase": 1.0,
        "shorten": 0.8,
        "extend": 1.5
    }
    
    multiplier = operation_multipliers.get(operation, 1.0)
    length_factor = min(text_length / 100, 5.0)  # Cap at 5x for very long texts
    
    return base_time * multiplier * (1 + length_factor * 0.1)

def get_system_info() -> Dict[str, Any]:
    """Get system information for monitoring"""
    try:
        memory = psutil.virtual_memory()
        cpu_percent = psutil.cpu_percent(interval=1)
        
        system_info = {
            "cpu_percent": cpu_percent,
            "memory_total_gb": round(memory.total / (1024**3), 2),
            "memory_available_gb": round(memory.available / (1024**3), 2),
            "memory_percent": memory.percent,
            "torch_version": torch.__version__ if torch else "Not available"
        }
        
        # GPU information if available
        if torch.cuda.is_available():
            gpu_memory = torch.cuda.get_device_properties(0).total_memory
            gpu_allocated = torch.cuda.memory_allocated(0)
            gpu_cached = torch.cuda.memory_reserved(0)
            
            system_info.update({
                "gpu_available": True,
                "gpu_name": torch.cuda.get_device_name(0),
                "gpu_memory_total_gb": round(gpu_memory / (1024**3), 2),
                "gpu_memory_allocated_gb": round(gpu_allocated / (1024**3), 2),
                "gpu_memory_cached_gb": round(gpu_cached / (1024**3), 2),
                "gpu_memory_free_gb": round((gpu_memory - gpu_allocated) / (1024**3), 2)
            })
        else:
            system_info["gpu_available"] = False
        
        return system_info
        
    except Exception as e:
        logger.error(f"Error getting system info: {e}")
        return {"error": str(e)}

def create_text_hash(text: str, operation: str) -> str:
    """Create a hash for text caching"""
    content = f"{operation}:{text}"
    return hashlib.md5(content.encode()).hexdigest()

def validate_text_input(text: str, max_length: int = 2000) -> tuple[bool, Optional[str]]:
    """Validate text input for processing"""
    if not text:
        return False, "Text cannot be empty"
    
    if not text.strip():
        return False, "Text cannot be only whitespace"
    
    if len(text) > max_length:
        return False, f"Text exceeds maximum length of {max_length} characters"
    
    # Check for potentially problematic patterns
    if re.search(r'(.)\1{50,}', text):  # 50+ repeated characters
        return False, "Text contains excessive repeated characters"
    
    return True, None

def format_processing_result(
    original_text: str,
    processed_text: str,
    operation: str,
    processing_time: float,
    metadata: Dict[str, Any] = None
) -> Dict[str, Any]:
    """Format processing result with consistent structure"""
    result = {
        "original_text": original_text,
        "processed_text": processed_text,
        "operation": operation,
        "processing_time": round(processing_time, 3),
        "character_count_original": len(original_text),
        "character_count_processed": len(processed_text),
        "timestamp": time.time()
    }
    
    if metadata:
        result["metadata"] = metadata
    
    return result

def extract_operation_metrics(
    original_text: str,
    processed_text: str,
    operation: str
) -> Dict[str, Any]:
    """Extract metrics about the operation performed"""
    original_words = len(original_text.split())
    processed_words = len(processed_text.split())
    
    metrics = {
        "word_count_original": original_words,
        "word_count_processed": processed_words,
        "word_count_change": processed_words - original_words,
        "compression_ratio": processed_words / original_words if original_words > 0 else 0,
        "operation_effectiveness": calculate_operation_effectiveness(
            original_text, processed_text, operation
        )
    }
    
    return metrics

def calculate_operation_effectiveness(
    original: str,
    processed: str,
    operation: str
) -> float:
    """Calculate effectiveness score for the operation (0-1)"""
    if not original or not processed:
        return 0.0
    
    original_length = len(original)
    processed_length = len(processed)
    
    # Basic effectiveness based on operation type
    if operation == "shorten":
        if processed_length < original_length:
            reduction = (original_length - processed_length) / original_length
            return min(reduction * 2, 1.0)  # More reduction = higher score
        return 0.0
    
    elif operation == "extend":
        if processed_length > original_length:
            expansion = (processed_length - original_length) / original_length
            return min(expansion, 1.0)  # More expansion = higher score
        return 0.0
    
    elif operation in ["refine", "rephrase"]:
        # For refine/rephrase, score based on length similarity and difference
        length_similarity = 1 - abs(processed_length - original_length) / max(original_length, processed_length)
        text_difference = 1 - (original.lower() == processed.lower())  # Different text is good
        return (length_similarity + text_difference) / 2
    
    return 0.5  # Default score

def log_performance_metrics(
    operation: str,
    processing_time: float,
    text_length: int,
    success: bool = True
):
    """Log performance metrics for monitoring"""
    chars_per_second = text_length / processing_time if processing_time > 0 else 0
    
    logger.info(
        f"Performance: {operation} | "
        f"Time: {processing_time:.3f}s | "
        f"Length: {text_length} chars | "
        f"Speed: {chars_per_second:.1f} chars/s | "
        f"Success: {success}"
    )

def clean_model_output(output: str, max_sentences: int = 3) -> str:
    """Clean and limit model output"""
    if not output:
        return ""
    
    # Split into sentences
    sentences = re.split(r'[.!?]+', output.strip())
    
    # Take first N complete sentences
    clean_sentences = []
    for sentence in sentences[:max_sentences]:
        cleaned = sentence.strip()
        if cleaned and len(cleaned) > 5:  # Minimum sentence length
            clean_sentences.append(cleaned)
    
    result = '. '.join(clean_sentences)
    if result and not result.endswith('.'):
        result += '.'
    
    return result

def is_gpu_available() -> bool:
    """Check if GPU is available and working"""
    try:
        return torch.cuda.is_available() and torch.cuda.device_count() > 0
    except Exception:
        return False

def get_memory_usage() -> Dict[str, float]:
    """Get current memory usage"""
    try:
        memory = psutil.virtual_memory()
        usage = {
            "system_memory_gb": round(memory.used / (1024**3), 2),
            "system_memory_percent": memory.percent
        }
        
        if is_gpu_available():
            usage.update({
                "gpu_memory_allocated_gb": round(torch.cuda.memory_allocated() / (1024**3), 2),
                "gpu_memory_cached_gb": round(torch.cuda.memory_reserved() / (1024**3), 2)
            })
        
        return usage
    except Exception as e:
        logger.error(f"Error getting memory usage: {e}")
        return {}

class PerformanceMonitor:
    """Monitor performance metrics over time"""
    
    def __init__(self, max_history: int = 100):
        self.max_history = max_history
        self.processing_times: List[float] = []
        self.operation_counts: Dict[str, int] = {}
        self.error_counts: Dict[str, int] = {}
    
    def record_processing(self, operation: str, processing_time: float, success: bool = True):
        """Record a processing operation"""
        self.processing_times.append(processing_time)
        
        # Keep only recent history
        if len(self.processing_times) > self.max_history:
            self.processing_times = self.processing_times[-self.max_history:]
        
        # Count operations
        self.operation_counts[operation] = self.operation_counts.get(operation, 0) + 1
        
        # Count errors
        if not success:
            self.error_counts[operation] = self.error_counts.get(operation, 0) + 1
    
    def get_stats(self) -> Dict[str, Any]:
        """Get performance statistics"""
        if not self.processing_times:
            return {"no_data": True}
        
        import statistics
        
        return {
            "avg_processing_time": round(statistics.mean(self.processing_times), 3),
            "median_processing_time": round(statistics.median(self.processing_times), 3),
            "min_processing_time": round(min(self.processing_times), 3),
            "max_processing_time": round(max(self.processing_times), 3),
            "total_operations": sum(self.operation_counts.values()),
            "operation_counts": self.operation_counts.copy(),
            "error_counts": self.error_counts.copy(),
            "error_rate": sum(self.error_counts.values()) / sum(self.operation_counts.values()) if self.operation_counts else 0
        }

# Global performance monitor instance
performance_monitor = PerformanceMonitor()

"""
QuillQuip application configuration.

Defaults target local Qwen2.5 Instruct inference on macOS (MPS/CPU),
with optional CUDA 4-bit quantization on NVIDIA machines.
"""

from pydantic_settings import BaseSettings
from typing import Optional, Dict, Any
import os
import torch

class Settings(BaseSettings):
    """QuillQuip application settings with advanced model configuration"""
    
    # Server settings
    HOST: str = "127.0.0.1"
    PORT: int = 8000
    DEBUG: bool = True
    LOG_LEVEL: str = "INFO"
    
    # Model settings - local instruct model for Mac (Apple Silicon / CPU)
    # Default: Qwen2.5-3B-Instruct for stronger rewriting on 16GB+ machines.
    # Auto-falls back to 1.5B when total system RAM is under 16GB (unless MODEL_NAME is set in .env).
    MODEL_NAME: str = "Qwen/Qwen2.5-3B-Instruct"
    MODEL_NAME_LOW_MEMORY: str = "Qwen/Qwen2.5-1.5B-Instruct"
    AUTO_SELECT_MODEL_BY_RAM: bool = True
    MIN_RAM_GB_FOR_3B: float = 16.0
    MODEL_CACHE_DIR: Optional[str] = None
    MAX_LENGTH: int = 1024
    TEMPERATURE: float = 0.7
    
    # Memory and performance settings
    # bitsandbytes 4-bit is CUDA-only; leave enabled for Linux/NVIDIA, auto-disabled on Mac.
    USE_4BIT_QUANTIZATION: bool = True
    COMPUTE_DTYPE: str = "float16"
    MAX_MEMORY_GB: float = 8.0
    ENABLE_MODEL_WARMUP: bool = True
    WARMUP_ITERATIONS: int = 2
    
    # Generation settings for each operation
    GENERATION_CONFIGS: Dict[str, Dict[str, Any]] = {
        "refine": {
            "temperature": 0.3,
            "max_new_tokens": 256,
            "top_p": 0.9,
            "repetition_penalty": 1.05,
        },
        "rephrase": {
            "temperature": 0.7,
            "max_new_tokens": 256,
            "top_p": 0.9,
            "repetition_penalty": 1.1,
        },
        "shorten": {
            "temperature": 0.2,
            "max_new_tokens": 160,
            "top_p": 0.9,
            "repetition_penalty": 1.05,
        },
        "extend": {
            "temperature": 0.6,
            "max_new_tokens": 384,
            "top_p": 0.9,
            "repetition_penalty": 1.05,
        }
    }
    
    # API settings
    API_TIMEOUT: int = 30
    MAX_TEXT_LENGTH: int = 5000  # Increased for better functionality
    REQUEST_QUEUE_SIZE: int = 10
    MAX_CONCURRENT_REQUESTS: int = 5
    ENABLE_STREAMING: bool = True
    
    # Caching settings
    ENABLE_RESPONSE_CACHE: bool = True
    CACHE_TTL_SECONDS: int = 3600  # 1 hour
    MAX_CACHE_SIZE: int = 1000
    ENABLE_REQUEST_DEDUPLICATION: bool = True
    
    # Performance monitoring
    ENABLE_PERFORMANCE_MONITORING: bool = True
    PERFORMANCE_HISTORY_SIZE: int = 1000
    LOG_PERFORMANCE_METRICS: bool = True
    
    # Text processing settings
    ENABLE_CONTEXT_DETECTION: bool = True
    ENABLE_CONFIDENCE_SCORING: bool = True
    MIN_CONFIDENCE_THRESHOLD: float = 0.7
    FALLBACK_ON_LOW_CONFIDENCE: bool = True
    
    # Preprocessing settings
    ENABLE_TEXT_PREPROCESSING: bool = True
    MAX_SENTENCE_LENGTH: int = 500
    ENABLE_PROFANITY_FILTER: bool = False
    
    # Advanced features
    ENABLE_TEXT_ANALYSIS: bool = True
    ENABLE_BATCH_PROCESSING: bool = True
    MAX_BATCH_SIZE: int = 10
    ENABLE_OPERATION_PREVIEW: bool = True
    
    # Quantization configuration
    QUANTIZATION_CONFIG: Dict[str, Any] = {
        "load_in_4bit": True,
        "bnb_4bit_compute_dtype": "float16",
        "bnb_4bit_use_double_quant": True,
        "bnb_4bit_quant_type": "nf4",
        "bnb_4bit_quant_storage": "uint8"
    }
    
    # Torch optimization settings
    TORCH_COMPILE: bool = False  # Enable for PyTorch 2.0+
    USE_FLASH_ATTENTION: bool = False  # Enable if available
    ENABLE_GRADIENT_CHECKPOINTING: bool = False  # Not needed for inference
    
    # Resource monitoring thresholds
    MEMORY_WARNING_THRESHOLD: float = 0.85
    MEMORY_CRITICAL_THRESHOLD: float = 0.95
    CPU_WARNING_THRESHOLD: float = 90.0
    
    # Error handling
    MAX_RETRY_ATTEMPTS: int = 3
    RETRY_DELAY_SECONDS: float = 1.0
    ENABLE_CIRCUIT_BREAKER: bool = True
    CIRCUIT_BREAKER_FAILURE_THRESHOLD: int = 5
    CIRCUIT_BREAKER_RECOVERY_TIMEOUT: int = 60
    
    @property
    def get_device(self) -> str:
        """Get optimal device for model"""
        if torch.cuda.is_available():
            return "cuda"
        elif hasattr(torch.backends, 'mps') and torch.backends.mps.is_available():
            return "mps"  # Apple Silicon
        else:
            return "cpu"
    
    @property
    def should_use_quantization(self) -> bool:
        """Determine if quantization should be used"""
        return self.USE_4BIT_QUANTIZATION and self.get_device == "cuda"
    
    def resolve_model_name(self) -> str:
        """
        Choose the instruct model for this machine.
        Prefer 3B on 16GB+ RAM; fall back to 1.5B on smaller machines.
        Explicit MODEL_NAME in the environment still wins via pydantic loading,
        but AUTO_SELECT_MODEL_BY_RAM can override the 3B default when RAM is low.
        """
        import psutil
        
        configured = self.MODEL_NAME
        if not self.AUTO_SELECT_MODEL_BY_RAM:
            return configured
        
        # Only auto-downgrade the default 3B family, never force-upgrade a custom choice.
        is_default_3b = configured.startswith("Qwen/Qwen2.5-3B")
        if not is_default_3b:
            return configured
        
        total_ram_gb = psutil.virtual_memory().total / (1024 ** 3)
        if total_ram_gb < self.MIN_RAM_GB_FOR_3B:
            return self.MODEL_NAME_LOW_MEMORY
        return configured
    
    def get_generation_config(self, operation: str) -> Dict[str, Any]:
        """Get generation configuration for specific operation"""
        return self.GENERATION_CONFIGS.get(operation, self.GENERATION_CONFIGS["refine"])
    
    class Config:
        env_file = ".env"
        extra = "ignore"

# Global settings instance
settings = Settings()
# Apply RAM-aware model selection once at import time
settings.MODEL_NAME = settings.resolve_model_name()

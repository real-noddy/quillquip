"""
QuillQuip text processing model handler.

Loads a local Hugging Face instruct model (default: Qwen2.5) and runs
refine / rephrase / shorten / extend inference for the macOS app.
"""

import torch
from transformers import (
    AutoTokenizer, 
    AutoModelForCausalLM, 
    GenerationConfig
)
from loguru import logger
import asyncio
import gc
import time
import json
import re
import threading
from typing import Dict, Optional, List, Tuple, Any, Union
from datetime import datetime, timedelta
from collections import defaultdict, OrderedDict
from dataclasses import dataclass
from enum import Enum
import psutil
import hashlib

try:
    from transformers import BitsAndBytesConfig
except ImportError:  # bitsandbytes is optional (CUDA-only)
    BitsAndBytesConfig = None  # type: ignore

from config.settings import settings
from utils.helpers import (
    sanitize_text, 
    validate_text_input, 
    get_memory_usage, 
    log_performance_metrics,
    clean_model_output,
    performance_monitor
)

class TextType(Enum):
    """Detected text types for context-aware processing"""
    EMAIL = "email"
    CODE = "code"
    ACADEMIC = "academic"
    BUSINESS = "business"
    CREATIVE = "creative"
    TECHNICAL = "technical"
    CASUAL = "casual"
    UNKNOWN = "unknown"

@dataclass
class ProcessingResult:
    """Enhanced result structure with metadata"""
    original_text: str
    processed_text: str
    operation: str
    processing_time: float
    confidence_score: float
    text_type: TextType
    metadata: Dict[str, Any]
    success: bool = True
    error_message: Optional[str] = None

class RequestCache:
    """Advanced caching system with TTL and LRU eviction"""
    
    def __init__(self, max_size: int = 1000, ttl_seconds: int = 3600):
        self.max_size = max_size
        self.ttl_seconds = ttl_seconds
        self._cache: OrderedDict[str, Tuple[str, datetime]] = OrderedDict()
        self._lock = threading.Lock()
    
    def get(self, key: str) -> Optional[str]:
        """Get cached result if valid"""
        with self._lock:
            if key in self._cache:
                result, timestamp = self._cache[key]
                
                # Check if expired
                if datetime.now() - timestamp > timedelta(seconds=self.ttl_seconds):
                    del self._cache[key]
                    return None
                
                # Move to end (LRU)
                self._cache.move_to_end(key)
                return result
            
            return None
    
    def set(self, key: str, value: str) -> None:
        """Cache result with TTL"""
        with self._lock:
            # Remove oldest if at capacity
            while len(self._cache) >= self.max_size:
                self._cache.popitem(last=False)
            
            self._cache[key] = (value, datetime.now())
    
    def clear(self) -> None:
        """Clear all cached entries"""
        with self._lock:
            self._cache.clear()
    
    def size(self) -> int:
        """Get current cache size"""
        return len(self._cache)

class CircuitBreaker:
    """Circuit breaker pattern for error handling"""
    
    def __init__(self, failure_threshold: int = 5, recovery_timeout: int = 60):
        self.failure_threshold = failure_threshold
        self.recovery_timeout = recovery_timeout
        self.failure_count = 0
        self.last_failure_time = None
        self.state = "CLOSED"  # CLOSED, OPEN, HALF_OPEN
        self._lock = threading.Lock()
    
    def call(self, func, *args, **kwargs):
        """Execute function with circuit breaker protection"""
        with self._lock:
            if self.state == "OPEN":
                if (datetime.now() - self.last_failure_time).seconds > self.recovery_timeout:
                    self.state = "HALF_OPEN"
                else:
                    raise RuntimeError("Circuit breaker is OPEN")
            
            try:
                result = func(*args, **kwargs)
                
                if self.state == "HALF_OPEN":
                    self.state = "CLOSED"
                    self.failure_count = 0
                
                return result
                
            except Exception as e:
                self.failure_count += 1
                self.last_failure_time = datetime.now()
                
                if self.failure_count >= self.failure_threshold:
                    self.state = "OPEN"
                
                raise e

class TextProcessor:
    """Local instruct-model text processor for QuillQuip operations."""
    
    def __init__(self):
        self.model = None
        self.tokenizer = None
        self.generation_configs: Dict[str, GenerationConfig] = {}
        self.device = settings.get_device
        self.model_name = settings.MODEL_NAME
        self.is_initialized = False
        self.is_warming_up = False
        
        # Enhanced caching and performance
        self.cache = RequestCache(settings.MAX_CACHE_SIZE, settings.CACHE_TTL_SECONDS)
        self.circuit_breaker = CircuitBreaker(
            settings.CIRCUIT_BREAKER_FAILURE_THRESHOLD,
            settings.CIRCUIT_BREAKER_RECOVERY_TIMEOUT
        )
        
        # Performance tracking
        self.processing_stats = defaultdict(list)
        self.request_queue = asyncio.Queue(maxsize=settings.REQUEST_QUEUE_SIZE)
        self.active_requests = 0
        self.max_concurrent = settings.MAX_CONCURRENT_REQUESTS
        
        # Context detection patterns
        self.text_patterns = {
            TextType.EMAIL: [
                r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b',
                r'(dear|hi|hello|regards|sincerely|best)',
                r'(subject:|from:|to:)'
            ],
            TextType.CODE: [
                r'(def|function|class|import|from|return|if|for|while)',
                r'[{}();]',
                r'(console\.log|print|echo)',
                r'(\/\/|\/\*|\*\/|#)'
            ],
            TextType.BUSINESS: [
                r'(meeting|agenda|action items|deadline|budget|revenue)',
                r'(stakeholder|client|customer|partnership)',
                r'(Q[1-4]|quarter|fiscal year)'
            ],
            TextType.ACADEMIC: [
                r'(research|study|analysis|hypothesis|methodology)',
                r'(citation|bibliography|reference|abstract)',
                r'(furthermore|therefore|however|consequently)'
            ],
            TextType.TECHNICAL: [
                r'(configuration|implementation|architecture|API)',
                r'(server|database|network|security)',
                r'(optimization|performance|scalability)'
            ]
        }
        
        logger.info(f"TextProcessor initialized for device: {self.device}")
    
    async def initialize(self) -> None:
        """Initialize the model with enhanced configuration"""
        try:
            logger.info(f"🚀 Initializing QuillQuip TextProcessor...")
            logger.info(f"Model: {self.model_name}")
            logger.info(f"Device: {self.device}")
            logger.info(f"Quantization: {settings.should_use_quantization}")
            
            # Log system resources
            memory_info = get_memory_usage()
            logger.info(f"System Memory: {memory_info}")
            
            # Load tokenizer with caching
            await self._load_tokenizer()
            
            # Load model with optimizations
            await self._load_model()
            
            # Setup generation configurations
            self._setup_generation_configs()
            
            # Warm up model if enabled
            if settings.ENABLE_MODEL_WARMUP:
                await self._warmup_model()
            
            self.is_initialized = True
            logger.info("✅ QuillQuip TextProcessor ready!")
            
            # Log final memory usage
            final_memory = get_memory_usage()
            logger.info(f"Final Memory Usage: {final_memory}")
            
        except Exception as e:
            logger.error(f"❌ Failed to initialize TextProcessor: {e}")
            self.is_initialized = False
            raise
    
    async def _load_tokenizer(self) -> None:
        """Load tokenizer with error handling"""
        logger.info("📥 Loading tokenizer...")
        
        try:
            self.tokenizer = AutoTokenizer.from_pretrained(
                self.model_name,
                trust_remote_code=True,
                cache_dir=settings.MODEL_CACHE_DIR,
                use_fast=True  # Use fast tokenizer if available
            )
            
            # Ensure padding token exists
            if self.tokenizer.pad_token is None:
                self.tokenizer.pad_token = self.tokenizer.eos_token
                logger.info("Set pad_token to eos_token")
            
            logger.info(f"✅ Tokenizer loaded: {type(self.tokenizer).__name__}")
            
        except Exception as e:
            logger.error(f"Failed to load tokenizer: {e}")
            raise
    
    async def _load_model(self) -> None:
        """Load model with optimized configuration"""
        logger.info("📥 Loading model...")
        
        try:
            # Configure quantization (CUDA + bitsandbytes only)
            quantization_config = None
            if settings.should_use_quantization:
                if BitsAndBytesConfig is None:
                    logger.warning("Quantization requested but bitsandbytes is unavailable; loading full precision")
                else:
                    quantization_config = BitsAndBytesConfig(
                        **settings.QUANTIZATION_CONFIG
                    )
                    logger.info("Using 4-bit quantization for memory efficiency")
            
            # Prefer float16 on GPU/MPS, float32 on CPU
            dtype = torch.float16 if self.device in ["cuda", "mps"] else torch.float32
            
            load_kwargs: Dict[str, Any] = {
                "trust_remote_code": True,
                "cache_dir": settings.MODEL_CACHE_DIR,
                "low_cpu_mem_usage": True,
                "torch_dtype": dtype,
            }
            
            if quantization_config:
                load_kwargs.update({
                    "quantization_config": quantization_config,
                    "device_map": "auto",
                })
            elif self.device == "cuda":
                load_kwargs["device_map"] = "auto"
            else:
                # MPS/CPU: load then move explicitly (device_map="mps" is unreliable)
                load_kwargs["device_map"] = None
            
            self.model = AutoModelForCausalLM.from_pretrained(
                self.model_name,
                **load_kwargs
            )
            
            if not quantization_config and self.device in ["cuda", "mps"]:
                self.model = self.model.to(self.device)
            
            self.model.eval()
            
            if settings.TORCH_COMPILE and hasattr(torch, 'compile') and self.device == "cuda":
                logger.info("Enabling torch.compile optimization")
                self.model = torch.compile(self.model)
            
            logger.info(f"✅ Model loaded on device: {next(self.model.parameters()).device}")
            
        except Exception as e:
            logger.error(f"Failed to load model: {e}")
            raise
    
    def _setup_generation_configs(self) -> None:
        """Setup optimized generation configurations for each operation"""
        logger.info("⚙️ Setting up generation configurations...")
        
        for operation, config_dict in settings.GENERATION_CONFIGS.items():
            config = GenerationConfig(
                pad_token_id=self.tokenizer.pad_token_id,
                eos_token_id=self.tokenizer.eos_token_id,
                do_sample=True,
                **config_dict
            )
            self.generation_configs[operation] = config
        
        logger.info(f"✅ Generation configs setup for {len(self.generation_configs)} operations")
    
    async def _warmup_model(self) -> None:
        """Warm up model with sample requests"""
        if self.is_warming_up:
            return
        
        self.is_warming_up = True
        logger.info("🔥 Warming up model...")
        
        try:
            warmup_texts = [
                "This is a sample text for model warmup.",
                "Please refine this example sentence.",
                "Testing the model performance."
            ]
            
            for i, text in enumerate(warmup_texts[:settings.WARMUP_ITERATIONS]):
                logger.info(f"Warmup iteration {i+1}/{settings.WARMUP_ITERATIONS}")
                
                start_time = time.time()
                await self._generate_text(text, "refine", warmup=True)
                warmup_time = time.time() - start_time
                
                logger.info(f"Warmup {i+1} completed in {warmup_time:.2f}s")
            
            logger.info("✅ Model warmup completed")
            
        except Exception as e:
            logger.warning(f"Model warmup failed: {e}")
        finally:
            self.is_warming_up = False
    
    async def process_text(self, text: str, operation: str) -> Union[str, ProcessingResult]:
        """Main text processing entry point with enhanced features"""
        start_time = time.time()
        
        try:
            # Validate inputs
            is_valid, error_msg = validate_text_input(text, settings.MAX_TEXT_LENGTH)
            if not is_valid:
                return ProcessingResult(
                    original_text=text,
                    processed_text="",
                    operation=operation,
                    processing_time=0,
                    confidence_score=0,
                    text_type=TextType.UNKNOWN,
                    metadata={"error": error_msg},
                    success=False,
                    error_message=error_msg
                )
            
            # Check if model is ready
            if not self.is_initialized or not self.model or not self.tokenizer:
                raise RuntimeError("QuillQuip model not initialized")
            
            # Rate limiting
            if self.active_requests >= self.max_concurrent:
                await self.request_queue.put(True)
                await self.request_queue.get()
            
            self.active_requests += 1
            
            try:
                # Preprocess text
                if settings.ENABLE_TEXT_PREPROCESSING:
                    text = self._preprocess_text(text)
                
                # Detect text type for context-aware processing
                text_type = TextType.UNKNOWN
                if settings.ENABLE_CONTEXT_DETECTION:
                    text_type = self._detect_text_type(text)
                
                # Check cache
                cache_key = self._create_cache_key(text, operation, text_type)
                cached_result = None
                if settings.ENABLE_RESPONSE_CACHE:
                    cached_result = self.cache.get(cache_key)
                
                if cached_result:
                    logger.info("📋 Returning cached result")
                    processing_time = time.time() - start_time
                    
                    return ProcessingResult(
                        original_text=text,
                        processed_text=cached_result,
                        operation=operation,
                        processing_time=processing_time,
                        confidence_score=1.0,  # Cached results are fully confident
                        text_type=text_type,
                        metadata={"cached": True},
                        success=True
                    )
                
                # Generate text with circuit breaker protection
                async def generate():
                    return await self._generate_text(text, operation, text_type)
                
                processed_text, confidence = await generate()
                
                # Post-process result
                processed_text = self._postprocess_text(processed_text, text, operation)
                
                # Calculate final confidence score
                if settings.ENABLE_CONFIDENCE_SCORING:
                    confidence = self._calculate_confidence(text, processed_text, operation, confidence)
                
                # Cache result
                if settings.ENABLE_RESPONSE_CACHE and confidence >= settings.MIN_CONFIDENCE_THRESHOLD:
                    self.cache.set(cache_key, processed_text)
                
                processing_time = time.time() - start_time
                
                # Record performance metrics
                if settings.ENABLE_PERFORMANCE_MONITORING:
                    performance_monitor.record_processing(operation, processing_time, True)
                    self.processing_stats[operation].append(processing_time)
                
                if settings.LOG_PERFORMANCE_METRICS:
                    log_performance_metrics(operation, processing_time, len(text), True)
                
                # Create result
                result = ProcessingResult(
                    original_text=text,
                    processed_text=processed_text,
                    operation=operation,
                    processing_time=processing_time,
                    confidence_score=confidence,
                    text_type=text_type,
                    metadata={
                        "model_name": self.model_name,
                        "device": str(self.device),
                        "text_length": len(text),
                        "output_length": len(processed_text)
                    },
                    success=True
                )
                
                # Return simple string for backward compatibility or full result
                return processed_text if not settings.ENABLE_CONFIDENCE_SCORING else result
                
            finally:
                self.active_requests -= 1
                if not self.request_queue.empty():
                    self.request_queue.task_done()
        
        except Exception as e:
            processing_time = time.time() - start_time
            logger.error(f"❌ Text processing failed: {e}")
            
            if settings.ENABLE_PERFORMANCE_MONITORING:
                performance_monitor.record_processing(operation, processing_time, False)
            
            # Return error result
            error_result = ProcessingResult(
                original_text=text,
                processed_text="",
                operation=operation,
                processing_time=processing_time,
                confidence_score=0,
                text_type=TextType.UNKNOWN,
                metadata={"error": str(e)},
                success=False,
                error_message=str(e)
            )
            
            return f"Error processing text: {str(e)}" if not settings.ENABLE_CONFIDENCE_SCORING else error_result
    
    async def _generate_text(self, text: str, operation: str, text_type: TextType = TextType.UNKNOWN, warmup: bool = False) -> Tuple[str, float]:
        """Generate text with the model using chat/instruct formatting when available."""
        prompt = self._create_prompt(text, operation, text_type)
        messages = [
            {
                "role": "system",
                "content": (
                    "You are QuillQuip, a precise writing assistant. "
                    "Return only the rewritten text with no preface, labels, or quotes."
                ),
            },
            {"role": "user", "content": prompt},
        ]

        # Prefer the model's chat template (Qwen/Phi/Llama instruct models)
        if hasattr(self.tokenizer, "apply_chat_template"):
            model_inputs = self.tokenizer.apply_chat_template(
                messages,
                add_generation_prompt=True,
                return_tensors="pt",
            )
            if isinstance(model_inputs, torch.Tensor):
                input_ids = model_inputs
            else:
                input_ids = model_inputs["input_ids"]
        else:
            input_ids = self.tokenizer.encode(
                prompt,
                return_tensors="pt",
                max_length=settings.MAX_LENGTH,
                truncation=True,
            )

        if self.device in ["cuda", "mps"]:
            input_ids = input_ids.to(self.device)

        attention_mask = torch.ones_like(input_ids)
        generation_config = self.generation_configs.get(operation, self.generation_configs["refine"])

        with torch.no_grad():
            outputs = self.model.generate(
                input_ids=input_ids,
                attention_mask=attention_mask,
                generation_config=generation_config,
                use_cache=True,
            )

        # Decode only newly generated tokens
        generated_ids = outputs[0][input_ids.shape[-1]:]
        generated_text = self.tokenizer.decode(generated_ids, skip_special_tokens=True).strip()
        generated_text = self._clean_generated_text(generated_text)

        confidence = 0.85 if generated_text else 0.0
        return generated_text, confidence

    def _clean_generated_text(self, text: str) -> str:
        """Strip common model chatter from the rewrite output."""
        text = text.strip().strip('"').strip("'")
        # Drop leading labels like "Refined:" / "Rephrased:"
        text = re.sub(
            r"^(refined|rephrased|shortened|extended|improved|here(?:'s| is).*?:)\s*",
            "",
            text,
            flags=re.IGNORECASE,
        ).strip()
        return text
    
    def _create_prompt(self, text: str, operation: str, text_type: TextType = TextType.UNKNOWN) -> str:
        """Create context-aware prompts for instruct models."""
        context = text_type.value if text_type != TextType.UNKNOWN else "general writing"
        instructions = {
            "refine": (
                f"Improve grammar, clarity, and style for this {context} text. "
                "Preserve meaning and roughly the same length."
            ),
            "rephrase": (
                f"Rewrite this {context} text with different wording and structure. "
                "Preserve meaning and tone."
            ),
            "shorten": (
                f"Make this {context} text more concise. Keep the key points; remove fluff."
            ),
            "extend": (
                f"Expand this {context} text with useful detail and clearer explanation. "
                "Stay on topic; do not invent unrelated facts."
            ),
        }
        instruction = instructions.get(operation, instructions["refine"])
        return f"{instruction}\n\nText:\n{text}"
    
    def _detect_text_type(self, text: str) -> TextType:
        """Detect text type for context-aware processing"""
        text_lower = text.lower()
        
        # Count pattern matches for each type
        type_scores = {}
        for text_type, patterns in self.text_patterns.items():
            score = 0
            for pattern in patterns:
                matches = len(re.findall(pattern, text_lower, re.IGNORECASE))
                score += matches
            type_scores[text_type] = score
        
        # Return type with highest score, or CASUAL as fallback
        if max(type_scores.values()) > 0:
            return max(type_scores.items(), key=lambda x: x[1])[0]
        
        # Additional heuristics
        if len(text.split()) < 10:
            return TextType.CASUAL
        elif any(word in text_lower for word in ['please', 'thanks', 'hello', 'hi']):
            return TextType.CASUAL
        
        return TextType.UNKNOWN
    
    def _preprocess_text(self, text: str) -> str:
        """Preprocess text for better processing"""
        # Basic sanitization
        text = sanitize_text(text)
        
        # Remove excessive whitespace
        text = re.sub(r'\s+', ' ', text.strip())
        
        # Handle very long sentences
        if len(text) > settings.MAX_SENTENCE_LENGTH:
            sentences = re.split(r'[.!?]+', text)
            if len(sentences) > 1:
                # Take first complete sentence that's not too long
                for sentence in sentences:
                    if len(sentence.strip()) <= settings.MAX_SENTENCE_LENGTH:
                        text = sentence.strip()
                        break
        
        return text
    
    def _postprocess_text(self, generated_text: str, original_text: str, operation: str) -> str:
        """Post-process generated text"""
        if not generated_text.strip():
            return f"Unable to {operation} the text. Please try again."
        
        cleaned = clean_model_output(generated_text, max_sentences=8)
        cleaned = self._clean_generated_text(cleaned)
        
        # Prefer multi-sentence output for extend; keep concise for shorten
        lines = [line.strip() for line in cleaned.split('\n') if line.strip()]
        result = ' '.join(lines) if lines else generated_text.strip()
        
        if not result:
            return f"Unable to {operation} the text. Please try again."
        
        return result
    
    def _calculate_confidence(self, original: str, processed: str, operation: str, generation_confidence: float) -> float:
        """Calculate confidence score for the result"""
        if not processed or processed.startswith("Error"):
            return 0.0
        
        confidence_factors = []
        
        # Generation confidence from model
        confidence_factors.append(generation_confidence)
        
        # Length appropriateness
        original_len = len(original)
        processed_len = len(processed)
        
        if operation == "shorten":
            if processed_len < original_len:
                length_score = min(1.0, (original_len - processed_len) / original_len * 2)
            else:
                length_score = 0.3
        elif operation == "extend":
            if processed_len > original_len:
                length_score = min(1.0, (processed_len - original_len) / original_len)
            else:
                length_score = 0.3
        else:
            # For refine/rephrase, prefer similar length
            length_score = 1.0 - abs(processed_len - original_len) / max(original_len, processed_len)
        
        confidence_factors.append(length_score)
        
        # Content quality (basic checks)
        quality_score = 0.8  # Base quality
        
        # Check for repetition
        words = processed.lower().split()
        if len(set(words)) / len(words) < 0.7:  # Too much repetition
            quality_score -= 0.2
        
        # Check for completion
        if not processed.rstrip().endswith(('.', '!', '?', ':')):
            quality_score -= 0.1
        
        confidence_factors.append(quality_score)
        
        # Calculate weighted average
        return sum(confidence_factors) / len(confidence_factors)
    
    def _calculate_generation_confidence(self, scores) -> float:
        """Calculate confidence from generation scores"""
        try:
            # Average of top probabilities across generated tokens
            confidences = []
            for score in scores[:10]:  # First 10 tokens
                probs = torch.softmax(score[0], dim=-1)
                top_prob = torch.max(probs).item()
                confidences.append(top_prob)
            
            return sum(confidences) / len(confidences) if confidences else 0.5
        except Exception:
            return 0.5
    
    def _create_cache_key(self, text: str, operation: str, text_type: TextType) -> str:
        """Create cache key with text type consideration"""
        content = f"{operation}:{text_type.value}:{text}"
        return hashlib.md5(content.encode()).hexdigest()
    
    # Enhanced API methods
    
    async def analyze_text(self, text: str) -> Dict[str, Any]:
        """Analyze text properties for insights"""
        analysis = {
            "character_count": len(text),
            "word_count": len(text.split()),
            "sentence_count": len(re.split(r'[.!?]+', text)),
            "paragraph_count": len(text.split('\n\n')),
            "detected_type": self._detect_text_type(text).value if settings.ENABLE_CONTEXT_DETECTION else "unknown",
            "readability_score": self._calculate_readability(text),
            "complexity_score": self._calculate_complexity(text)
        }
        
        return analysis
    
    def _calculate_readability(self, text: str) -> float:
        """Basic readability score (simplified Flesch score)"""
        try:
            words = text.split()
            sentences = re.split(r'[.!?]+', text)
            syllables = sum(self._count_syllables(word) for word in words)
            
            if len(sentences) == 0 or len(words) == 0:
                return 0.0
            
            avg_sentence_length = len(words) / len(sentences)
            avg_syllables_per_word = syllables / len(words)
            
            # Simplified Flesch score
            score = 206.835 - (1.015 * avg_sentence_length) - (84.6 * avg_syllables_per_word)
            return max(0.0, min(100.0, score)) / 100.0  # Normalize to 0-1
            
        except Exception:
            return 0.5
    
    def _calculate_complexity(self, text: str) -> float:
        """Calculate text complexity score"""
        try:
            words = text.split()
            unique_words = set(word.lower().strip('.,!?";:') for word in words)
            
            # Vocabulary diversity
            vocabulary_diversity = len(unique_words) / len(words) if words else 0
            
            # Average word length
            avg_word_length = sum(len(word) for word in words) / len(words) if words else 0
            
            # Sentence length variation
            sentences = [s.strip() for s in re.split(r'[.!?]+', text) if s.strip()]
            if len(sentences) > 1:
                sentence_lengths = [len(s.split()) for s in sentences]
                length_variance = sum(abs(l - sum(sentence_lengths)/len(sentence_lengths)) for l in sentence_lengths) / len(sentence_lengths)
            else:
                length_variance = 0
            
            # Combine factors
            complexity = (vocabulary_diversity * 0.4 + 
                         min(avg_word_length / 10, 1.0) * 0.3 + 
                         min(length_variance / 10, 1.0) * 0.3)
            
            return min(1.0, complexity)
            
        except Exception:
            return 0.5
    
    def _count_syllables(self, word: str) -> int:
        """Simple syllable counting"""
        word = word.lower().strip('.,!?";:')
        vowels = 'aeiouy'
        syllable_count = 0
        previous_was_vowel = False
        
        for i, char in enumerate(word):
            is_vowel = char in vowels
            if is_vowel and not previous_was_vowel:
                syllable_count += 1
            previous_was_vowel = is_vowel
        
        # Handle silent e
        if word.endswith('e') and syllable_count > 1:
            syllable_count -= 1
        
        return max(1, syllable_count)
    
    async def batch_process(self, texts: List[str], operation: str) -> List[ProcessingResult]:
        """Process multiple texts with the same operation"""
        results = []
        
        for i, text in enumerate(texts):
            try:
                result = await self.process_text(text, operation)
                
                # Convert string result to ProcessingResult if needed
                if isinstance(result, str):
                    result = ProcessingResult(
                        original_text=text,
                        processed_text=result,
                        operation=operation,
                        processing_time=0,
                        confidence_score=0.8,
                        text_type=TextType.UNKNOWN,
                        metadata={"batch_index": i},
                        success=not result.startswith("Error")
                    )
                
                results.append(result)
                
            except Exception as e:
                logger.error(f"Batch processing error for item {i}: {e}")
                results.append(ProcessingResult(
                    original_text=text,
                    processed_text="",
                    operation=operation,
                    processing_time=0,
                    confidence_score=0,
                    text_type=TextType.UNKNOWN,
                    metadata={"batch_index": i, "error": str(e)},
                    success=False,
                    error_message=str(e)
                ))
        
        return results
    
    async def preview_operation(self, text: str, operation: str) -> Dict[str, Any]:
        """Preview what an operation would do without full processing"""
        analysis = await self.analyze_text(text)
        text_type = self._detect_text_type(text) if settings.ENABLE_CONTEXT_DETECTION else TextType.UNKNOWN
        
        # Estimate changes
        estimated_changes = {
            "refine": {
                "expected_length_change": "0-10%",
                "focus": "Grammar and clarity improvements",
                "confidence": 0.8
            },
            "rephrase": {
                "expected_length_change": "±20%",
                "focus": "Alternative wording and structure",
                "confidence": 0.7
            },
            "shorten": {
                "expected_length_change": "-30-50%",
                "focus": "Remove redundancy and condense",
                "confidence": 0.85
            },
            "extend": {
                "expected_length_change": "+40-80%",
                "focus": "Add details and explanations",
                "confidence": 0.75
            }
        }
        
        preview = {
            "text_analysis": analysis,
            "detected_type": text_type.value,
            "operation_info": estimated_changes.get(operation, {}),
            "processing_estimate": "2-5 seconds",
            "recommendations": self._get_operation_recommendations(text, operation, text_type)
        }
        
        return preview
    
    def _get_operation_recommendations(self, text: str, operation: str, text_type: TextType) -> List[str]:
        """Get recommendations for the operation"""
        recommendations = []
        
        word_count = len(text.split())
        
        if operation == "shorten" and word_count < 20:
            recommendations.append("Text is already quite short, shortening may lose important information")
        elif operation == "extend" and word_count > 200:
            recommendations.append("Text is already lengthy, extension may make it too verbose")
        elif operation == "refine" and text_type == TextType.CODE:
            recommendations.append("Consider using 'rephrase' instead for code documentation")
        
        if text_type == TextType.EMAIL and operation in ["extend", "rephrase"]:
            recommendations.append("For emails, 'refine' often works better to maintain professional tone")
        
        return recommendations
    
    def get_available_operations(self) -> List[Dict[str, str]]:
        """Get enhanced list of available text operations"""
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
        
        return operations
    
    async def health_check(self) -> Dict[str, Any]:
        """Comprehensive health check with enhanced metrics"""
        health_info = {
            "model_loaded": self.is_initialized,
            "model_name": self.model_name,
            "device": str(self.device),
            "warming_up": self.is_warming_up,
            "active_requests": self.active_requests,
            "max_concurrent": self.max_concurrent,
            "cache_info": {
                "enabled": settings.ENABLE_RESPONSE_CACHE,
                "size": self.cache.size(),
                "max_size": settings.MAX_CACHE_SIZE
            },
            "circuit_breaker": {
                "state": self.circuit_breaker.state,
                "failure_count": self.circuit_breaker.failure_count
            },
            "performance_monitoring": settings.ENABLE_PERFORMANCE_MONITORING,
            "memory_usage": get_memory_usage(),
            "features": {
                "quantization": settings.should_use_quantization,
                "context_detection": settings.ENABLE_CONTEXT_DETECTION,
                "confidence_scoring": settings.ENABLE_CONFIDENCE_SCORING,
                "text_analysis": settings.ENABLE_TEXT_ANALYSIS,
                "batch_processing": settings.ENABLE_BATCH_PROCESSING
            }
        }
        
        if settings.ENABLE_PERFORMANCE_MONITORING and self.processing_stats:
            # Add performance statistics
            import statistics
            all_times = []
            for operation_times in self.processing_stats.values():
                all_times.extend(operation_times[-10:])  # Last 10 per operation
            
            if all_times:
                health_info["performance_stats"] = {
                    "avg_processing_time": round(statistics.mean(all_times), 3),
                    "median_processing_time": round(statistics.median(all_times), 3),
                    "operations_by_type": {op: len(times) for op, times in self.processing_stats.items()}
                }
        
        return health_info
    
    async def cleanup(self) -> None:
        """Enhanced cleanup with better resource management"""
        logger.info("🧹 Cleaning up TextProcessor resources...")
        
        try:
            # Clear caches
            self.cache.clear()
            self.processing_stats.clear()
            
            # Cleanup model resources
            if self.model:
                del self.model
                self.model = None
            
            if self.tokenizer:
                del self.tokenizer
                self.tokenizer = None
            
            # Clear generation configs
            self.generation_configs.clear()
            
            # Force garbage collection
            gc.collect()
            
            # Clear GPU cache if available
            if torch.cuda.is_available():
                torch.cuda.empty_cache()
                logger.info("GPU cache cleared")
            
            self.is_initialized = False
            logger.info("✅ TextProcessor cleanup completed")
            
        except Exception as e:
            logger.error(f"Error during cleanup: {e}")

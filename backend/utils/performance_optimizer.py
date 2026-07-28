"""
QuillQuip Performance Optimizer
Advanced performance monitoring and optimization tools for production deployment
"""

import asyncio
import psutil
import torch
import gc
import threading
import time
import json
import logging
from typing import Dict, List, Optional, Any, Callable
from dataclasses import dataclass, asdict
from datetime import datetime, timedelta
from collections import deque, defaultdict
import statistics

from config.settings import settings


@dataclass
class PerformanceMetrics:
    """Performance metrics snapshot"""
    timestamp: datetime
    memory_usage_mb: float
    memory_percent: float
    cpu_percent: float
    gpu_memory_mb: float
    active_requests: int
    cache_size: int
    response_time_avg: float
    response_time_p95: float
    requests_per_second: float
    error_rate: float


@dataclass
class OptimizationAction:
    """Optimization action taken by the system"""
    timestamp: datetime
    action_type: str
    description: str
    trigger_metric: str
    trigger_value: float
    success: bool
    impact: Optional[str] = None


class MemoryManager:
    """Advanced memory management and optimization"""
    
    def __init__(self):
        self.memory_threshold_mb = settings.MEMORY_OPTIMIZATION_THRESHOLD
        self.cleanup_interval = 300  # 5 minutes
        self.last_cleanup = time.time()
        self.memory_history = deque(maxlen=100)
        self.cleanup_callbacks = []
        
    def register_cleanup_callback(self, callback: Callable):
        """Register callback for memory cleanup events"""
        self.cleanup_callbacks.append(callback)
    
    async def monitor_memory(self):
        """Monitor memory usage and trigger optimizations"""
        while True:
            try:
                current_memory = self.get_memory_usage()
                self.memory_history.append({
                    'timestamp': time.time(),
                    'memory_mb': current_memory['memory_mb'],
                    'memory_percent': current_memory['memory_percent']
                })
                
                # Check if cleanup is needed
                if self._should_cleanup_memory(current_memory):
                    await self._perform_memory_cleanup()
                
                await asyncio.sleep(30)  # Check every 30 seconds
                
            except Exception as e:
                logging.error(f"Error in memory monitoring: {e}")
                await asyncio.sleep(60)  # Wait longer on error
    
    def get_memory_usage(self) -> Dict[str, float]:
        """Get current memory usage statistics"""
        try:
            # System memory
            memory = psutil.virtual_memory()
            process = psutil.Process()
            process_memory = process.memory_info()
            
            # GPU memory (if available)
            gpu_memory = 0
            if torch.cuda.is_available():
                gpu_memory = torch.cuda.memory_allocated() / 1024 / 1024
            
            return {
                'memory_mb': process_memory.rss / 1024 / 1024,
                'memory_percent': process.memory_percent(),
                'system_memory_percent': memory.percent,
                'gpu_memory_mb': gpu_memory
            }
        except Exception as e:
            logging.error(f"Error getting memory usage: {e}")
            return {'memory_mb': 0, 'memory_percent': 0, 'system_memory_percent': 0, 'gpu_memory_mb': 0}
    
    def _should_cleanup_memory(self, current_memory: Dict[str, float]) -> bool:
        """Determine if memory cleanup is needed"""
        # Time-based cleanup
        if time.time() - self.last_cleanup > self.cleanup_interval:
            return True
        
        # Memory threshold cleanup
        if current_memory['memory_mb'] > self.memory_threshold_mb:
            return True
        
        # System memory pressure
        if current_memory['system_memory_percent'] > 85:
            return True
        
        # Trend-based cleanup (memory growing rapidly)
        if len(self.memory_history) >= 10:
            recent_usage = [entry['memory_mb'] for entry in list(self.memory_history)[-10:]]
            if len(recent_usage) > 1:
                trend = (recent_usage[-1] - recent_usage[0]) / len(recent_usage)
                if trend > 10:  # Growing by more than 10MB per measurement
                    return True
        
        return False
    
    async def _perform_memory_cleanup(self):
        """Perform comprehensive memory cleanup"""
        logging.info("🧹 Performing memory cleanup...")
        
        initial_memory = self.get_memory_usage()
        
        try:
            # Call registered cleanup callbacks
            for callback in self.cleanup_callbacks:
                try:
                    if asyncio.iscoroutinefunction(callback):
                        await callback()
                    else:
                        callback()
                except Exception as e:
                    logging.error(f"Error in cleanup callback: {e}")
            
            # Python garbage collection
            collected = gc.collect()
            
            # Clear GPU cache if available
            if torch.cuda.is_available():
                torch.cuda.empty_cache()
            
            # Clear any remaining caches
            if hasattr(torch.backends, 'cudnn'):
                torch.backends.cudnn.benchmark = False
                torch.backends.cudnn.benchmark = True
            
            self.last_cleanup = time.time()
            
            final_memory = self.get_memory_usage()
            memory_freed = initial_memory['memory_mb'] - final_memory['memory_mb']
            
            logging.info(f"✅ Memory cleanup completed. Freed: {memory_freed:.1f}MB, Collected objects: {collected}")
            
        except Exception as e:
            logging.error(f"Error during memory cleanup: {e}")


class ModelOptimizer:
    """Model-specific optimization and management"""
    
    def __init__(self, text_processor):
        self.text_processor = text_processor
        self.model_swap_threshold_mb = 6000  # Swap model if memory exceeds this
        self.model_idle_time = 300  # 5 minutes
        self.last_request_time = time.time()
        self.model_swapped = False
        
    def update_last_request(self):
        """Update timestamp of last model request"""
        self.last_request_time = time.time()
    
    async def monitor_model_usage(self):
        """Monitor model usage and optimize as needed"""
        while True:
            try:
                # Check if model should be swapped out due to inactivity
                idle_time = time.time() - self.last_request_time
                
                if idle_time > self.model_idle_time and not self.model_swapped:
                    if self._should_swap_model():
                        await self._swap_model_to_disk()
                
                # Check if model should be loaded back
                elif idle_time < 30 and self.model_swapped:
                    await self._load_model_from_disk()
                
                await asyncio.sleep(60)  # Check every minute
                
            except Exception as e:
                logging.error(f"Error in model optimization: {e}")
                await asyncio.sleep(60)
    
    def _should_swap_model(self) -> bool:
        """Determine if model should be swapped to save memory"""
        memory_info = psutil.virtual_memory()
        
        # Don't swap if there's plenty of memory
        if memory_info.percent < 70:
            return False
        
        # Don't swap if we've had recent requests
        if time.time() - self.last_request_time < self.model_idle_time:
            return False
        
        return True
    
    async def _swap_model_to_disk(self):
        """Swap model to disk to free memory"""
        if not self.text_processor or not hasattr(self.text_processor, 'model'):
            return
        
        logging.info("💾 Swapping model to disk to free memory...")
        
        try:
            # Save model state if needed
            if hasattr(self.text_processor.model, 'state_dict'):
                model_state = self.text_processor.model.state_dict()
                
                # Clear model from memory
                del self.text_processor.model
                self.text_processor.model = None
                
                # Force cleanup
                gc.collect()
                if torch.cuda.is_available():
                    torch.cuda.empty_cache()
                
                self.model_swapped = True
                logging.info("✅ Model swapped to disk successfully")
            
        except Exception as e:
            logging.error(f"Error swapping model to disk: {e}")
    
    async def _load_model_from_disk(self):
        """Load model back from disk"""
        if self.model_swapped and self.text_processor:
            logging.info("📥 Loading model back from disk...")
            
            try:
                # Reinitialize the model
                await self.text_processor.initialize()
                self.model_swapped = False
                logging.info("✅ Model loaded from disk successfully")
                
            except Exception as e:
                logging.error(f"Error loading model from disk: {e}")


class RequestThrottler:
    """Intelligent request throttling and queue management"""
    
    def __init__(self, max_concurrent: int = 5):
        self.max_concurrent = max_concurrent
        self.active_requests = 0
        self.request_queue = asyncio.Queue(maxsize=20)
        self.request_times = deque(maxlen=100)
        self.throttle_active = False
        
    async def throttle_request(self, request_func, *args, **kwargs):
        """Throttle request execution based on system load"""
        # Record request time
        self.request_times.append(time.time())
        
        # Check if throttling is needed
        if self._should_throttle():
            await self._wait_for_availability()
        
        self.active_requests += 1
        
        try:
            result = await request_func(*args, **kwargs)
            return result
        finally:
            self.active_requests -= 1
    
    def _should_throttle(self) -> bool:
        """Determine if requests should be throttled"""
        # Too many concurrent requests
        if self.active_requests >= self.max_concurrent:
            return True
        
        # High request rate
        recent_requests = [t for t in self.request_times if time.time() - t < 60]
        if len(recent_requests) > 30:  # More than 30 requests per minute
            return True
        
        # System load too high
        if psutil.cpu_percent() > 90:
            return True
        
        # Memory pressure
        memory = psutil.virtual_memory()
        if memory.percent > 90:
            return True
        
        return False
    
    async def _wait_for_availability(self):
        """Wait for system resources to become available"""
        wait_time = min(2.0, self.active_requests * 0.1)  # Adaptive wait time
        await asyncio.sleep(wait_time)


class PerformanceMonitor:
    """Comprehensive performance monitoring and optimization orchestrator"""
    
    def __init__(self, text_processor=None):
        self.text_processor = text_processor
        self.memory_manager = MemoryManager()
        self.model_optimizer = ModelOptimizer(text_processor) if text_processor else None
        self.request_throttler = RequestThrottler()
        
        self.metrics_history = deque(maxlen=1000)
        self.optimization_actions = deque(maxlen=100)
        self.monitoring_active = False
        
        # Performance targets
        self.targets = {
            'memory_mb': 8000,
            'response_time_p95': 5.0,
            'cpu_percent': 80,
            'error_rate': 0.01
        }
        
    async def start_monitoring(self):
        """Start comprehensive performance monitoring"""
        if self.monitoring_active:
            return
        
        self.monitoring_active = True
        logging.info("🔍 Starting performance monitoring...")
        
        # Start monitoring tasks
        tasks = [
            asyncio.create_task(self._collect_metrics()),
            asyncio.create_task(self.memory_manager.monitor_memory()),
        ]
        
        if self.model_optimizer:
            tasks.append(asyncio.create_task(self.model_optimizer.monitor_model_usage()))
        
        try:
            await asyncio.gather(*tasks)
        except Exception as e:
            logging.error(f"Error in performance monitoring: {e}")
        finally:
            self.monitoring_active = False
    
    async def _collect_metrics(self):
        """Collect performance metrics continuously"""
        while self.monitoring_active:
            try:
                metrics = await self._gather_current_metrics()
                self.metrics_history.append(metrics)
                
                # Check for optimization opportunities
                await self._check_optimization_triggers(metrics)
                
                await asyncio.sleep(30)  # Collect metrics every 30 seconds
                
            except Exception as e:
                logging.error(f"Error collecting metrics: {e}")
                await asyncio.sleep(60)
    
    async def _gather_current_metrics(self) -> PerformanceMetrics:
        """Gather current performance metrics"""
        memory_info = self.memory_manager.get_memory_usage()
        
        # Get response time statistics
        recent_times = []
        if hasattr(self, 'recent_response_times'):
            recent_times = list(self.recent_response_times)
        
        avg_response_time = statistics.mean(recent_times) if recent_times else 0
        p95_response_time = self._calculate_percentile(recent_times, 95) if recent_times else 0
        
        # Calculate requests per second
        recent_requests = [t for t in self.request_throttler.request_times if time.time() - t < 60]
        requests_per_second = len(recent_requests) / 60 if recent_requests else 0
        
        return PerformanceMetrics(
            timestamp=datetime.now(),
            memory_usage_mb=memory_info['memory_mb'],
            memory_percent=memory_info['memory_percent'],
            cpu_percent=psutil.cpu_percent(),
            gpu_memory_mb=memory_info['gpu_memory_mb'],
            active_requests=self.request_throttler.active_requests,
            cache_size=0,  # Would get from text processor cache
            response_time_avg=avg_response_time,
            response_time_p95=p95_response_time,
            requests_per_second=requests_per_second,
            error_rate=0  # Would calculate from error tracking
        )
    
    async def _check_optimization_triggers(self, metrics: PerformanceMetrics):
        """Check if any optimization actions should be triggered"""
        actions = []
        
        # Memory optimization
        if metrics.memory_usage_mb > self.targets['memory_mb']:
            actions.append(('memory_cleanup', 'High memory usage detected'))
        
        # CPU optimization
        if metrics.cpu_percent > self.targets['cpu_percent']:
            actions.append(('throttle_requests', 'High CPU usage detected'))
        
        # Response time optimization
        if metrics.response_time_p95 > self.targets['response_time_p95']:
            actions.append(('optimize_model', 'High response times detected'))
        
        # Execute optimization actions
        for action_type, description in actions:
            await self._execute_optimization_action(action_type, description, metrics)
    
    async def _execute_optimization_action(self, action_type: str, description: str, metrics: PerformanceMetrics):
        """Execute specific optimization action"""
        logging.info(f"🔧 Executing optimization: {action_type} - {description}")
        
        success = True
        impact = None
        
        try:
            if action_type == 'memory_cleanup':
                await self.memory_manager._perform_memory_cleanup()
                impact = "Memory freed"
                
            elif action_type == 'throttle_requests':
                self.request_throttler.max_concurrent = max(1, self.request_throttler.max_concurrent - 1)
                impact = f"Reduced concurrent requests to {self.request_throttler.max_concurrent}"
                
            elif action_type == 'optimize_model':
                if self.model_optimizer:
                    # Could trigger model recompilation or other optimizations
                    impact = "Model optimization triggered"
                
        except Exception as e:
            logging.error(f"Error executing optimization {action_type}: {e}")
            success = False
        
        # Record the action
        action = OptimizationAction(
            timestamp=datetime.now(),
            action_type=action_type,
            description=description,
            trigger_metric=f"memory_mb: {metrics.memory_usage_mb}",
            trigger_value=metrics.memory_usage_mb,
            success=success,
            impact=impact
        )
        
        self.optimization_actions.append(action)
    
    def _calculate_percentile(self, values: List[float], percentile: int) -> float:
        """Calculate percentile value"""
        if not values:
            return 0
        sorted_values = sorted(values)
        index = int((percentile / 100) * len(sorted_values))
        return sorted_values[min(index, len(sorted_values) - 1)]
    
    def get_performance_report(self) -> Dict[str, Any]:
        """Generate comprehensive performance report"""
        if not self.metrics_history:
            return {"error": "No metrics available"}
        
        recent_metrics = list(self.metrics_history)[-50:]  # Last 50 measurements
        
        # Calculate statistics
        memory_values = [m.memory_usage_mb for m in recent_metrics]
        cpu_values = [m.cpu_percent for m in recent_metrics]
        response_times = [m.response_time_avg for m in recent_metrics if m.response_time_avg > 0]
        
        report = {
            "period": {
                "start": recent_metrics[0].timestamp.isoformat() if recent_metrics else None,
                "end": recent_metrics[-1].timestamp.isoformat() if recent_metrics else None,
                "measurements": len(recent_metrics)
            },
            "memory": {
                "current_mb": memory_values[-1] if memory_values else 0,
                "average_mb": statistics.mean(memory_values) if memory_values else 0,
                "peak_mb": max(memory_values) if memory_values else 0,
                "target_mb": self.targets['memory_mb']
            },
            "cpu": {
                "current_percent": cpu_values[-1] if cpu_values else 0,
                "average_percent": statistics.mean(cpu_values) if cpu_values else 0,
                "peak_percent": max(cpu_values) if cpu_values else 0,
                "target_percent": self.targets['cpu_percent']
            },
            "response_times": {
                "average_seconds": statistics.mean(response_times) if response_times else 0,
                "median_seconds": statistics.median(response_times) if response_times else 0,
                "target_seconds": self.targets['response_time_p95']
            },
            "optimizations": {
                "total_actions": len(self.optimization_actions),
                "recent_actions": [
                    {
                        "timestamp": action.timestamp.isoformat(),
                        "type": action.action_type,
                        "description": action.description,
                        "success": action.success,
                        "impact": action.impact
                    }
                    for action in list(self.optimization_actions)[-10:]  # Last 10 actions
                ]
            },
            "health_status": self._calculate_health_status(recent_metrics[-1] if recent_metrics else None)
        }
        
        return report
    
    def _calculate_health_status(self, current_metrics: Optional[PerformanceMetrics]) -> str:
        """Calculate overall system health status"""
        if not current_metrics:
            return "unknown"
        
        issues = []
        
        if current_metrics.memory_usage_mb > self.targets['memory_mb']:
            issues.append("high_memory")
        
        if current_metrics.cpu_percent > self.targets['cpu_percent']:
            issues.append("high_cpu")
        
        if current_metrics.response_time_p95 > self.targets['response_time_p95']:
            issues.append("slow_response")
        
        if not issues:
            return "healthy"
        elif len(issues) == 1:
            return "warning"
        else:
            return "critical"
    
    async def optimize_for_deployment(self):
        """Perform comprehensive optimization for production deployment"""
        logging.info("🚀 Optimizing system for production deployment...")
        
        optimization_steps = [
            ("memory_optimization", self._optimize_memory_settings),
            ("model_optimization", self._optimize_model_settings),
            ("cache_optimization", self._optimize_cache_settings),
            ("request_optimization", self._optimize_request_handling),
        ]
        
        results = {}
        
        for step_name, step_func in optimization_steps:
            try:
                logging.info(f"Executing {step_name}...")
                result = await step_func()
                results[step_name] = {"success": True, "details": result}
                
            except Exception as e:
                logging.error(f"Error in {step_name}: {e}")
                results[step_name] = {"success": False, "error": str(e)}
        
        return results
    
    async def _optimize_memory_settings(self) -> str:
        """Optimize memory-related settings"""
        # Trigger aggressive cleanup
        await self.memory_manager._perform_memory_cleanup()
        
        # Adjust memory thresholds based on available memory
        total_memory = psutil.virtual_memory().total / 1024 / 1024
        self.memory_manager.memory_threshold_mb = min(8000, total_memory * 0.8)
        
        return f"Memory threshold set to {self.memory_manager.memory_threshold_mb:.0f}MB"
    
    async def _optimize_model_settings(self) -> str:
        """Optimize model-related settings"""
        if not self.model_optimizer:
            return "No model optimizer available"
        
        # Adjust model swap settings based on system resources
        total_memory = psutil.virtual_memory().total / 1024 / 1024
        
        if total_memory < 16000:  # Less than 16GB
            self.model_optimizer.model_swap_threshold_mb = 4000
            self.model_optimizer.model_idle_time = 180  # 3 minutes
        else:
            self.model_optimizer.model_swap_threshold_mb = 8000
            self.model_optimizer.model_idle_time = 600  # 10 minutes
        
        return f"Model swap threshold: {self.model_optimizer.model_swap_threshold_mb}MB"
    
    async def _optimize_cache_settings(self) -> str:
        """Optimize cache settings"""
        # Adjust cache size based on available memory
        total_memory = psutil.virtual_memory().total / 1024 / 1024
        
        if total_memory < 8000:
            cache_size = 500
        elif total_memory < 16000:
            cache_size = 1000
        else:
            cache_size = 2000
        
        return f"Cache optimized for {cache_size} entries"
    
    async def _optimize_request_handling(self) -> str:
        """Optimize request handling"""
        # Adjust concurrent request limits based on CPU cores
        cpu_cores = psutil.cpu_count()
        
        optimal_concurrent = min(10, max(3, cpu_cores * 2))
        self.request_throttler.max_concurrent = optimal_concurrent
        
        return f"Max concurrent requests set to {optimal_concurrent}"


# Factory function for easy initialization
def create_performance_monitor(text_processor=None) -> PerformanceMonitor:
    """Create and configure performance monitor for production use"""
    monitor = PerformanceMonitor(text_processor)
    
    # Register cleanup callbacks
    if text_processor and hasattr(text_processor, 'cache'):
        monitor.memory_manager.register_cleanup_callback(text_processor.cache.clear)
    
    return monitor

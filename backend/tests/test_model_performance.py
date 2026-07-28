"""
QuillQuip Model Performance Testing Suite
Comprehensive tests for GPT-OSS 20B model performance, memory usage, and scalability
"""

import pytest
import asyncio
import time
import psutil
import threading
import statistics
from typing import List, Dict, Any
import concurrent.futures
from dataclasses import dataclass

from models.text_processor import TextProcessor, TextType, ProcessingResult
from config.settings import settings
from utils.helpers import get_memory_usage


@dataclass
class PerformanceMetrics:
    """Container for performance measurement results"""
    operation: str
    text_length: int
    processing_time: float
    memory_before: float
    memory_after: float
    memory_peak: float
    cpu_usage: float
    confidence_score: float
    success: bool
    error: str = None


class ModelPerformanceTests:
    """Comprehensive model performance testing suite"""
    
    @pytest.fixture(scope="class")
    async def text_processor(self):
        """Initialize text processor for testing"""
        processor = TextProcessor()
        await processor.initialize()
        yield processor
        await processor.cleanup()
    
    @pytest.fixture
    def sample_texts(self):
        """Sample texts of varying lengths for testing"""
        return {
            "short": "Hello world.",
            "medium": "This is a medium-length text that contains several sentences. It should provide a good test case for the model processing capabilities. The text includes various punctuation marks and different sentence structures.",
            "long": """This is a much longer text that spans multiple paragraphs and contains substantial content for testing. 
            
            The purpose of this extended text is to evaluate how the model handles larger inputs and whether performance degrades with increased text length. This text includes multiple sentences, various vocabulary, and different writing styles.
            
            Furthermore, this text serves as a comprehensive test case for memory usage patterns and processing time scaling. It helps us understand the model's behavior under more realistic usage scenarios where users might process longer documents or substantial content blocks.""",
            "very_long": " ".join(["This is sentence number {}.".format(i) for i in range(1, 101)]),  # 100 sentences
            "email": """Dear John,
            
            I hope this email finds you well. I wanted to follow up on our meeting yesterday regarding the quarterly project review. Please find attached the documents we discussed.
            
            Best regards,
            Sarah""",
            "technical": """The implementation uses a microservices architecture with containerized deployments. Each service is independently scalable and follows RESTful API design principles. The system incorporates circuit breakers, load balancing, and comprehensive monitoring."""
        }
    
    @pytest.mark.asyncio
    async def test_single_operation_performance(self, text_processor, sample_texts):
        """Test performance of individual operations"""
        operations = ["refine", "rephrase", "shorten", "extend"]
        results = []
        
        for operation in operations:
            for text_name, text_content in sample_texts.items():
                metrics = await self._measure_operation_performance(
                    text_processor, text_content, operation, text_name
                )
                results.append(metrics)
                
                # Assert performance targets
                assert metrics.processing_time < 10.0, f"{operation} on {text_name} took too long: {metrics.processing_time}s"
                assert metrics.success, f"{operation} on {text_name} failed: {metrics.error}"
                
        # Analyze results
        self._analyze_performance_results(results)
    
    @pytest.mark.asyncio
    async def test_concurrent_requests(self, text_processor, sample_texts):
        """Test performance under concurrent load"""
        concurrency_levels = [1, 3, 5, 8, 10]
        operation = "refine"
        text = sample_texts["medium"]
        
        for concurrency in concurrency_levels:
            print(f"\n🧪 Testing {concurrency} concurrent requests...")
            
            start_time = time.time()
            tasks = []
            
            for i in range(concurrency):
                task = self._measure_operation_performance(
                    text_processor, text, operation, f"concurrent_{i}"
                )
                tasks.append(task)
            
            results = await asyncio.gather(*tasks, return_exceptions=True)
            total_time = time.time() - start_time
            
            # Analyze concurrent performance
            successful_results = [r for r in results if isinstance(r, PerformanceMetrics) and r.success]
            failed_results = [r for r in results if not isinstance(r, PerformanceMetrics) or not r.success]
            
            success_rate = len(successful_results) / len(results)
            avg_processing_time = statistics.mean([r.processing_time for r in successful_results]) if successful_results else 0
            
            print(f"  ✅ Success rate: {success_rate:.2%}")
            print(f"  ⏱️  Average processing time: {avg_processing_time:.2f}s")
            print(f"  🔄 Total time: {total_time:.2f}s")
            
            # Assert quality thresholds
            assert success_rate >= 0.9, f"Success rate too low: {success_rate:.2%}"
            assert avg_processing_time < 8.0, f"Average processing time too high: {avg_processing_time:.2f}s"
    
    @pytest.mark.asyncio
    async def test_memory_usage_scaling(self, text_processor, sample_texts):
        """Test memory usage patterns with different text sizes"""
        memory_results = []
        
        # Test memory usage for different text sizes
        for text_name, text_content in sample_texts.items():
            initial_memory = self._get_current_memory()
            
            # Process text and monitor memory
            result = await text_processor.process_text(text_content, "refine")
            peak_memory = self._get_current_memory()
            
            # Force cleanup
            import gc
            gc.collect()
            final_memory = self._get_current_memory()
            
            memory_usage = {
                "text_name": text_name,
                "text_length": len(text_content),
                "initial_memory": initial_memory,
                "peak_memory": peak_memory,
                "final_memory": final_memory,
                "memory_increase": peak_memory - initial_memory,
                "memory_cleanup": peak_memory - final_memory
            }
            memory_results.append(memory_usage)
            
            print(f"📊 {text_name}: {memory_usage['memory_increase']:.1f}MB increase, {memory_usage['memory_cleanup']:.1f}MB cleaned up")
        
        # Assert memory constraints
        max_memory_increase = max(r["memory_increase"] for r in memory_results)
        assert max_memory_increase < 1000, f"Memory increase too high: {max_memory_increase:.1f}MB"
        
        # Ensure good memory cleanup
        avg_cleanup_ratio = statistics.mean([
            r["memory_cleanup"] / r["memory_increase"] if r["memory_increase"] > 0 else 1 
            for r in memory_results
        ])
        assert avg_cleanup_ratio > 0.5, f"Poor memory cleanup: {avg_cleanup_ratio:.2%}"
    
    @pytest.mark.asyncio
    async def test_sustained_load(self, text_processor, sample_texts):
        """Test performance under sustained load over time"""
        duration_minutes = 2  # Shorter for testing, can be increased for stress testing
        operation = "refine"
        text = sample_texts["medium"]
        
        print(f"🔥 Running sustained load test for {duration_minutes} minutes...")
        
        start_time = time.time()
        end_time = start_time + (duration_minutes * 60)
        results = []
        
        while time.time() < end_time:
            metrics = await self._measure_operation_performance(
                text_processor, text, operation, "sustained"
            )
            results.append(metrics)
            
            # Brief pause to prevent overwhelming
            await asyncio.sleep(0.1)
        
        # Analyze sustained performance
        successful_results = [r for r in results if r.success]
        processing_times = [r.processing_time for r in successful_results]
        
        if processing_times:
            avg_time = statistics.mean(processing_times)
            median_time = statistics.median(processing_times)
            std_dev = statistics.stdev(processing_times) if len(processing_times) > 1 else 0
            
            print(f"  📈 Total operations: {len(results)}")
            print(f"  ✅ Success rate: {len(successful_results)/len(results):.2%}")
            print(f"  ⏱️  Average time: {avg_time:.2f}s")
            print(f"  📊 Median time: {median_time:.2f}s")
            print(f"  📏 Std deviation: {std_dev:.2f}s")
            
            # Assert performance stability
            assert len(successful_results)/len(results) >= 0.95, "Success rate degraded under sustained load"
            assert std_dev < 2.0, f"Performance too variable: {std_dev:.2f}s std dev"
    
    @pytest.mark.asyncio
    async def test_memory_leak_detection(self, text_processor, sample_texts):
        """Test for memory leaks during extended usage"""
        operation = "refine"
        text = sample_texts["medium"]
        iterations = 20
        
        print("🔍 Testing for memory leaks...")
        
        # Record initial memory
        initial_memory = self._get_current_memory()
        memory_readings = [initial_memory]
        
        for i in range(iterations):
            await text_processor.process_text(text, operation)
            
            # Record memory every few iterations
            if i % 5 == 0:
                current_memory = self._get_current_memory()
                memory_readings.append(current_memory)
                print(f"  Iteration {i}: {current_memory:.1f}MB")
        
        # Force cleanup and final reading
        import gc
        gc.collect()
        final_memory = self._get_current_memory()
        memory_readings.append(final_memory)
        
        # Analyze memory trend
        memory_growth = final_memory - initial_memory
        max_memory = max(memory_readings)
        
        print(f"  📊 Memory growth: {memory_growth:.1f}MB")
        print(f"  📈 Peak memory: {max_memory:.1f}MB")
        
        # Assert no significant memory leaks
        assert memory_growth < 200, f"Possible memory leak detected: {memory_growth:.1f}MB growth"
    
    @pytest.mark.asyncio
    async def test_error_handling_performance(self, text_processor):
        """Test performance when handling errors"""
        error_cases = [
            ("", "Empty text"),
            ("x" * (settings.MAX_TEXT_LENGTH + 100), "Text too long"),
            ("🎉" * 50, "Unicode handling"),
            ("\n\n\n\n", "Whitespace only"),
        ]
        
        for text, description in error_cases:
            start_time = time.time()
            
            try:
                result = await text_processor.process_text(text, "refine")
                processing_time = time.time() - start_time
                
                print(f"  {description}: {processing_time:.3f}s - {'Success' if not str(result).startswith('Error') else 'Error handled'}")
                
                # Even error cases should complete quickly
                assert processing_time < 5.0, f"Error handling too slow for {description}: {processing_time:.3f}s"
                
            except Exception as e:
                processing_time = time.time() - start_time
                print(f"  {description}: {processing_time:.3f}s - Exception: {str(e)[:50]}")
                
                # Exceptions should also be handled quickly
                assert processing_time < 5.0, f"Exception handling too slow for {description}: {processing_time:.3f}s"
    
    async def _measure_operation_performance(
        self, 
        text_processor: TextProcessor, 
        text: str, 
        operation: str, 
        text_name: str
    ) -> PerformanceMetrics:
        """Measure performance metrics for a single operation"""
        
        # Prepare monitoring
        memory_before = self._get_current_memory()
        cpu_before = psutil.cpu_percent()
        
        # Start memory monitoring in background
        peak_memory = memory_before
        monitoring = True
        
        def monitor_memory():
            nonlocal peak_memory, monitoring
            while monitoring:
                current_memory = self._get_current_memory()
                peak_memory = max(peak_memory, current_memory)
                time.sleep(0.01)  # Check every 10ms
        
        monitor_thread = threading.Thread(target=monitor_memory)
        monitor_thread.start()
        
        try:
            # Execute operation
            start_time = time.time()
            result = await text_processor.process_text(text, operation)
            processing_time = time.time() - start_time
            
            # Stop monitoring
            monitoring = False
            monitor_thread.join(timeout=1.0)
            
            memory_after = self._get_current_memory()
            cpu_after = psutil.cpu_percent()
            
            # Extract confidence score if available
            confidence_score = 0.8  # Default
            success = True
            error = None
            
            if isinstance(result, ProcessingResult):
                confidence_score = result.confidence_score
                success = result.success
                error = result.error_message
            elif isinstance(result, str) and result.startswith("Error"):
                success = False
                error = result
            
            return PerformanceMetrics(
                operation=operation,
                text_length=len(text),
                processing_time=processing_time,
                memory_before=memory_before,
                memory_after=memory_after,
                memory_peak=peak_memory,
                cpu_usage=cpu_after - cpu_before,
                confidence_score=confidence_score,
                success=success,
                error=error
            )
            
        except Exception as e:
            monitoring = False
            monitor_thread.join(timeout=1.0)
            
            return PerformanceMetrics(
                operation=operation,
                text_length=len(text),
                processing_time=time.time() - start_time,
                memory_before=memory_before,
                memory_after=self._get_current_memory(),
                memory_peak=peak_memory,
                cpu_usage=0,
                confidence_score=0,
                success=False,
                error=str(e)
            )
    
    def _get_current_memory(self) -> float:
        """Get current memory usage in MB"""
        process = psutil.Process()
        return process.memory_info().rss / 1024 / 1024
    
    def _analyze_performance_results(self, results: List[PerformanceMetrics]):
        """Analyze and report performance results"""
        print("\n📊 Performance Analysis Summary:")
        
        # Group by operation
        by_operation = {}
        for result in results:
            if result.operation not in by_operation:
                by_operation[result.operation] = []
            by_operation[result.operation].append(result)
        
        for operation, op_results in by_operation.items():
            successful = [r for r in op_results if r.success]
            if successful:
                times = [r.processing_time for r in successful]
                avg_time = statistics.mean(times)
                median_time = statistics.median(times)
                max_time = max(times)
                
                print(f"  {operation.upper()}:")
                print(f"    ⏱️  Average: {avg_time:.2f}s")
                print(f"    📊 Median: {median_time:.2f}s") 
                print(f"    📈 Max: {max_time:.2f}s")
                print(f"    ✅ Success: {len(successful)}/{len(op_results)}")


# Pytest configuration and test discovery
def pytest_configure(config):
    """Configure pytest for model performance testing"""
    config.addinivalue_line(
        "markers", "performance: mark test as performance test"
    )
    config.addinivalue_line(
        "markers", "memory: mark test as memory test"
    )
    config.addinivalue_line(
        "markers", "concurrent: mark test as concurrency test"
    )


# Test execution helpers
if __name__ == "__main__":
    import sys
    import os
    
    # Add backend to path
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    
    # Run performance tests
    pytest.main([
        __file__,
        "-v",
        "--tb=short",
        "-m", "not slow"  # Skip slow tests by default
    ])

"""
QuillQuip Load Testing Suite
Advanced load testing for sustained performance under realistic usage patterns
"""

import asyncio
import aiohttp
import time
import statistics
import json
import threading
import queue
from dataclasses import dataclass, field
from typing import List, Dict, Any, Optional
from datetime import datetime, timedelta
import psutil

from config.settings import settings


@dataclass
class LoadTestConfig:
    """Configuration for load testing scenarios"""
    name: str
    concurrent_users: int
    duration_seconds: int
    requests_per_user: int
    think_time_seconds: float
    text_samples: List[str]
    operations: List[str]
    ramp_up_seconds: int = 0


@dataclass
class RequestResult:
    """Result from a single request"""
    timestamp: float
    operation: str
    text_length: int
    response_time: float
    status_code: int
    success: bool
    error: Optional[str] = None
    confidence_score: Optional[float] = None


@dataclass
class LoadTestResults:
    """Complete results from a load test"""
    config: LoadTestConfig
    start_time: datetime
    end_time: datetime
    total_requests: int
    successful_requests: int
    failed_requests: int
    average_response_time: float
    median_response_time: float
    p95_response_time: float
    p99_response_time: float
    max_response_time: float
    requests_per_second: float
    success_rate: float
    memory_usage: Dict[str, float]
    cpu_usage: Dict[str, float]
    request_results: List[RequestResult] = field(default_factory=list)
    errors: List[str] = field(default_factory=list)


class LoadTester:
    """Advanced load testing framework for QuillQuip API"""
    
    def __init__(self, base_url: str = "http://localhost:8000"):
        self.base_url = base_url
        self.session = None
        self.results_queue = queue.Queue()
        self.stop_monitoring = False
        
    async def run_load_test(self, config: LoadTestConfig) -> LoadTestResults:
        """Execute a complete load test scenario"""
        print(f"🚀 Starting load test: {config.name}")
        print(f"   Users: {config.concurrent_users}")
        print(f"   Duration: {config.duration_seconds}s")
        print(f"   Operations: {config.operations}")
        
        # Initialize session
        connector = aiohttp.TCPConnector(limit=config.concurrent_users * 2)
        self.session = aiohttp.ClientSession(connector=connector)
        
        try:
            # Start system monitoring
            monitor_task = asyncio.create_task(self._monitor_system_resources())
            
            # Run the load test
            start_time = datetime.now()
            
            # Create user tasks with ramp-up
            user_tasks = []
            for i in range(config.concurrent_users):
                delay = (config.ramp_up_seconds * i) / config.concurrent_users if config.ramp_up_seconds > 0 else 0
                task = asyncio.create_task(self._simulate_user(config, i, delay))
                user_tasks.append(task)
            
            # Wait for all users to complete
            await asyncio.gather(*user_tasks)
            
            end_time = datetime.now()
            
            # Stop monitoring
            self.stop_monitoring = True
            await monitor_task
            
            # Collect and analyze results
            results = self._analyze_results(config, start_time, end_time)
            
            return results
            
        finally:
            await self.session.close()
    
    async def _simulate_user(self, config: LoadTestConfig, user_id: int, delay: float):
        """Simulate a single user's behavior"""
        if delay > 0:
            await asyncio.sleep(delay)
        
        end_time = time.time() + config.duration_seconds
        request_count = 0
        
        while time.time() < end_time and request_count < config.requests_per_user:
            try:
                # Select random text and operation
                import random
                text = random.choice(config.text_samples)
                operation = random.choice(config.operations)
                
                # Make request
                result = await self._make_request(text, operation, user_id)
                self.results_queue.put(result)
                
                request_count += 1
                
                # Think time between requests
                if config.think_time_seconds > 0:
                    await asyncio.sleep(config.think_time_seconds)
                    
            except Exception as e:
                error_result = RequestResult(
                    timestamp=time.time(),
                    operation="unknown",
                    text_length=0,
                    response_time=0,
                    status_code=0,
                    success=False,
                    error=str(e)
                )
                self.results_queue.put(error_result)
    
    async def _make_request(self, text: str, operation: str, user_id: int) -> RequestResult:
        """Make a single API request and measure performance"""
        start_time = time.time()
        
        try:
            request_data = {
                "text": text,
                "operation": operation,
                "include_metadata": True
            }
            
            async with self.session.post(
                f"{self.base_url}/api/v1/process-text",
                json=request_data,
                timeout=aiohttp.ClientTimeout(total=30)
            ) as response:
                response_time = time.time() - start_time
                response_data = await response.json()
                
                confidence_score = None
                if response.status == 200 and "confidence_score" in response_data:
                    confidence_score = response_data["confidence_score"]
                
                return RequestResult(
                    timestamp=start_time,
                    operation=operation,
                    text_length=len(text),
                    response_time=response_time,
                    status_code=response.status,
                    success=response.status == 200,
                    confidence_score=confidence_score,
                    error=None if response.status == 200 else response_data.get("detail", "Unknown error")
                )
                
        except Exception as e:
            response_time = time.time() - start_time
            return RequestResult(
                timestamp=start_time,
                operation=operation,
                text_length=len(text),
                response_time=response_time,
                status_code=0,
                success=False,
                error=str(e)
            )
    
    async def _monitor_system_resources(self):
        """Monitor system resources during load test"""
        self.memory_readings = []
        self.cpu_readings = []
        
        while not self.stop_monitoring:
            try:
                # Memory usage
                memory = psutil.virtual_memory()
                self.memory_readings.append({
                    "timestamp": time.time(),
                    "used_mb": memory.used / 1024 / 1024,
                    "available_mb": memory.available / 1024 / 1024,
                    "percent": memory.percent
                })
                
                # CPU usage
                cpu_percent = psutil.cpu_percent(interval=None)
                self.cpu_readings.append({
                    "timestamp": time.time(),
                    "percent": cpu_percent
                })
                
                await asyncio.sleep(1)  # Monitor every second
                
            except Exception as e:
                print(f"Monitoring error: {e}")
    
    def _analyze_results(self, config: LoadTestConfig, start_time: datetime, end_time: datetime) -> LoadTestResults:
        """Analyze load test results and generate comprehensive report"""
        
        # Collect all results
        request_results = []
        while not self.results_queue.empty():
            request_results.append(self.results_queue.get())
        
        if not request_results:
            return LoadTestResults(
                config=config,
                start_time=start_time,
                end_time=end_time,
                total_requests=0,
                successful_requests=0,
                failed_requests=0,
                average_response_time=0,
                median_response_time=0,
                p95_response_time=0,
                p99_response_time=0,
                max_response_time=0,
                requests_per_second=0,
                success_rate=0,
                memory_usage={},
                cpu_usage={},
                request_results=request_results
            )
        
        # Calculate statistics
        successful_results = [r for r in request_results if r.success]
        failed_results = [r for r in request_results if not r.success]
        
        response_times = [r.response_time for r in successful_results]
        
        total_duration = (end_time - start_time).total_seconds()
        
        # Response time statistics
        avg_response_time = statistics.mean(response_times) if response_times else 0
        median_response_time = statistics.median(response_times) if response_times else 0
        max_response_time = max(response_times) if response_times else 0
        
        # Percentiles
        p95_response_time = self._calculate_percentile(response_times, 95) if response_times else 0
        p99_response_time = self._calculate_percentile(response_times, 99) if response_times else 0
        
        # Throughput
        requests_per_second = len(request_results) / total_duration if total_duration > 0 else 0
        
        # Success rate
        success_rate = len(successful_results) / len(request_results) if request_results else 0
        
        # System resource analysis
        memory_usage = self._analyze_memory_usage()
        cpu_usage = self._analyze_cpu_usage()
        
        # Collect unique errors
        errors = list(set([r.error for r in failed_results if r.error]))
        
        return LoadTestResults(
            config=config,
            start_time=start_time,
            end_time=end_time,
            total_requests=len(request_results),
            successful_requests=len(successful_results),
            failed_requests=len(failed_results),
            average_response_time=avg_response_time,
            median_response_time=median_response_time,
            p95_response_time=p95_response_time,
            p99_response_time=p99_response_time,
            max_response_time=max_response_time,
            requests_per_second=requests_per_second,
            success_rate=success_rate,
            memory_usage=memory_usage,
            cpu_usage=cpu_usage,
            request_results=request_results,
            errors=errors
        )
    
    def _calculate_percentile(self, values: List[float], percentile: int) -> float:
        """Calculate percentile value"""
        if not values:
            return 0
        sorted_values = sorted(values)
        index = int((percentile / 100) * len(sorted_values))
        return sorted_values[min(index, len(sorted_values) - 1)]
    
    def _analyze_memory_usage(self) -> Dict[str, float]:
        """Analyze memory usage patterns"""
        if not hasattr(self, 'memory_readings') or not self.memory_readings:
            return {}
        
        used_mb_values = [r["used_mb"] for r in self.memory_readings]
        percent_values = [r["percent"] for r in self.memory_readings]
        
        return {
            "average_used_mb": statistics.mean(used_mb_values),
            "peak_used_mb": max(used_mb_values),
            "average_percent": statistics.mean(percent_values),
            "peak_percent": max(percent_values)
        }
    
    def _analyze_cpu_usage(self) -> Dict[str, float]:
        """Analyze CPU usage patterns"""
        if not hasattr(self, 'cpu_readings') or not self.cpu_readings:
            return {}
        
        cpu_values = [r["percent"] for r in self.cpu_readings]
        
        return {
            "average_percent": statistics.mean(cpu_values),
            "peak_percent": max(cpu_values),
            "min_percent": min(cpu_values)
        }
    
    def print_results(self, results: LoadTestResults):
        """Print comprehensive load test results"""
        print(f"\n📊 Load Test Results: {results.config.name}")
        print("=" * 50)
        
        # Basic statistics
        print(f"Duration: {(results.end_time - results.start_time).total_seconds():.1f}s")
        print(f"Total Requests: {results.total_requests}")
        print(f"Successful: {results.successful_requests}")
        print(f"Failed: {results.failed_requests}")
        print(f"Success Rate: {results.success_rate:.2%}")
        print(f"Requests/sec: {results.requests_per_second:.2f}")
        
        # Response time statistics
        print(f"\n⏱️  Response Times:")
        print(f"Average: {results.average_response_time:.3f}s")
        print(f"Median: {results.median_response_time:.3f}s")
        print(f"95th percentile: {results.p95_response_time:.3f}s")
        print(f"99th percentile: {results.p99_response_time:.3f}s")
        print(f"Maximum: {results.max_response_time:.3f}s")
        
        # System resources
        if results.memory_usage:
            print(f"\n💾 Memory Usage:")
            print(f"Average: {results.memory_usage.get('average_percent', 0):.1f}%")
            print(f"Peak: {results.memory_usage.get('peak_percent', 0):.1f}%")
        
        if results.cpu_usage:
            print(f"\n🖥️  CPU Usage:")
            print(f"Average: {results.cpu_usage.get('average_percent', 0):.1f}%")
            print(f"Peak: {results.cpu_usage.get('peak_percent', 0):.1f}%")
        
        # Errors
        if results.errors:
            print(f"\n❌ Errors ({len(results.errors)}):")
            for error in results.errors[:5]:  # Show first 5 errors
                print(f"  - {error}")
            if len(results.errors) > 5:
                print(f"  ... and {len(results.errors) - 5} more")
    
    def save_results(self, results: LoadTestResults, filename: str):
        """Save results to JSON file"""
        results_dict = {
            "config": {
                "name": results.config.name,
                "concurrent_users": results.config.concurrent_users,
                "duration_seconds": results.config.duration_seconds,
                "operations": results.config.operations
            },
            "summary": {
                "start_time": results.start_time.isoformat(),
                "end_time": results.end_time.isoformat(),
                "total_requests": results.total_requests,
                "successful_requests": results.successful_requests,
                "failed_requests": results.failed_requests,
                "success_rate": results.success_rate,
                "requests_per_second": results.requests_per_second,
                "average_response_time": results.average_response_time,
                "median_response_time": results.median_response_time,
                "p95_response_time": results.p95_response_time,
                "p99_response_time": results.p99_response_time,
                "max_response_time": results.max_response_time
            },
            "system_resources": {
                "memory_usage": results.memory_usage,
                "cpu_usage": results.cpu_usage
            },
            "errors": results.errors
        }
        
        with open(filename, 'w') as f:
            json.dump(results_dict, f, indent=2)
        
        print(f"💾 Results saved to {filename}")


# Predefined test scenarios
def get_test_scenarios() -> List[LoadTestConfig]:
    """Get predefined load test scenarios"""
    
    # Sample texts for testing
    sample_texts = [
        "This is a short test.",
        "This is a medium-length text that contains multiple sentences and provides a good baseline for testing various operations.",
        """This is a longer text that spans multiple lines and contains substantial content for comprehensive testing.
        
        It includes various sentence structures, punctuation marks, and vocabulary that should challenge the model's processing capabilities while remaining realistic for typical usage scenarios.""",
        "Please review the attached document and provide feedback by Friday.",
        "The quarterly results exceeded expectations with revenue growth of 15%.",
        "Our new API implementation uses REST principles with comprehensive error handling."
    ]
    
    operations = ["refine", "rephrase", "shorten", "extend"]
    
    return [
        LoadTestConfig(
            name="Baseline Performance",
            concurrent_users=1,
            duration_seconds=60,
            requests_per_user=50,
            think_time_seconds=1.0,
            text_samples=sample_texts,
            operations=operations
        ),
        LoadTestConfig(
            name="Light Load",
            concurrent_users=3,
            duration_seconds=120,
            requests_per_user=40,
            think_time_seconds=2.0,
            text_samples=sample_texts,
            operations=operations,
            ramp_up_seconds=10
        ),
        LoadTestConfig(
            name="Normal Load",
            concurrent_users=5,
            duration_seconds=180,
            requests_per_user=30,
            think_time_seconds=3.0,
            text_samples=sample_texts,
            operations=operations,
            ramp_up_seconds=15
        ),
        LoadTestConfig(
            name="Heavy Load",
            concurrent_users=10,
            duration_seconds=240,
            requests_per_user=25,
            think_time_seconds=2.0,
            text_samples=sample_texts,
            operations=operations,
            ramp_up_seconds=30
        ),
        LoadTestConfig(
            name="Burst Load",
            concurrent_users=15,
            duration_seconds=60,
            requests_per_user=10,
            think_time_seconds=0.5,
            text_samples=sample_texts[:3],  # Use shorter texts for burst
            operations=["refine", "rephrase"],  # Faster operations
            ramp_up_seconds=5
        )
    ]


# Main execution
async def main():
    """Run comprehensive load testing suite"""
    load_tester = LoadTester()
    scenarios = get_test_scenarios()
    
    print("🚀 QuillQuip Load Testing Suite")
    print("=" * 40)
    
    # Check if server is available
    try:
        async with aiohttp.ClientSession() as session:
            async with session.get("http://localhost:8000/health") as response:
                if response.status != 200:
                    print("❌ QuillQuip server not available")
                    return
                print("✅ QuillQuip server is available")
    except Exception as e:
        print(f"❌ Cannot connect to QuillQuip server: {e}")
        return
    
    # Run each scenario
    all_results = []
    for scenario in scenarios:
        try:
            results = await load_tester.run_load_test(scenario)
            load_tester.print_results(results)
            
            # Save individual results
            filename = f"load_test_{scenario.name.lower().replace(' ', '_')}_{datetime.now().strftime('%Y%m%d_%H%M%S')}.json"
            load_tester.save_results(results, filename)
            
            all_results.append(results)
            
            # Brief pause between scenarios
            await asyncio.sleep(5)
            
        except Exception as e:
            print(f"❌ Error running scenario {scenario.name}: {e}")
    
    # Summary report
    if all_results:
        print("\n📈 Load Testing Summary")
        print("=" * 30)
        
        for results in all_results:
            print(f"{results.config.name}:")
            print(f"  Success Rate: {results.success_rate:.2%}")
            print(f"  Avg Response: {results.average_response_time:.3f}s")
            print(f"  Throughput: {results.requests_per_second:.2f} req/s")


if __name__ == "__main__":
    asyncio.run(main())

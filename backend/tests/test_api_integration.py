"""
QuillQuip API Integration Testing Suite
Comprehensive tests for all API endpoints, error handling, and integration flows
"""

import pytest
import asyncio
import json
import time
from typing import Dict, Any, List
from httpx import AsyncClient
from fastapi import status
from unittest.mock import Mock, patch

from main import app
from models.text_processor import TextProcessor, ProcessingResult, TextType
from config.settings import settings


class APIIntegrationTests:
    """Comprehensive API integration testing suite"""
    
    @pytest.fixture
    async def client(self):
        """Create test client for API testing"""
        async with AsyncClient(app=app, base_url="http://test") as ac:
            yield ac
    
    @pytest.fixture
    async def mock_text_processor(self):
        """Mock text processor for controlled testing"""
        processor = Mock(spec=TextProcessor)
        processor.is_initialized = True
        processor.is_warming_up = False
        
        # Mock successful processing
        async def mock_process_text(text: str, operation: str):
            await asyncio.sleep(0.1)  # Simulate processing time
            return ProcessingResult(
                original_text=text,
                processed_text=f"[{operation.upper()}] {text}",
                operation=operation,
                processing_time=0.1,
                confidence_score=0.9,
                text_type=TextType.UNKNOWN,
                metadata={"mock": True},
                success=True
            )
        
        processor.process_text = mock_process_text
        
        # Mock batch processing
        async def mock_batch_process(texts: List[str], operation: str):
            results = []
            for i, text in enumerate(texts):
                result = await mock_process_text(text, operation)
                result.metadata["batch_index"] = i
                results.append(result)
            return results
        
        processor.batch_process = mock_batch_process
        
        # Mock analysis
        async def mock_analyze_text(text: str):
            return {
                "character_count": len(text),
                "word_count": len(text.split()),
                "sentence_count": 1,
                "paragraph_count": 1,
                "detected_type": "unknown",
                "readability_score": 0.7,
                "complexity_score": 0.5
            }
        
        processor.analyze_text = mock_analyze_text
        
        # Mock preview
        async def mock_preview_operation(text: str, operation: str):
            return {
                "text_analysis": await mock_analyze_text(text),
                "detected_type": "unknown",
                "operation_info": {
                    "expected_length_change": "0-10%",
                    "focus": "Test operation",
                    "confidence": 0.8
                },
                "processing_estimate": "2-3 seconds",
                "recommendations": ["This is a test recommendation"]
            }
        
        processor.preview_operation = mock_preview_operation
        
        # Mock health check
        async def mock_health_check():
            return {
                "model_loaded": True,
                "model_name": "test-model",
                "device": "cpu",
                "warming_up": False,
                "active_requests": 0,
                "max_concurrent": 5
            }
        
        processor.health_check = mock_health_check
        
        return processor
    
    @pytest.fixture
    async def setup_app_state(self, mock_text_processor):
        """Setup app state with mock processor"""
        app.state.text_processor = mock_text_processor
        app.state.performance_monitor = Mock()
        app.state.performance_monitor.get_stats.return_value = {"total_requests": 0}
        app.state.start_time = time.time()
        
        yield
        
        # Cleanup
        app.state.text_processor = None
        app.state.performance_monitor = None
    
    # Core API Endpoint Tests
    
    @pytest.mark.asyncio
    async def test_root_endpoint(self, client: AsyncClient):
        """Test root API endpoint"""
        response = await client.get("/")
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert data["name"] == "QuillQuip API"
        assert data["version"] == "1.0.0"
        assert "endpoints" in data
        assert "process_text" in data["endpoints"]
    
    @pytest.mark.asyncio
    async def test_health_endpoint(self, client: AsyncClient, setup_app_state):
        """Test health check endpoint"""
        response = await client.get("/health")
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert data["status"] == "healthy"
        assert "timestamp" in data
        assert "model_loaded" in data
        assert "version" in data
    
    @pytest.mark.asyncio
    async def test_ping_endpoint(self, client: AsyncClient):
        """Test simple ping endpoint"""
        response = await client.get("/ping")
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert data["ping"] == "pong"
        assert "timestamp" in data
    
    @pytest.mark.asyncio
    async def test_process_text_endpoint(self, client: AsyncClient, setup_app_state):
        """Test main text processing endpoint"""
        request_data = {
            "text": "This is a test sentence.",
            "operation": "refine",
            "include_metadata": True
        }
        
        response = await client.post("/api/v1/process-text", json=request_data)
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert data["original_text"] == request_data["text"]
        assert data["processed_text"].startswith("[REFINE]")
        assert data["operation"] == "refine"
        assert data["success"] is True
        assert "processing_time" in data
        assert "confidence_score" in data
        assert "metadata" in data
    
    @pytest.mark.asyncio
    async def test_batch_process_endpoint(self, client: AsyncClient, setup_app_state):
        """Test batch processing endpoint"""
        request_data = {
            "texts": [
                "First test sentence.",
                "Second test sentence.",
                "Third test sentence."
            ],
            "operation": "rephrase",
            "include_metadata": False
        }
        
        response = await client.post("/api/v1/batch-process", json=request_data)
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert len(data["results"]) == 3
        assert data["summary"]["total_texts"] == 3
        assert data["summary"]["successful"] == 3
        assert data["summary"]["failed"] == 0
        assert data["summary"]["success_rate"] == 1.0
        assert "total_processing_time" in data
    
    @pytest.mark.asyncio
    async def test_analyze_text_endpoint(self, client: AsyncClient, setup_app_state):
        """Test text analysis endpoint"""
        request_data = {
            "text": "This is a comprehensive test sentence for analysis."
        }
        
        response = await client.post("/api/v1/analyze-text", json=request_data)
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert "analysis" in data
        assert "recommendations" in data
        assert "processing_time" in data
        
        analysis = data["analysis"]
        assert "character_count" in analysis
        assert "word_count" in analysis
        assert "readability_score" in analysis
    
    @pytest.mark.asyncio
    async def test_preview_operation_endpoint(self, client: AsyncClient, setup_app_state):
        """Test operation preview endpoint"""
        request_data = {
            "text": "This text needs improvement.",
            "operation": "shorten"
        }
        
        response = await client.post("/api/v1/preview-operation", json=request_data)
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert "preview" in data
        assert "processing_time" in data
        
        preview = data["preview"]
        assert "text_analysis" in preview
        assert "operation_info" in preview
        assert "recommendations" in preview
    
    @pytest.mark.asyncio
    async def test_operations_endpoint(self, client: AsyncClient, setup_app_state):
        """Test available operations endpoint"""
        response = await client.get("/api/v1/operations")
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert "operations" in data
        assert "total_count" in data
        assert "features" in data
        
        operations = data["operations"]
        assert len(operations) == 4  # refine, rephrase, shorten, extend
        
        for op in operations:
            assert "id" in op
            assert "name" in op
            assert "description" in op
    
    @pytest.mark.asyncio
    async def test_model_status_endpoint(self, client: AsyncClient, setup_app_state):
        """Test model status endpoint"""
        response = await client.get("/api/v1/model-status")
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert "model_loaded" in data
        assert "status" in data
        assert "timestamp" in data
        assert "system_memory" in data
    
    @pytest.mark.asyncio
    async def test_performance_endpoint(self, client: AsyncClient, setup_app_state):
        """Test performance metrics endpoint"""
        response = await client.get("/api/v1/performance")
        
        assert response.status_code == status.HTTP_200_OK
        data = response.json()
        
        assert "performance_monitoring" in data
        assert "system_metrics" in data
        assert "timestamp" in data
        assert "uptime_seconds" in data
    
    # Error Handling Tests
    
    @pytest.mark.asyncio
    async def test_invalid_text_processing(self, client: AsyncClient, setup_app_state):
        """Test error handling for invalid text input"""
        test_cases = [
            {"text": "", "operation": "refine"},  # Empty text
            {"text": "Valid text", "operation": "invalid_op"},  # Invalid operation
            {"text": "x" * (settings.MAX_TEXT_LENGTH + 100), "operation": "refine"},  # Text too long
        ]
        
        for request_data in test_cases:
            response = await client.post("/api/v1/process-text", json=request_data)
            assert response.status_code in [status.HTTP_400_BAD_REQUEST, status.HTTP_422_UNPROCESSABLE_ENTITY]
    
    @pytest.mark.asyncio
    async def test_missing_text_processor(self, client: AsyncClient):
        """Test behavior when text processor is not available"""
        # Ensure no text processor is set
        app.state.text_processor = None
        
        request_data = {
            "text": "Test text",
            "operation": "refine"
        }
        
        response = await client.post("/api/v1/process-text", json=request_data)
        assert response.status_code == status.HTTP_503_SERVICE_UNAVAILABLE
    
    @pytest.mark.asyncio
    async def test_uninitialized_text_processor(self, client: AsyncClient, mock_text_processor):
        """Test behavior when text processor is not initialized"""
        mock_text_processor.is_initialized = False
        app.state.text_processor = mock_text_processor
        
        request_data = {
            "text": "Test text",
            "operation": "refine"
        }
        
        response = await client.post("/api/v1/process-text", json=request_data)
        assert response.status_code == status.HTTP_503_SERVICE_UNAVAILABLE
    
    @pytest.mark.asyncio
    async def test_batch_processing_errors(self, client: AsyncClient, setup_app_state):
        """Test batch processing with various error conditions"""
        # Empty batch
        response = await client.post("/api/v1/batch-process", json={
            "texts": [],
            "operation": "refine"
        })
        assert response.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        
        # Too many texts
        large_batch = {
            "texts": ["test"] * (settings.MAX_BATCH_SIZE + 1),
            "operation": "refine"
        }
        response = await client.post("/api/v1/batch-process", json=large_batch)
        assert response.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
    
    # Performance and Load Tests
    
    @pytest.mark.asyncio
    async def test_concurrent_api_requests(self, client: AsyncClient, setup_app_state):
        """Test API performance under concurrent load"""
        request_data = {
            "text": "This is a test sentence for concurrent processing.",
            "operation": "refine"
        }
        
        # Create multiple concurrent requests
        async def make_request():
            response = await client.post("/api/v1/process-text", json=request_data)
            return response.status_code, response.json()
        
        # Run 10 concurrent requests
        tasks = [make_request() for _ in range(10)]
        results = await asyncio.gather(*tasks)
        
        # Verify all requests succeeded
        for status_code, data in results:
            assert status_code == status.HTTP_200_OK
            assert data["success"] is True
    
    @pytest.mark.asyncio
    async def test_api_response_times(self, client: AsyncClient, setup_app_state):
        """Test API response time requirements"""
        endpoints_to_test = [
            ("/", "GET", None),
            ("/health", "GET", None),
            ("/ping", "GET", None),
            ("/api/v1/operations", "GET", None),
            ("/api/v1/model-status", "GET", None),
            ("/api/v1/process-text", "POST", {"text": "Test", "operation": "refine"}),
        ]
        
        for endpoint, method, data in endpoints_to_test:
            start_time = time.time()
            
            if method == "GET":
                response = await client.get(endpoint)
            else:
                response = await client.post(endpoint, json=data)
            
            response_time = time.time() - start_time
            
            print(f"{method} {endpoint}: {response_time:.3f}s")
            
            # Assert reasonable response times
            if endpoint == "/api/v1/process-text":
                assert response_time < 5.0, f"Text processing too slow: {response_time:.3f}s"
            else:
                assert response_time < 2.0, f"API endpoint too slow: {response_time:.3f}s"
    
    # Integration Flow Tests
    
    @pytest.mark.asyncio
    async def test_complete_workflow(self, client: AsyncClient, setup_app_state):
        """Test complete workflow from analysis to processing"""
        text = "This is a comprehensive test of the complete QuillQuip workflow."
        
        # 1. Check model status
        status_response = await client.get("/api/v1/model-status")
        assert status_response.status_code == status.HTTP_200_OK
        assert status_response.json()["model_loaded"] is True
        
        # 2. Analyze text
        analysis_response = await client.post("/api/v1/analyze-text", json={"text": text})
        assert analysis_response.status_code == status.HTTP_200_OK
        analysis_data = analysis_response.json()
        
        # 3. Preview operation
        preview_response = await client.post("/api/v1/preview-operation", json={
            "text": text,
            "operation": "refine"
        })
        assert preview_response.status_code == status.HTTP_200_OK
        
        # 4. Process text
        process_response = await client.post("/api/v1/process-text", json={
            "text": text,
            "operation": "refine",
            "include_metadata": True
        })
        assert process_response.status_code == status.HTTP_200_OK
        process_data = process_response.json()
        
        # Verify complete flow
        assert process_data["success"] is True
        assert process_data["original_text"] == text
        assert process_data["processed_text"] != text
    
    @pytest.mark.asyncio 
    async def test_api_documentation(self, client: AsyncClient):
        """Test API documentation endpoints"""
        if settings.DEBUG:
            # Test OpenAPI docs
            docs_response = await client.get("/docs")
            assert docs_response.status_code == status.HTTP_200_OK
            
            # Test ReDoc
            redoc_response = await client.get("/redoc")
            assert redoc_response.status_code == status.HTTP_200_OK
            
            # Test OpenAPI JSON
            openapi_response = await client.get("/openapi.json")
            assert openapi_response.status_code == status.HTTP_200_OK
            
            openapi_data = openapi_response.json()
            assert "info" in openapi_data
            assert "paths" in openapi_data
    
    # Debug Endpoint Tests (only in debug mode)
    
    @pytest.mark.asyncio
    async def test_debug_endpoints(self, client: AsyncClient, setup_app_state):
        """Test debug endpoints when in debug mode"""
        if settings.DEBUG:
            # Test cache clearing
            cache_response = await client.post("/api/v1/debug/clear-cache")
            assert cache_response.status_code == status.HTTP_200_OK
            
            # Test memory cleanup
            memory_response = await client.post("/api/v1/debug/memory-cleanup")
            assert memory_response.status_code == status.HTTP_200_OK
            
            # Test system info
            system_response = await client.get("/api/v1/debug/system-info")
            assert system_response.status_code == status.HTTP_200_OK
    
    # Authentication and Security Tests
    
    @pytest.mark.asyncio
    async def test_cors_headers(self, client: AsyncClient):
        """Test CORS configuration"""
        response = await client.options("/api/v1/process-text")
        
        # Should allow CORS for development
        assert "access-control-allow-origin" in response.headers or response.status_code == status.HTTP_405_METHOD_NOT_ALLOWED
    
    @pytest.mark.asyncio
    async def test_security_headers(self, client: AsyncClient):
        """Test security-related headers"""
        response = await client.get("/")
        
        # Verify process time header is added
        if "x-process-time" in response.headers:
            process_time = float(response.headers["x-process-time"])
            assert process_time >= 0


# Test utilities
def create_test_database():
    """Create test database for integration tests"""
    # For future database integration
    pass


def cleanup_test_data():
    """Clean up test data after tests"""
    # For future cleanup needs
    pass


# Pytest configuration
@pytest.fixture(scope="session", autouse=True)
def setup_test_environment():
    """Setup test environment"""
    # Configure test settings
    import os
    os.environ["TESTING"] = "1"
    
    yield
    
    # Cleanup after all tests
    cleanup_test_data()


if __name__ == "__main__":
    import sys
    import os
    
    # Add backend to path
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    
    # Run API tests
    pytest.main([
        __file__,
        "-v",
        "--tb=short"
    ])

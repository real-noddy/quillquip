//
//  APIClient.swift
//  QuillQuip
//
//  Enhanced Phase 3 API client with retry logic, batch processing, and advanced features

import Foundation
import Network
import Combine

class APIClient: ObservableObject {
    static let shared = APIClient()
    
    @Published var isConnected = false
    @Published var lastError: String?
    @Published var isProcessing = false
    @Published var connectionLatency: TimeInterval?
    
    private let baseURL = "http://127.0.0.1:8000"
    private let session: URLSession
    private var networkMonitor: NWPathMonitor?
    private var requestCache: [String: CachedResponse] = [:]
    private let cacheLock = NSLock()
    private let cacheTimeout: TimeInterval = 300 // 5 minutes
    
    // Retry configuration
    private let maxRetryAttempts = 3
    private let baseRetryDelay: TimeInterval = 1.0
    private let maxRetryDelay: TimeInterval = 10.0
    
    enum TextOperation: String, CaseIterable, Codable {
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
        
        var description: String {
            switch self {
            case .refine: return "Improve grammar, clarity, and style"
            case .rephrase: return "Rewrite with different words and structure"
            case .shorten: return "Make text more concise and focused"
            case .extend: return "Add details, examples, and explanations"
            }
        }
        
        var bestFor: String {
            switch self {
            case .refine: return "Professional documents, emails, reports"
            case .rephrase: return "Avoiding repetition, creative writing"
            case .shorten: return "Long paragraphs, verbose content"
            case .extend: return "Brief notes, incomplete thoughts"
            }
        }
        
        var estimatedTime: String {
            switch self {
            case .refine: return "2-3 seconds"
            case .rephrase: return "3-4 seconds"
            case .shorten: return "2-3 seconds"
            case .extend: return "3-5 seconds"
            }
        }
        
        var systemImage: String {
            switch self {
            case .refine: return "wand.and.rays"
            case .rephrase: return "arrow.triangle.2.circlepath"
            case .shorten: return "arrow.down.right.and.arrow.up.left"
            case .extend: return "arrow.up.left.and.arrow.down.right"
            }
        }
    }
    
    // MARK: - Request/Response Models
    
    struct ProcessTextRequest: Codable {
        let text: String
        let operation: String
        let includeMetadata: Bool
        
        enum CodingKeys: String, CodingKey {
            case text, operation
            case includeMetadata = "include_metadata"
        }
    }
    
    struct ProcessTextResponse: Codable {
        let originalText: String
        let processedText: String
        let operation: String
        let processingTime: Double
        let success: Bool
        let confidenceScore: Double?
        let detectedTextType: String?
        let metadata: [String: AnyCodable]?
        
        enum CodingKeys: String, CodingKey {
            case originalText = "original_text"
            case processedText = "processed_text"
            case operation
            case processingTime = "processing_time"
            case success
            case confidenceScore = "confidence_score"
            case detectedTextType = "detected_text_type"
            case metadata
        }
    }
    
    struct BatchProcessRequest: Codable {
        let texts: [String]
        let operation: String
        let includeMetadata: Bool
        
        enum CodingKeys: String, CodingKey {
            case texts, operation
            case includeMetadata = "include_metadata"
        }
    }
    
    struct BatchProcessResponse: Codable {
        let results: [ProcessTextResponse]
        let errors: [BatchError]
        let summary: BatchSummary
        let totalProcessingTime: Double
        
        enum CodingKeys: String, CodingKey {
            case results, errors, summary
            case totalProcessingTime = "total_processing_time"
        }
    }
    
    struct BatchError: Codable {
        let index: Int
        let error: String
        let originalText: String
        
        enum CodingKeys: String, CodingKey {
            case index, error
            case originalText = "original_text"
        }
    }
    
    struct BatchSummary: Codable {
        let totalTexts: Int
        let successful: Int
        let failed: Int
        let successRate: Double
        let operation: String
        let avgProcessingTime: Double
        
        enum CodingKeys: String, CodingKey {
            case totalTexts = "total_texts"
            case successful, failed
            case successRate = "success_rate"
            case operation
            case avgProcessingTime = "avg_processing_time"
        }
    }
    
    struct TextAnalysisRequest: Codable {
        let text: String
    }
    
    struct TextAnalysisResponse: Codable {
        let analysis: TextAnalysis
        let recommendations: [String]
        let processingTime: Double
        
        enum CodingKeys: String, CodingKey {
            case analysis, recommendations
            case processingTime = "processing_time"
        }
    }
    
    struct TextAnalysis: Codable {
        let characterCount: Int
        let wordCount: Int
        let sentenceCount: Int
        let paragraphCount: Int
        let detectedType: String
        let readabilityScore: Double
        let complexityScore: Double
        
        enum CodingKeys: String, CodingKey {
            case characterCount = "character_count"
            case wordCount = "word_count"
            case sentenceCount = "sentence_count"
            case paragraphCount = "paragraph_count"
            case detectedType = "detected_type"
            case readabilityScore = "readability_score"
            case complexityScore = "complexity_score"
        }
    }
    
    struct OperationPreviewRequest: Codable {
        let text: String
        let operation: String
    }
    
    struct OperationPreviewResponse: Codable {
        let preview: OperationPreview
        let processingTime: Double
        
        enum CodingKeys: String, CodingKey {
            case preview
            case processingTime = "processing_time"
        }
    }
    
    struct OperationPreview: Codable {
        let textAnalysis: TextAnalysis
        let detectedType: String
        let operationInfo: OperationInfo
        let processingEstimate: String
        let recommendations: [String]
        
        enum CodingKeys: String, CodingKey {
            case textAnalysis = "text_analysis"
            case detectedType = "detected_type"
            case operationInfo = "operation_info"
            case processingEstimate = "processing_estimate"
            case recommendations
        }
    }
    
    struct OperationInfo: Codable {
        let expectedLengthChange: String
        let focus: String
        let confidence: Double
        
        enum CodingKeys: String, CodingKey {
            case expectedLengthChange = "expected_length_change"
            case focus, confidence
        }
    }
    
    struct HealthResponse: Codable {
        let status: String
        let modelLoaded: Bool?
        let timestamp: Double?
        let version: String?
        let systemMemory: [String: AnyCodable]?
        let features: [String: Bool]?
        
        enum CodingKeys: String, CodingKey {
            case status
            case modelLoaded = "model_loaded"
            case timestamp, version
            case systemMemory = "system_memory"
            case features
        }
    }
    
    struct OperationsResponse: Codable {
        let operations: [EnhancedOperationInfo]
        let totalCount: Int
        let features: [String: Bool]
        
        enum CodingKeys: String, CodingKey {
            case operations
            case totalCount = "total_count"
            case features
        }
    }
    
    struct EnhancedOperationInfo: Codable {
        let id: String
        let name: String
        let description: String
        let bestFor: String
        let estimatedTime: String
        
        enum CodingKeys: String, CodingKey {
            case id, name, description
            case bestFor = "best_for"
            case estimatedTime = "estimated_time"
        }
    }
    
    struct BackendPerformanceMetrics: Codable {
        let performanceMonitoring: [String: AnyCodable]?
        let systemMetrics: [String: AnyCodable]?
        let processorMetrics: [String: AnyCodable]?
        let timestamp: Double
        let uptimeSeconds: Double
        
        enum CodingKeys: String, CodingKey {
            case performanceMonitoring = "performance_monitoring"
            case systemMetrics = "system_metrics"
            case processorMetrics = "processor_metrics"
            case timestamp
            case uptimeSeconds = "uptime_seconds"
        }
    }
    
    struct ErrorResponse: Codable {
        let detail: String
        let errorCode: String?
        let success: Bool?
        let timestamp: Double?
        
        enum CodingKeys: String, CodingKey {
            case detail
            case errorCode = "error_code"
            case success, timestamp
        }
    }
    
    // MARK: - Caching
    
    struct CachedResponse {
        let data: Data
        let timestamp: Date
    }
    
    // MARK: - Initialization
    
    init() {
        // Configure URLSession with enhanced timeouts
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 120
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
        
        setupNetworkMonitoring()
    }
    
    deinit {
        networkMonitor?.cancel()
    }
    
    // MARK: - Network Monitoring
    
    private func setupNetworkMonitoring() {
        networkMonitor = NWPathMonitor()
        networkMonitor?.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                if path.status == .satisfied {
                    Task {
                        await self?.checkHealth()
                    }
                } else {
                    self?.isConnected = false
                }
            }
        }
        
        let queue = DispatchQueue(label: "NetworkMonitor")
        networkMonitor?.start(queue: queue)
    }
    
    // MARK: - Core Processing Methods
    
    func processText(_ text: String, operation: TextOperation, includeMetadata: Bool = false) async throws -> ProcessTextResponse {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw APIError.invalidInput("Text cannot be empty")
        }
        
        guard text.count <= 5000 else {
            throw APIError.invalidInput("Text exceeds maximum length of 5000 characters")
        }
        
        DispatchQueue.main.async {
            self.isProcessing = true
        }
        
        defer {
            DispatchQueue.main.async {
                self.isProcessing = false
            }
        }
        
        let url = URL(string: "\(baseURL)/api/v1/process-text")!
        let request = ProcessTextRequest(
            text: text, 
            operation: operation.rawValue,
            includeMetadata: includeMetadata
        )
        
        do {
            let response: ProcessTextResponse = try await performRequestWithRetry(
                url: url, 
                method: "POST", 
                body: request
            )
            
            DispatchQueue.main.async {
                self.isConnected = true
                self.lastError = nil
            }
            
            return response
            
        } catch {
            DispatchQueue.main.async {
                self.isConnected = false
                self.lastError = error.localizedDescription
            }
            throw error
        }
    }
    
    func batchProcessTexts(_ texts: [String], operation: TextOperation, includeMetadata: Bool = false) async throws -> BatchProcessResponse {
        guard !texts.isEmpty else {
            throw APIError.invalidInput("No texts provided")
        }
        
        guard texts.count <= 10 else {
            throw APIError.invalidInput("Too many texts (maximum 10)")
        }
        
        for text in texts {
            guard text.count <= 5000 else {
                throw APIError.invalidInput("One or more texts exceed maximum length")
            }
        }
        
        DispatchQueue.main.async {
            self.isProcessing = true
        }
        
        defer {
            DispatchQueue.main.async {
                self.isProcessing = false
            }
        }
        
        let url = URL(string: "\(baseURL)/api/v1/batch-process")!
        let request = BatchProcessRequest(
            texts: texts,
            operation: operation.rawValue,
            includeMetadata: includeMetadata
        )
        
        do {
            let response: BatchProcessResponse = try await performRequestWithRetry(
                url: url,
                method: "POST",
                body: request
            )
            
            DispatchQueue.main.async {
                self.isConnected = true
                self.lastError = nil
            }
            
            return response
            
        } catch {
            DispatchQueue.main.async {
                self.isConnected = false
                self.lastError = error.localizedDescription
            }
            throw error
        }
    }
    
    // MARK: - Text Analysis Methods
    
    func analyzeText(_ text: String) async throws -> TextAnalysisResponse {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw APIError.invalidInput("Text cannot be empty")
        }
        
        let url = URL(string: "\(baseURL)/api/v1/analyze-text")!
        let request = TextAnalysisRequest(text: text)
        
        let response: TextAnalysisResponse = try await performRequestWithRetry(
            url: url,
            method: "POST",
            body: request
        )
        
        return response
    }
    
    func previewOperation(_ text: String, operation: TextOperation) async throws -> OperationPreviewResponse {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw APIError.invalidInput("Text cannot be empty")
        }
        
        let url = URL(string: "\(baseURL)/api/v1/preview-operation")!
        let request = OperationPreviewRequest(text: text, operation: operation.rawValue)
        
        let response: OperationPreviewResponse = try await performRequestWithRetry(
            url: url,
            method: "POST",
            body: request
        )
        
        return response
    }
    
    // MARK: - Information Methods
    
    @discardableResult
    func checkHealth() async -> Bool {
        let url = URL(string: "\(baseURL)/health")!
        
        do {
            let startTime = Date()
            // Bypass response cache — health must always be live, and concurrent
            // cache writes during launch were crashing the app.
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 5
            request.cachePolicy = .reloadIgnoringLocalCacheData
            
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw APIError.serverError("Health check failed")
            }
            
            let decoded = try JSONDecoder().decode(HealthResponse.self, from: data)
            let latency = Date().timeIntervalSince(startTime)
            let healthy = decoded.status == "healthy"
            
            await MainActor.run {
                self.isConnected = healthy
                self.connectionLatency = latency
                self.lastError = healthy ? nil : "Backend reported unhealthy"
            }
            
            return healthy
            
        } catch {
            await MainActor.run {
                self.isConnected = false
                self.lastError = error.localizedDescription
                self.connectionLatency = nil
            }
            
            print("Health check failed: \(error)")
            return false
        }
    }
    
    func getAvailableOperations() async throws -> OperationsResponse {
        let url = URL(string: "\(baseURL)/api/v1/operations")!
        return try await performRequestWithRetry(url: url, method: "GET", body: nil as EmptyBody?)
    }
    
    func getModelStatus() async throws -> [String: Any] {
        let url = URL(string: "\(baseURL)/api/v1/model-status")!
        
        let (data, _) = try await session.data(from: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        
        return json
    }
    
    func getPerformanceMetrics() async throws -> BackendPerformanceMetrics {
        let url = URL(string: "\(baseURL)/api/v1/performance")!
        return try await performRequestWithRetry(url: url, method: "GET", body: nil as EmptyBody?)
    }
    
    // MARK: - Cache Management
    
    func getCacheInfo() async throws -> [String: Any] {
        let url = URL(string: "\(baseURL)/api/v1/cache-info")!
        
        let (data, _) = try await session.data(from: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        
        return json
    }
    
    func clearCache() async throws -> [String: Any] {
        let url = URL(string: "\(baseURL)/api/v1/debug/clear-cache")!
        
        let (data, _) = try await performPostRequest(url: url, body: nil as String?)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        
        return json
    }
    
    // MARK: - Request Handling with Retry Logic
    
    private struct EmptyBody: Codable {}
    
    private func performRequestWithRetry<T: Codable, U: Codable>(
        url: URL,
        method: String,
        body: T? = nil
    ) async throws -> U {
        
        var lastError: Error?
        
        for attempt in 0..<maxRetryAttempts {
            do {
                return try await performRequest(url: url, method: method, body: body)
            } catch {
                lastError = error
                
                // Don't retry certain errors
                if case APIError.invalidInput = error {
                    throw error
                }
                if case APIError.serverError(let message) = error,
                   message.contains("400") || message.contains("404") {
                    throw error
                }
                
                // Calculate retry delay with exponential backoff
                if attempt < maxRetryAttempts - 1 {
                    let delay = min(baseRetryDelay * pow(2.0, Double(attempt)), maxRetryDelay)
                    print("Request failed (attempt \(attempt + 1)/\(maxRetryAttempts)), retrying in \(delay)s: \(error)")
                    
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
        }
        
        throw lastError ?? APIError.networkError("Max retry attempts exceeded")
    }
    
    private func performRequest<T: Codable, U: Codable>(
        url: URL,
        method: String,
        body: T? = nil
    ) async throws -> U {
        
        // Check cache for GET requests
        if method == "GET", let cached = getCachedResponse(for: url) {
            let decoder = JSONDecoder()
            return try decoder.decode(U.self, from: cached)
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = method
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("QuillQuip/1.0", forHTTPHeaderField: "User-Agent")
        
        // Add body if provided
        if let body = body {
            do {
                let encoder = JSONEncoder()
                encoder.keyEncodingStrategy = .convertToSnakeCase
                urlRequest.httpBody = try encoder.encode(body)
            } catch {
                throw APIError.encodingError("Failed to encode request body")
            }
        }
        
        // Perform request
        let (data, response) = try await session.data(for: urlRequest)
        
        // Check HTTP status
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.networkError("Invalid response type")
        }
        
        guard 200...299 ~= httpResponse.statusCode else {
            // Try to decode error response
            if let errorResponse = try? JSONDecoder().decode(ErrorResponse.self, from: data) {
                throw APIError.serverError(errorResponse.detail)
            } else {
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
        }
        
        // Cache successful GET responses
        if method == "GET" {
            setCachedResponse(data, for: url)
        }
        
        // Decode successful response
        do {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode(U.self, from: data)
        } catch {
            throw APIError.decodingError("Failed to decode response: \(error.localizedDescription)")
        }
    }
    
    private func performPostRequest<T: Codable>(
        url: URL,
        body: T?
    ) async throws -> (Data, URLResponse) {
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("QuillQuip/1.0", forHTTPHeaderField: "User-Agent")
        
        if let body = body {
            urlRequest.httpBody = try JSONEncoder().encode(body)
        }
        
        return try await session.data(for: urlRequest)
    }
    
    // MARK: - Caching
    
    private func getCachedResponse(for url: URL) -> Data? {
        // Never cache health/status endpoints
        if url.path.contains("health") || url.path.contains("ping") {
            return nil
        }
        
        let key = url.absoluteString
        cacheLock.lock()
        defer { cacheLock.unlock() }
        
        guard let cached = requestCache[key] else { return nil }
        
        if Date().timeIntervalSince(cached.timestamp) > cacheTimeout {
            requestCache.removeValue(forKey: key)
            return nil
        }
        
        return cached.data
    }
    
    private func setCachedResponse(_ data: Data, for url: URL) {
        if url.path.contains("health") || url.path.contains("ping") {
            return
        }
        
        let key = url.absoluteString
        cacheLock.lock()
        defer { cacheLock.unlock() }
        
        requestCache[key] = CachedResponse(data: data, timestamp: Date())
        
        if requestCache.count > 50 {
            let sortedEntries = requestCache.sorted { $0.value.timestamp < $1.value.timestamp }
            for (oldKey, _) in sortedEntries.prefix(10) {
                requestCache.removeValue(forKey: oldKey)
            }
        }
    }
    
    // MARK: - Utility Methods
    
    func testConnection() async -> (success: Bool, latency: TimeInterval?, error: String?) {
        let startTime = Date()
        
        do {
            let success = await checkHealth()
            let latency = Date().timeIntervalSince(startTime)
            return (success: success, latency: latency, error: nil)
            
        } catch {
            let latency = Date().timeIntervalSince(startTime)
            return (success: false, latency: latency, error: error.localizedDescription)
        }
    }
    
    func getConnectionInfo() -> [String: Any] {
        return [
            "baseURL": baseURL,
            "isConnected": isConnected,
            "isProcessing": isProcessing,
            "lastError": lastError ?? "None",
            "connectionLatency": connectionLatency ?? 0,
            "cacheSize": requestCache.count
        ]
    }
    
    func clearLocalCache() {
        cacheLock.lock()
        requestCache.removeAll()
        cacheLock.unlock()
    }
}

// MARK: - Support Types

struct AnyCodable: Codable {
    let value: Any
    
    init<T>(_ value: T?) {
        self.value = value ?? ()
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        
        if container.decodeNil() {
            value = ()
        } else if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map { $0.value }
        } else if let dictionary = try? container.decode([String: AnyCodable].self) {
            value = dictionary.mapValues { $0.value }
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Cannot decode AnyCodable"
            )
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        
        switch value {
        case is Void:
            try container.encodeNil()
        case let bool as Bool:
            try container.encode(bool)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let string as String:
            try container.encode(string)
        case let array as [Any]:
            try container.encode(array.map { AnyCodable($0) })
        case let dictionary as [String: Any]:
            try container.encode(dictionary.mapValues { AnyCodable($0) })
        default:
            throw EncodingError.invalidValue(
                value,
                EncodingError.Context(codingPath: container.codingPath, debugDescription: "Cannot encode AnyCodable")
            )
        }
    }
}

// MARK: - Error Types

enum APIError: LocalizedError {
    case invalidInput(String)
    case networkError(String)
    case serverError(String)
    case encodingError(String)
    case decodingError(String)
    case timeoutError
    case retryExhausted
    
    var errorDescription: String? {
        switch self {
        case .invalidInput(let message):
            return "Invalid input: \(message)"
        case .networkError(let message):
            return "Network error: \(message)"
        case .serverError(let message):
            return "Server error: \(message)"
        case .encodingError(let message):
            return "Encoding error: \(message)"
        case .decodingError(let message):
            return "Decoding error: \(message)"
        case .timeoutError:
            return "Request timed out"
        case .retryExhausted:
            return "Maximum retry attempts exceeded"
        }
    }
}
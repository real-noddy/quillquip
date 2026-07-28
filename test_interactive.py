#!/usr/bin/env python3
"""
QuillQuip Interactive Testing Tool
Run this to test the writing assistant with your own text!
"""

import requests
import json
import time
from typing import Dict, Any

# API configuration
API_BASE = "http://127.0.0.1:8000"
OPERATIONS = {
    "1": "refine",
    "2": "rephrase", 
    "3": "shorten",
    "4": "extend"
}

def print_banner():
    print("\n" + "="*60)
    print("🖋️  QUILLQUIP INTERACTIVE TESTING TOOL")
    print("="*60)
    print("Test your text with AI-powered writing assistance!")
    print("="*60)

def print_operations():
    print("\n📝 Available Operations:")
    print("  1. 🔧 Refine   - Improve grammar, clarity, and style")
    print("  2. 🔄 Rephrase - Rewrite using different words")
    print("  3. ✂️  Shorten  - Condense while keeping key info")
    print("  4. 📈 Extend   - Expand with more details")
    print("  0. ❌ Exit")

def test_api_connection() -> bool:
    """Test if the API is available"""
    try:
        response = requests.get(f"{API_BASE}/health", timeout=5)
        if response.status_code == 200:
            data = response.json()
            print(f"✅ QuillQuip Backend Connected!")
            print(f"   Model: {data['model_status']['model_name']}")
            print(f"   Status: {data['status'].upper()}")
            print(f"   Memory: {data['system']['memory_percent']:.1f}% used")
            return True
        else:
            print(f"❌ API Error: Status {response.status_code}")
            return False
    except requests.exceptions.RequestException as e:
        print(f"❌ Connection failed: {e}")
        print("   Make sure the QuillQuip backend is running!")
        return False

def process_text(text: str, operation: str) -> Dict[str, Any]:
    """Send text to QuillQuip for processing"""
    try:
        payload = {
            "text": text,
            "operation": operation
        }
        
        print(f"🤖 Processing with '{operation}' operation...")
        start_time = time.time()
        
        response = requests.post(
            f"{API_BASE}/api/v1/process-text",
            json=payload,
            headers={"Content-Type": "application/json"},
            timeout=30
        )
        
        end_time = time.time()
        processing_time = end_time - start_time
        
        if response.status_code == 200:
            result = response.json()
            result['actual_processing_time'] = processing_time
            return result
        else:
            return {
                "success": False,
                "error": f"API Error {response.status_code}: {response.text}"
            }
            
    except requests.exceptions.RequestException as e:
        return {
            "success": False, 
            "error": f"Request failed: {e}"
        }

def display_result(result: Dict[str, Any], operation: str):
    """Display the processing result"""
    print("\n" + "="*60)
    
    if not result.get("success", True):
        print(f"❌ Error: {result.get('error', 'Unknown error')}")
        return
    
    print(f"✨ RESULT ({operation.upper()})")
    print("="*60)
    
    print(f"\n📝 ORIGINAL:")
    print(f"   {result['original_text']}")
    
    print(f"\n✨ PROCESSED:")
    print(f"   {result['processed_text']}")
    
    # Show performance metrics
    processing_time = result.get('actual_processing_time', result.get('processing_time', 0))
    print(f"\n⚡ Performance:")
    print(f"   Time: {processing_time:.2f}s")
    print(f"   Success: {'✅' if result.get('success', False) else '❌'}")
    
    if result.get('confidence_score'):
        print(f"   Confidence: {result['confidence_score']:.2f}")
    
    if result.get('detected_text_type'):
        print(f"   Text Type: {result['detected_text_type']}")

def main():
    """Main interactive loop"""
    print_banner()
    
    # Test API connection
    if not test_api_connection():
        print("\n❌ Cannot connect to QuillQuip backend!")
        print("   Please make sure it's running with: python -m main")
        return
    
    print("\n🎯 Ready for testing! Enter your text and choose an operation.")
    
    while True:
        print_operations()
        
        # Get operation choice
        choice = input("\n👉 Choose operation (0-4): ").strip()
        
        if choice == "0":
            print("\n👋 Thanks for testing QuillQuip!")
            break
        
        if choice not in OPERATIONS:
            print("❌ Invalid choice. Please enter 1-4 or 0 to exit.")
            continue
        
        operation = OPERATIONS[choice]
        
        # Get text input
        print(f"\n📝 Enter your text for '{operation}' operation:")
        print("   (Press Enter twice when done, or type 'back' to go back)")
        
        lines = []
        empty_line_count = 0
        
        while True:
            line = input("   ")
            
            if line.lower() == 'back':
                print("🔙 Going back to menu...")
                break
                
            if line == "":
                empty_line_count += 1
                if empty_line_count >= 2:
                    break
            else:
                empty_line_count = 0
                lines.append(line)
        
        if lines:
            text = " ".join(lines).strip()
            
            if len(text) < 3:
                print("❌ Text too short. Please enter at least 3 characters.")
                continue
            
            if len(text) > 5000:
                print("❌ Text too long. Please limit to 5000 characters.")
                continue
            
            # Process the text
            result = process_text(text, operation)
            display_result(result, operation)
            
            # Ask if they want to try another operation on the same text
            while True:
                again = input("\n🔄 Try another operation on this text? (y/n): ").strip().lower()
                if again in ['y', 'yes']:
                    print_operations()
                    choice = input("👉 Choose operation (1-4): ").strip()
                    if choice in OPERATIONS:
                        operation = OPERATIONS[choice]
                        result = process_text(text, operation)
                        display_result(result, operation)
                    else:
                        print("❌ Invalid choice.")
                elif again in ['n', 'no']:
                    break
                else:
                    print("Please enter 'y' or 'n'")

if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
Simple QuillQuip Tester
Just run this script and paste your text!
"""

import requests
import json

def test_text(text, operation):
    """Test QuillQuip with your text"""
    try:
        response = requests.post(
            "http://127.0.0.1:8000/api/v1/process-text",
            json={"text": text, "operation": operation},
            headers={"Content-Type": "application/json"},
            timeout=30
        )
        
        if response.status_code == 200:
            result = response.json()
            print(f"\n✨ ORIGINAL:")
            print(f"   {result['original_text']}")
            print(f"\n🔧 {operation.upper()}D:")
            print(f"   {result['processed_text']}")
            print(f"\n⚡ Time: {result['processing_time']:.2f}s")
            print("-" * 50)
        else:
            print(f"❌ Error: {response.status_code}")
            
    except Exception as e:
        print(f"❌ Error: {e}")

def main():
    print("🖋️  QUILLQUIP TEXT TESTER")
    print("=" * 30)
    print("Just paste your text below and see the magic!")
    print("(Press Ctrl+C to exit)")
    print()
    
    # Check if API is running
    try:
        response = requests.get("http://127.0.0.1:8000/health", timeout=5)
        if response.status_code == 200:
            print("✅ QuillQuip Backend: READY")
        else:
            print("❌ Backend not responding. Make sure it's running!")
            return
    except:
        print("❌ Cannot connect to QuillQuip. Make sure backend is running!")
        return
    
    print("\n📝 PASTE YOUR TEXT:")
    print("   (Type your text and press Enter)")
    
    while True:
        try:
            # Get user text
            text = input("\n👉 Your text: ").strip()
            
            if not text:
                print("Please enter some text!")
                continue
                
            if len(text) < 3:
                print("Text too short! Please enter at least 3 characters.")
                continue
            
            # Test all operations
            print(f"\n🔄 Processing your text...")
            
            operations = ["refine", "rephrase", "shorten", "extend"]
            
            for op in operations:
                print(f"\n🔸 Testing {op.upper()}:")
                test_text(text, op)
            
            print("\n" + "=" * 50)
            print("✨ Done! Enter new text or Ctrl+C to exit.")
            
        except KeyboardInterrupt:
            print("\n👋 Thanks for testing QuillQuip!")
            break
        except Exception as e:
            print(f"❌ Error: {e}")

if __name__ == "__main__":
    main()






#!/usr/bin/env python
"""
Generate a secure Django SECRET_KEY for production use.
Use: python generate_secret_key.py
"""

from django.core.management.utils import get_random_secret_key

if __name__ == '__main__':
    secret_key = get_random_secret_key()
    print("\n" + "="*60)
    print("DJANGO SECRET_KEY FOR PRODUCTION")
    print("="*60)
    print(f"\nSecret Key:\n{secret_key}")
    print("\n" + "-"*60)
    print("Add this to your .env file:")
    print(f"SECRET_KEY={secret_key}")
    print("="*60 + "\n")

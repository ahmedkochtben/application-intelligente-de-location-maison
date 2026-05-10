import zipfile
import sys
import os

try:
    with zipfile.ZipFile('pfa_final.zip', 'r') as zf:
        zf.extractall('pfa_extracted')
    print("DONE extracting")
except Exception as e:
    print(f"Error: {e}")

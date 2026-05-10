import zipfile
import sys
import os

try:
    with zipfile.ZipFile('pfa_terminal.zip', 'w', zipfile.ZIP_DEFLATED) as zf:
        zf.write('rapport_pfa.tex')
        if os.path.exists('rapport_pfa.md'):
            zf.write('rapport_pfa.md')
    print("ZIP successfully created")
except Exception as e:
    print(f"Error: {e}")

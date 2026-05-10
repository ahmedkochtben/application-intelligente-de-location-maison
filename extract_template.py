import shutil
import zipfile
import os

src = r'c:\Users\Asus\Downloads\Template_PFA_DGTM.zip'
dst = r'c:\Users\Asus\Downloads\application de location maison\Template_PFA_DGTM.zip'

try:
    shutil.copy2(src, dst)
    print("Copied successfully.")
    with zipfile.ZipFile(dst, 'r') as zf:
        zf.extractall('dgtm_template')
    print("Extracted successfully.")
except Exception as e:
    print("Error:", e)

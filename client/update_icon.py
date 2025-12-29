from PIL import Image
import os

def create_ico(source_path, target_path):
    try:
        img = Image.open(source_path)
        # Windows icons typically need these sizes
        icon_sizes = [(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
        img.save(target_path, format='ICO', sizes=icon_sizes)
        print(f"Successfully created {target_path} from {source_path}")
    except Exception as e:
        print(f"Error: {e}")

source = 'assets/splash.jpg'
target = 'windows/runner/resources/app_icon.ico'

# Check if source exists
if os.path.exists(source):
    create_ico(source, target)
else:
    print(f"Source file not found: {source}")

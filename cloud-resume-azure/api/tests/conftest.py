import os
import sys

# Make function_app importable when pytest runs from api/
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

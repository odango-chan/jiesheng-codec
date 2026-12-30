import sys
from pathlib import Path
from check import cross, edits, read

home = Path(sys.argv[1])
sys.path[:0] = [str(home/'python'), str(home/'original')]
import nas_rc1_pb2 as lib
from nascodec.v1 import nas_options_pb2 as old

edits(home, read(home/'python.pb'), lib, old)
cross(home, lib, old)

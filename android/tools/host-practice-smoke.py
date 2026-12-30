"""Direct C ABI verification of the actual practice requests used by the Java UI.
Requires a Linux host native C product, not an Android library.
"""
import ctypes
import json
from pathlib import Path
import sys

def call(library, request):
    data = json.dumps(request).encode() if isinstance(request, dict) else request
    source = ctypes.create_string_buffer(data)
    output = ctypes.create_string_buffer(65536)
    used = ctypes.c_uint32()
    status = library.practice_wire_v1_handle(source, len(data), output, len(output), ctypes.byref(used))
    assert status == 0, status
    assert 0 < used.value <= 65536
    raw = output.raw[:used.value]
    return json.loads(raw)

def run(lib_path, fixtures):
    lib = ctypes.CDLL(str(Path(lib_path).resolve()))
    lib.practice_wire_v1_handle.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_void_p, ctypes.c_uint32, ctypes.POINTER(ctypes.c_uint32)]
    lib.practice_wire_v1_handle.restype = ctypes.c_int32
    for level in ["beginner", "easy"]:
        req = dict(schemaVersion=1, family="pandiagonal", operation="generate", recipeVersion=1,
                   difficulty=level, seed="42")
        initial = call(lib, req)
        assert initial == call(lib, req) and initial["seed"] == "42"
        square = initial["square"]
        assert square["size"] == 4 and square["target"] == 34 and len(square["givens"]) == 16
        assert not square["solved"] and square["conflicts"] == []
        assert "solution" not in square and "solution" not in initial
        entries = square["givens"]
        evaluate = dict(req, operation="evaluate", entries=entries)
        assert call(lib, evaluate) == initial
        given = next(i for i, e in enumerate(entries) if e is not None)
        empty = next(i for i, e in enumerate(entries) if e is None)
        locked = entries.copy()
        locked[given] = None
        assert call(lib, dict(evaluate, entries=locked))["error"] == "invalidInput"
        duplicate = entries.copy()
        duplicate[empty] = entries[given]
        invalid = call(lib, dict(evaluate, entries=duplicate))["square"]
        assert not invalid["solved"] and given in invalid["conflicts"] and empty in invalid["conflicts"]
        assert call(lib, dict(evaluate, entries=[None]))["error"] == "invalidInput"
        valid = call(lib, dict(evaluate, entries=fixtures[level]))["square"]
        assert valid["solved"] and valid["conflicts"] == []
        max_seed = call(lib, dict(req, seed="18446744073709551615"))
        assert max_seed["seed"] == "18446744073709551615" and max_seed["square"]["size"] == 4
        assert call(lib, dict(req, seed="042"))["error"] == "invalidSeed"
        print(f"{level}: true engine generation, deterministic replay, locked-given rejection, duplicate conflict, solved state and full UInt64 preserved")
    assert call(lib, b"x" * 4097)["error"] == "requestTooLarge"
    assert call(lib, b"bad json")["error"] == "invalidRequest"
    print("Android consumer request contract: real Linux C ABI (not JNI/device) checked")

if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("host-practice-smoke.py HOST_LIB_PUZZLEMECHANICSC FIXTURES_JSON")
    run(sys.argv[1], json.loads(Path(sys.argv[2]).read_text()))

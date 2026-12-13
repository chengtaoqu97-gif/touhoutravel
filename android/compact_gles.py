"""Specialize the MIT Godot 4.6.3 Android template's embedded GLSL text.

Legacy ES 3.0 drivers can count std140 fields against the fragment uniform
limit. This game uses 20 global slots and no Canvas lights. Bound the GLSL
arrays, without changing native code, binding points, strides or offsets.
Run only on an unsigned export before zipalign and signing.
"""
from pathlib import Path
import sys
from zipfile import ZipFile

RULES = (
    (b"#define MAX_GLOBAL_SHADER_UNIFORMS 256\n", b"#define MAX_GLOBAL_SHADER_UNIFORMS  32\n", 1),
    (b"Light light_array[MAX_LIGHTS];", b"Light light_array[8         ];", 2),
)


def specialize(data: bytes) -> bytes:
    for original, replacement, count in RULES:
        if data.count(original) != count or len(original) != len(replacement):
            raise ValueError("unexpected Godot 4.6.3 GLES shader template")
        data = data.replace(original, replacement)
    return data


def compact(source: Path, dest: Path) -> None:
    if source.resolve() == dest.resolve():
        raise ValueError("use a separate destination")
    project = Path(__file__).resolve().parents[1] / "godot"
    variables = (project / "project.godot").read_text().split("[shader_globals]")[1].split("\n[")[0]
    if variables.count("={") > 32 or '"mat' in variables or '"transform' in variables:
        raise ValueError("recheck GLES global buffer layout")
    changed = 0
    with ZipFile(source) as src, ZipFile(dest, "w") as out:
        for entry in src.infolist():
            if entry.filename.startswith("META-INF/") and entry.filename.endswith((".RSA", ".SF", ".DSA")):
                raise ValueError("expected unsigned export")
            data = src.read(entry)
            if entry.filename.endswith("/libgodot_android.so"):
                data = specialize(data)
                changed += 1
            out.writestr(entry, data)
    if not changed:
        raise ValueError("missing Android libraries")


if __name__ == "__main__":
    compact(Path(sys.argv[1]), Path(sys.argv[2]))

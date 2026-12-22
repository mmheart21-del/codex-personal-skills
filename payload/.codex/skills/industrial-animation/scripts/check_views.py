"""Read-only still delivery checks. No DCC or project changes."""
import argparse
import hashlib
from pathlib import Path
import re
import sys

try:
    from PIL import Image
except ImportError:
    print("需要 Python 3 和 Pillow", file=sys.stderr)
    raise SystemExit(2)


def main():
    parser = argparse.ArgumentParser(description="逐张解码并核对静态工业展示图")
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("--size", help="最终像素宽高，如 2400x1350")
    parser.add_argument("--alpha", choices=("opaque", "transparent"))
    args = parser.parse_args()
    if args.size is not None and not re.fullmatch(r"[1-9]\d*x[1-9]\d*", args.size):
        parser.error("--size 需要正整数宽高，如 2400x1350")
    expected = tuple(map(int, args.size.split("x"))) if args.size else None
    paths, images = set(), {}
    errors = []
    for path in args.files:
        try:
            key = path.resolve(strict=True)
            if key in paths:
                errors.append(f"{path} 重复路径")
                continue
            paths.add(key)
            with Image.open(key, formats=("PNG", "JPEG", "TIFF")) as src:
                if getattr(src, "n_frames", 1) != 1:
                    errors.append(f"{path} 不是单张静帧")
                    continue
                src.verify()
            with Image.open(key, formats=("PNG", "JPEG", "TIFF")) as src:
                src.load()
                width, height = src.size
                if expected and src.size != expected:
                    errors.append(f"{path} 实际 {width}x{height}，目标 {args.size}")
                with src.convert("RGBA") as rgba:
                    lo, hi = rgba.getchannel("A").getextrema()
                    if hi == 0:
                        errors.append(f"{path} 全透明")
                    elif args.alpha == "transparent" and lo == 255:
                        errors.append(f"{path} 未发现透明或半透明像素")
                    elif args.alpha == "opaque" and lo < 255:
                        errors.append(f"{path} 存在透明或半透明像素")
                    digest = hashlib.sha256()
                    for y in range(0, height, 128):
                        with rgba.crop((0, y, width, min(y+128, height))) as band:
                            digest.update(band.tobytes())
                    signature = (src.size, digest.digest())
                    if signature in images:
                        print(f"复查机位  {path} 与 {images[signature]} 的 8 位 RGBA 像素相同")
                    images.setdefault(signature, path)
                print(f"{path}  {width}x{height}  {src.format} {src.mode}  Alpha {lo}–{hi}")
        except (OSError, ValueError, SyntaxError, EOFError, RuntimeError,
                Image.DecompressionBombError) as exc:
            errors.append(f"{path} 无法核验 {exc}")
    for msg in errors:
        print(msg, file=sys.stderr)
    print(f"输入 {len(args.files)} 张，{len(errors)} 项异常。构图与内容需人工复核。")
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main())

"""Read-only frame and delivery audit for ordered, zero-based industrial shots."""
import argparse
from fractions import Fraction
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys


def inspect(path, probe):
    if not path.is_file():
        raise ValueError(f"找不到视频 {path}")
    cmd = [probe, "-v", "error", "-count_frames", "-show_streams", "-of", "json", str(path.resolve())]
    result = subprocess.run(cmd, capture_output=True)
    if result.returncode or result.stderr.strip():
        raise ValueError(f"{path.name} 解码错误 {result.stderr.decode('utf-8', 'replace')[:300]}")
    streams = json.loads(result.stdout)["streams"]
    videos = [s for s in streams if s["codec_type"] == "video" and not s.get("disposition", {}).get("attached_pic")]
    if len(videos) != 1:
        raise ValueError(f"{path.name} 需要一条主视频流")
    v = videos[0]
    fps = Fraction(v["avg_frame_rate"])
    n = int(v["nb_read_frames"])
    if fps <= 0 or n <= 0:
        raise ValueError(f"{path.name} 帧率或帧数无效")
    return v, [s for s in streams if s["codec_type"] == "audio"], n, fps, (v["width"], v["height"])


def ranges_by_shot(parser, args):
    plans = [{} for _ in range(args.num)]
    if (args.override or args.png_depth is not None) and not args.seq:
        parser.error("--override 和 --png-depth 均需配合 --seq")
    if not args.seq:
        return plans
    dirs = {path.resolve() for path in args.seq}
    if len(dirs) != len(args.seq):
        parser.error("各分镜需使用独立的基准序列目录")
    owners = {}
    for index, first, last, folder in args.override:
        try:
            i, start, end = int(index)-1, int(first), int(last)
        except ValueError:
            parser.error("分镜序号、起始帧和结束帧必须是整数")
        if not (0 <= i < len(plans) and 0 <= start <= end):
            parser.error(f"无效区间：第 {index} 镜 {first}–{last}")
        path = Path(folder).resolve()
        if path in dirs or owners.setdefault(path, i) != i:
            parser.error("补帧目录需与基准和其他分镜分开")
        for entries in plans[i].values():
            if any(start <= b and a <= end for a, b in entries):
                parser.error(f"第 {index} 镜的补帧区间重叠")
        plans[i].setdefault(path, []).append((start, end))
    return plans


def check_png(folder, expected, allowed, size, depth, errors):
    if not folder.is_dir():
        errors.append(f"找不到序列目录 {folder}")
        return
    seen = set()
    for p in folder.iterdir():
        if p.suffix.lower() != ".png" or not p.is_file():
            continue
        m = re.search(r"(\d+)$", p.stem)
        if not m:
            errors.append(f"无帧号 {p}")
            continue
        f = int(m.group(1))
        if f in seen:
            errors.append(f"{folder} 重复帧号 {f}")
        seen.add(f)
        if f not in expected:
            continue
        with p.open("rb") as source:
            hdr = source.read(26)
            if len(hdr) < 26:
                errors.append(f"空帧或截断 {p}")
                continue
            source.seek(-12, 2)
            tail = source.read(12)
        if (hdr[:16] != b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" or
                tail != b"\0\0\0\0IEND\xaeB\x60\x82"):
            errors.append(f"PNG 文件头或结尾异常 {p}")
            continue
        if struct.unpack(">II", hdr[16:24]) != size:
            errors.append(f"画幅不符 {p}")
        if depth is not None and hdr[24] != depth:
            errors.append(f"位深不符 {p}，实测 {hdr[24]}，预期 {depth}")
    for label, ids in [("缺帧", expected - seen), ("额外帧", seen - allowed)]:
        if ids:
            errors.append(f"{folder} {label} {len(ids)} 个，前 12 个为 {sorted(ids)[:12]}")


def audit_sequence(i, n, size, args, plan, errors):
    full, used = set(range(n)), set()
    for folder, spans in plan.items():
        expected = set()
        for start, end in spans:
            if end >= n:
                errors.append(f"第 {i+1} 镜补帧 {start}–{end} 超出本地帧 0–{n-1}")
                continue
            expected.update(range(start, end+1))
            print(f"  第 {i+1} 镜采用补帧 {start}–{end}，全尺寸目录 {folder}")
        check_png(folder, expected, expected, size, args.png_depth, errors)
        used.update(expected)
    # A missing replacement must never silently fall back to an old frame.
    if full - used:
        check_png(args.seq[i], full - used, full, size, args.png_depth, errors)
    return len(used)


def main():
    parser = argparse.ArgumentParser(description="按剪辑顺序输入恒定帧率分镜视频。只读校验，输出本地帧、全片帧和相邻接点。")
    parser.add_argument("shots", type=Path, nargs="*", help="按剪辑顺序排列的分镜 MP4")
    parser.add_argument("--master", type=Path, help="按所列分镜剪成的全片")
    parser.add_argument("--counts", type=int, nargs="+", help="无分镜视频时按顺序给各镜源帧数，需全片视频")
    parser.add_argument("--overlap", type=int, action="append", default=[], nargs=2,
                        metavar=("AFTER", "FRAMES"), help="第几镜后与下一镜重叠多少帧，镜号从 1 数，可重复")
    parser.add_argument("--seq", type=Path, nargs="+", help="按同一顺序排列的独立 PNG 目录")
    parser.add_argument("--override", action="append", nargs=4, default=[],
                        metavar=("SHOT", "START", "END", "DIR"),
                        help="只读核验全尺寸补帧。分镜按输入顺序从 1 数，本地帧从 0 数，含首尾，可重复")
    parser.add_argument("--png-depth", type=int, choices=(8, 16), help="检查选用 PNG 的每通道位深")
    parser.add_argument("--fps", type=Fraction, help="目标帧率，如 25 或 30000/1001")
    parser.add_argument("--size", help="目标宽高，如 1920x1080")
    parser.add_argument("--sound", action="store_true", help="要求所有视频均有音轨")
    parser.add_argument("--ffprobe", default=shutil.which("ffprobe"))
    args = parser.parse_args()
    if not args.ffprobe:
        parser.error("请用 --ffprobe 指定已安装的 ffprobe 路径")
    if bool(args.shots) == bool(args.counts):
        parser.error("请选择分镜视频或 --counts 其中一种输入")
    if args.counts and (not args.master or min(args.counts) <= 0):
        parser.error("--counts 需要正帧数和 --master")
    args.num = len(args.shots or args.counts)
    # incoming[i] is shared by shot i-1 and i. The last zero is a sentinel.
    incoming = [0] * (args.num + 1)
    for after, frames in args.overlap:
        if not 1 <= after < args.num or frames <= 0 or incoming[after]:
            parser.error("重叠位置须在相邻两镜之间，帧数为正，每个接点限一次")
        incoming[after] = frames
    if args.seq and len(args.seq) != args.num:
        parser.error("每个分镜需要对应一个序列目录")
    if args.size and not re.fullmatch(r"[1-9]\d*x[1-9]\d*", args.size):
        parser.error("画幅请写成 1920x1080 等形式")
    if args.fps is not None and args.fps <= 0:
        parser.error("帧率必须大于零")
    size = tuple(map(int, args.size.split("x"))) if args.size else None
    plans = ranges_by_shot(parser, args)
    replacements = 0
    errors, total, fps = [], 0, args.fps
    sources = []
    master_count = None
    paths = args.shots + ([args.master] if args.master else [])
    for i, path in enumerate(paths):
        v, audio, n, rate, dim = inspect(path, args.ffprobe)
        fps, size = fps or rate, size or dim
        if rate != fps or dim != size or Fraction(v.get("r_frame_rate", str(rate))) != rate:
            errors.append(f"{path.name} 帧率或画幅不符，请确认是否变帧率。实测 {rate} fps，{dim}")
        length = float(n / fps)
        start = float(v.get("start_time", 0))
        tolerance = 0.5 / float(fps) + .00001
        if abs(start) > tolerance:
            errors.append(f"{path.name} 起始时间偏离 0")
        if abs(float(v.get("duration", length)) - length) > tolerance:
            errors.append(f"{path.name} 视频时长与帧数不符")
        if args.sound and not audio:
            errors.append(f"{path.name} 缺音轨")
        for track in audio:
            if track.get("duration") in (None, "N/A") or track.get("start_time") in (None, "N/A"):
                errors.append(f"{path.name} 音轨缺少时长或起点信息")
            elif (abs(float(track["duration"]) - length) > tolerance or
                  abs(float(track["start_time"]) - start) > tolerance):
                errors.append(f"{path.name} 音轨起点或时长相差超过半帧")
        if i == len(args.shots):
            master_count = n
        else:
            sources.append((path.name, n))
    if args.counts:
        sources = [(f"第 {i+1} 镜（申报）", n) for i, n in enumerate(args.counts)]
    raw = sum(n for _, n in sources)
    for i, (label, n) in enumerate(sources):
        shared = incoming[i]
        if shared + incoming[i+1] > n or max(shared, incoming[i+1]) >= n:
            parser.error(f"第 {i+1} 镜过短，重叠覆盖整镜或形成三镜重合")
        total -= shared
        if shared:
            print(f"  重叠 F{total}–F{total+shared-1}  {shared} 帧  {float(total/fps):.3f} s")
        elif i:
            print(f"  接点 F{total - 1} → F{total}  {float(total / fps):.3f} s")
        print(f"{label}  本地 0–{n-1}  全片 {total}–{total+n-1}  {float(n/fps):.3f} s")
        if args.seq:
            replacements += audit_sequence(i, n, size, args, plans[i], errors)
        total += n
    if master_count is not None:
        print(f"全片 {args.master.name}  {master_count} 帧")
        if master_count != total:
            errors.append(f"全片实测 {master_count} 帧，预计 {total} 帧")
    if args.overlap:
        print(f"源帧 {raw}，扣除重叠 {raw-total} 帧")
    print(f"合计 {total} 帧  {float(total / fps):.3f} s  {fps} fps  {size[0]}×{size[1]}")
    if errors:
        print(f"发现 {len(errors)} 项异常", file=sys.stderr)
        for msg in errors[:24]:
            print(msg, file=sys.stderr)
        return 1
    if args.override:
        print(f"组合序列  补帧 {replacements} 帧，复用 {raw-replacements} 帧")
    print("通过所选技术检查。接缝画面、动作和声音内容需另行复核。")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, TypeError, ZeroDivisionError) as exc:
        print(f"校验未完成  {exc}", file=sys.stderr)
        sys.exit(2)

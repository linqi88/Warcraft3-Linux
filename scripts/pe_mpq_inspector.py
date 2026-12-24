#!/usr/bin/env python3
"""Zero-dependency Win32 PE VS_FIXEDFILEINFO & Storm MPQ header inspector for Warcraft III."""
import json
import struct
import sys
from pathlib import Path


def find_ci(directory: Path, target_name: str):
    direct = directory / target_name
    if direct.exists():
        return direct
    low = target_name.lower()
    if directory.is_dir():
        for entry in directory.iterdir():
            if entry.name.lower() == low:
                return entry
    return None


def read_pe_version(pe_path: Path):
    data = pe_path.read_bytes()
    if len(data) < 64 or data[:2] != b"MZ":
        return None
    sig = struct.pack("<I", 0xFEEF04BD)
    pos = 0
    while True:
        idx = data.find(sig, pos)
        if idx == -1 or idx + 24 > len(data):
            break
        struc_ver, ms, ls = struct.unpack_from("<III", data, idx + 4)
        if struc_ver == 0x00010000:
            major = (ms >> 16) & 0xFFFF
            minor = ms & 0xFFFF
            patch = (ls >> 16) & 0xFFFF
            build = ls & 0xFFFF
            if 1 <= major <= 2 and minor <= 40:
                return f"{major}.{minor}.{patch}.{build}"
        pos = idx + 4
    return "unknown"


def inspect_mpq(mpq_path: Path):
    sz = mpq_path.stat().st_size
    with open(mpq_path, "rb") as f:
        head = f.read(1024)
    off = head.find(b"MPQ\x1a")
    if off == -1 or off + 32 > len(head):
        return {"name": mpq_path.name, "size": sz, "valid_mpq": False}
    hdr_size, archive_size, fmt_ver, sector_shift, hash_pos, block_pos, hash_cnt, block_cnt = struct.unpack_from(
        "<IIHHIIII", head, off + 4
    )
    return {
        "name": mpq_path.name,
        "size": sz,
        "valid_mpq": True,
        "format_version": fmt_ver,
        "hash_table_entries": hash_cnt,
        "block_table_entries": block_cnt,
    }


def inspect_client_dir(client_dir: Path):
    war3_exe = find_ci(client_dir, "War3.exe") or find_ci(client_dir, "war3.exe")
    game_dll = find_ci(client_dir, "Game.dll")
    worldedit_exe = find_ci(client_dir, "worldedit.exe") or find_ci(client_dir, "WorldEdit.exe")

    core_mpq_names = ["war3.mpq", "War3x.mpq", "War3xLocal.mpq", "War3Patch.mpq"]
    mpqs = []
    for mname in core_mpq_names:
        mp = find_ci(client_dir, mname)
        if mp and mp.is_file():
            mpqs.append(inspect_mpq(mp))

    version = "unknown"
    if game_dll and game_dll.is_file():
        version = read_pe_version(game_dll) or "unknown"
    if version == "unknown" and war3_exe and war3_exe.is_file():
        version = read_pe_version(war3_exe) or "unknown"

    valid = bool(war3_exe and war3_exe.is_file() and len([m for m in mpqs if m["valid_mpq"]]) >= 2)
    return {
        "client_dir": str(client_dir.resolve()),
        "valid": valid,
        "version": version,
        "war3_exe": war3_exe.name if war3_exe else None,
        "game_dll": game_dll.name if game_dll else None,
        "worldedit_exe": worldedit_exe.name if worldedit_exe else None,
        "core_mpqs": mpqs,
        "valid_mpq_count": len([m for m in mpqs if m["valid_mpq"]]),
    }


def main():
    if len(sys.argv) < 2:
        print("Usage: pe_mpq_inspector.py <--client-dir <dir> | --pe-file <exe_or_dll>> [--json]", file=sys.stderr)
        sys.exit(1)
    as_json = "--json" in sys.argv
    if sys.argv[1] == "--pe-file" and len(sys.argv) >= 3:
        ver = read_pe_version(Path(sys.argv[2]))
        if as_json:
            print(json.dumps({"file": sys.argv[2], "version": ver}))
        else:
            print(ver or "unknown")
        sys.exit(0 if ver and ver != "unknown" else 1)

    target = Path(sys.argv[2] if sys.argv[1] == "--client-dir" and len(sys.argv) >= 3 else sys.argv[1])
    info = inspect_client_dir(target)
    if as_json:
        print(json.dumps(info, ensure_ascii=False, indent=2))
    else:
        print(f"Client Path : {info['client_dir']}")
        print(f"Valid Client: {info['valid']}")
        print(f"PE Version  : {info['version']}")
        print(f"Executables : War3={info['war3_exe']}, Game.dll={info['game_dll']}, WorldEdit={info['worldedit_exe']}")
        print(f"Core MPQs   : {info['valid_mpq_count']} mounted")
        for m in info["core_mpqs"]:
            print(f"  - {m['name']:<16} {m['size']:>12,} bytes (blocks={m.get('block_table_entries', 0)})")
    sys.exit(0 if info["valid"] else 1)


if __name__ == "__main__":
    main()

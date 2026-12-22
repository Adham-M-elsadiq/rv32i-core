#!/usr/bin/env python3
"""Parse Verilator coverage.dat & assertion_stats.csv and generate Report 1: RV32I Verification Summary."""
import csv
import re
import sys
from pathlib import Path

# Assertion catalog grouped by phase (A=Phase 0, B=Phase 1, C=Phase 2, D=Phase 3)
ASSERTIONS = [
    ("A1", "Invalid instruction side effects"),
    ("A2", "x0 protection"),
    ("A3", "ALU operand selection"),
    ("B1", "Forwarding priority (EX/MEM > MEM/WB)"),
    ("B2", "No forwarding for x0"),
    ("B3", "Load-use stall"),
    ("C1", "Flushed instruction no reg write"),
    ("C2", "Signed branch comparisons (BLT/BGE)"),
    ("C3", "Unsigned branch comparisons (BLTU/BGEU)"),
    ("C4", "BHT 2-bit counter saturation"),
    ("C5", "Branch predictor update matches outcome"),
    ("C6", "Younger instructions flushed after exception"),
    ("D1", "Cache hit returns correct data"),
    ("D2", "Cache miss initiates refill/writeback"),
    ("D3", "Cache replacement follows LRU"),
    ("D4", "TLB hit returns correct translation"),
]

# Functional coverage points matched dynamically by file and `cover (` line order
COVER_ITEMS = [
    ("B_C1", "rtl/core_top.sv", "EX/MEM forwarding"),
    ("B_C2", "rtl/core_top.sv", "MEM/WB forwarding"),
    ("B_C3", "rtl/core_top.sv", "Load-use stall"),
    ("C_C1", "rtl/core_top.sv", "Branch taken"),
    ("C_C2", "rtl/core_top.sv", "Branch not-taken"),
    ("C_C3", "rtl/core_top.sv", "Branch misprediction"),
    ("C_C4", "rtl/core_top.sv", "Exception/trap"),
    ("D_C1", "rtl/cache.sv",    "Cache hit"),
    ("D_C2", "rtl/cache.sv",    "Cache miss"),
    ("D_C3", "rtl/cache.sv",    "Cache replacement"),
    ("D_C4", "rtl/tlb.sv",      "TLB hit"),
    ("D_C5", "rtl/tlb.sv",      "TLB miss"),
]


def format_table(headers, rows, aligns=None):
    """Render a neatly padded and aligned Markdown table."""
    if aligns is None:
        aligns = ["l"] * len(headers)
    widths = [len(h) for h in headers]
    for row in rows:
        for i, cell in enumerate(row):
            widths[i] = max(widths[i], len(str(cell)))

    def fmt_cell(val, width, align):
        s = str(val)
        return s.rjust(width) if align == "r" else s.ljust(width)

    def fmt_sep(width, align):
        if align == "r":
            return "-" * (width - 1) + ":"
        return ":" + "-" * (width - 1)

    lines = [
        "| " + " | ".join(fmt_cell(h, widths[i], "l") for i, h in enumerate(headers)) + " |",
        "| " + " | ".join(fmt_sep(widths[i], aligns[i]) for i in range(len(headers))) + " |",
    ]
    for row in rows:
        lines.append(
            "| " + " | ".join(fmt_cell(row[i], widths[i], aligns[i]) for i in range(len(headers))) + " |"
        )
    return lines


def find_cover_lines():
    """Find exact line numbers of `cover (` statements in RTL files."""
    by_file = {}
    for cid, fpath, name in COVER_ITEMS:
        by_file.setdefault(fpath, []).append((cid, name))

    line_map = {}
    for fpath, items in by_file.items():
        p = Path(fpath)
        if not p.exists():
            continue
        cover_lines = [
            idx + 1
            for idx, ln in enumerate(p.read_text().splitlines())
            if re.match(r"^\s*cover\s*\(", ln)
        ]
        for (cid, name), lno in zip(items, cover_lines):
            line_map[(fpath, lno)] = (cid, name)
    return line_map


def parse_user_cover(dat_path: Path):
    hits = {}
    if not dat_path.exists():
        return hits
    pat = re.compile(r"f[\s\x01\x02]+([^\s\x01\x02]+)[\s\x01\x02]+l[\s\x01\x02]+(\d+).*?v_user/.*?'[\s]+(\d+)")
    for line in dat_path.read_text().splitlines():
        m = pat.search(line)
        if m:
            key = (m.group(1), int(m.group(2)))
            hits[key] = hits.get(key, 0) + int(m.group(3))
    return hits


def parse_assertion_stats(csv_paths):
    stats = {aid: [0, 0, 0] for aid, _ in ASSERTIONS}
    for p in csv_paths:
        if not p.exists():
            continue
        with p.open() as f:
            reader = csv.DictReader(f)
            for row in reader:
                aid = row["id"]
                if aid in stats:
                    stats[aid][0] += int(row["evals"])
                    stats[aid][1] += int(row["trig"])
                    stats[aid][2] += int(row["fails"])
    return stats


def main():
    dat_file = Path(sys.argv[1] if len(sys.argv) > 1 else "coverage.dat")
    csv_files = [Path(a) for a in sys.argv[2:]] if len(sys.argv) > 2 else [Path("assertion_stats.csv")]
    out_file = Path("docs/verification_report.md")

    line_map = find_cover_lines()
    hits = parse_user_cover(dat_file)
    stats = parse_assertion_stats(csv_files)

    total_fails = sum(v[2] for v in stats.values())
    passed_cnt = sum(1 for aid, _ in ASSERTIONS if stats[aid][2] == 0)
    total_cov = len(COVER_ITEMS)
    hit_cov = 0
    cov_rows = []
    for key, (cid, name) in line_map.items():
        count = hits.get(key, 0)
        if count > 0:
            hit_cov += 1
        cov_rows.append([f"`{cid}`", name, count, "HIT" if count > 0 else "MISS"])

    summary_rows = [
        ["**Simulation**", "PASS" if total_fails == 0 else "FAIL"],
        ["**Assertions**", f"{passed_cnt} / {len(ASSERTIONS)} passed"],
        ["**Assertion failures**", str(total_fails)],
        ["**Functional coverage**", f"{hit_cov} / {total_cov}"],
    ]

    ast_rows = []
    for aid, desc in ASSERTIONS:
        ev, tr, fl = stats[aid]
        ast_rows.append([f"`{aid}`", desc, ev, tr, fl, "PASS" if fl == 0 else "FAIL"])

    lines = ["# Report 1 — Verification Summary", "## RV32I Verification Report", ""]
    lines += format_table(["Metric", "Value"], summary_rows, ["l", "l"])
    lines += ["", "## Assertion Details"]
    lines += format_table(
        ["ID", "Assertion", "Evaluations", "Triggered", "Failures", "Status"],
        ast_rows,
        ["l", "l", "r", "r", "r", "l"],
    )
    lines += ["", "## Functional coverage details"]
    lines += format_table(
        ["ID", "Scenario", "Hits", "Status"],
        cov_rows,
        ["l", "l", "r", "l"],
    )

    report = "\n".join(lines) + "\n"
    out_file.parent.mkdir(parents=True, exist_ok=True)
    out_file.write_text(report)
    print("\n" + report)
    print(f"Saved report to {out_file}")


if __name__ == "__main__":
    main()

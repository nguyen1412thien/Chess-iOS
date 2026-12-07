#!/usr/bin/env python3
"""
Stream modern Stockfish-evaluated positions from Hugging Face (`Lichess/fishnet-evals`),
organized by real games per month (balanced Opening + Middlegame + Endgame, zero FEN sort bias),
and write into ChessKit's 68-byte binary format:
  - 64 bytes: mailbox[0..63] (0..5 White P..K, 6..11 Black p..k, 255 empty; a8=0 .. h1=63)
  - 1 byte:   meta (bit 0: turn 0=W/1=B, bits 1..4: castling K/Q/k/q)
  - 2 bytes:  int16 little-endian score_white (centipawns from White POV)
  - 1 byte:   int8 outcome_white (0; train with --wdl-lambda 1.0)
"""

import argparse
import os
import struct
import numpy as np

PIECE_MAP = {
    "P": 0, "N": 1, "B": 2, "R": 3, "Q": 4, "K": 5,
    "p": 6, "n": 7, "b": 8, "r": 9, "q": 10, "k": 11,
}


def parse_fen_to_board_and_meta(fen: str):
    parts = fen.split()
    if len(parts) < 3:
        return None
    board_str, turn_str, castling_str = parts[0], parts[1], parts[2]

    board = bytearray([255] * 64)
    sq = 0
    piece_count = 0
    for ch in board_str:
        if ch == "/":
            continue
        if "1" <= ch <= "8":
            sq += ord(ch) - 48
        else:
            code = PIECE_MAP.get(ch)
            if code is None or sq >= 64:
                return None
            board[sq] = code
            sq += 1
            piece_count += 1
    if sq != 64:
        return None

    turn_bit = 0 if turn_str == "w" else 1
    castling = 0
    if "K" in castling_str:
        castling |= 1
    if "Q" in castling_str:
        castling |= 2
    if "k" in castling_str:
        castling |= 4
    if "q" in castling_str:
        castling |= 8
    meta = turn_bit | (castling << 1)
    return board, meta, piece_count


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default="Training/lichess_sf.bin")
    parser.add_argument("--count", type=int, default=3_000_000, help="Number of positions to collect")
    parser.add_argument("--stride", type=int, default=3, help="Sample 1 of every N rows to decorrelate games")
    parser.add_argument("--max-cp", type=int, default=2000, help="Clamp |cp| to this range")
    parser.add_argument("--mate-cp", type=int, default=2000, help="Score assigned to forced mate positions")
    parser.add_argument("--mate-ratio", type=float, default=0.06, help="Max fraction of forced-mate positions")
    parser.add_argument("--data-files", default="standard_rated_2024_*.parquet", help="Glob pattern in Lichess/fishnet-evals")
    args = parser.parse_args()

    from datasets import load_dataset

    print(f"Streaming Lichess/fishnet-evals ({args.data_files})...", flush=True)
    ds = load_dataset(
        "Lichess/fishnet-evals",
        data_files=args.data_files,
        split="train",
        streaming=True,
    )

    os.makedirs(os.path.dirname(args.out) or ".", exist_ok=True)

    records = bytearray()
    written = 0
    mate_written = 0
    max_mates = int(args.count * args.mate_ratio)
    opening_cnt = 0
    mid_cnt = 0
    end_cnt = 0
    white_cnt = 0

    for idx, row in enumerate(ds):
        if idx % args.stride != 0:
            continue

        cp = row.get("cp")
        mate = row.get("mate")

        if cp is not None:
            score = max(-args.max_cp, min(args.max_cp, int(cp)))
        elif mate is not None and mate != 0 and mate_written < max_mates:
            score = args.mate_cp if mate > 0 else -args.mate_cp
            mate_written += 1
        else:
            continue

        parsed = parse_fen_to_board_and_meta(row.get("fen", ""))
        if parsed is None:
            continue
        board, meta, piece_count = parsed

        records.extend(board)
        records.extend(struct.pack("<Bhb", meta, score, 0))
        written += 1

        if piece_count >= 24:
            opening_cnt += 1
        elif piece_count >= 13:
            mid_cnt += 1
        else:
            end_cnt += 1
        if (meta & 1) == 0:
            white_cnt += 1

        if written % 100_000 == 0:
            print(
                f"Collected {written:,}/{args.count:,} "
                f"(open={opening_cnt*100//written}% mid={mid_cnt*100//written}% end={end_cnt*100//written}%, "
                f"mates={mate_written:,})",
                flush=True,
            )
        if written >= args.count:
            break

    print(f"Shuffling {written:,} records...", flush=True)
    arr = np.frombuffer(records, dtype=np.uint8).reshape(written, 68)
    rng = np.random.default_rng(42)
    perm = rng.permutation(written)
    with open(args.out, "wb") as out_f:
        chunk_rows = 250_000
        for start in range(0, written, chunk_rows):
            out_f.write(arr[perm[start : start + chunk_rows]].tobytes())

    size_mb = os.path.getsize(args.out) / (1024 * 1024)
    print(
        f"Done! Wrote {written:,} shuffled Stockfish positions to {args.out} ({size_mb:.1f} MB)\n"
        f"Distribution: Opening={opening_cnt*100/max(1,written):.1f}%, "
        f"Middlegame={mid_cnt*100/max(1,written):.1f}%, "
        f"Endgame={end_cnt*100/max(1,written):.1f}%, "
        f"WhiteToMove={white_cnt*100/max(1,written):.1f}%, "
        f"ForcedMates={mate_written:,}"
    )


if __name__ == "__main__":
    main()

#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Stream 3M shuffled Stockfish positions (Opening + Middlegame + Endgame)
# from Hugging Face `Lichess/fishnet-evals` (~80-120MB range-read, NOT 415GB!)
# and train ChessKit HalfKA NNUE on Apple Silicon MPS.
#
# Usage:
#   caffeinate -i ./Training/train_from_lichess.sh
#   COUNT=5000000 EPOCHS=25 caffeinate -i ./Training/train_from_lichess.sh
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CHESSKIT_DIR="${ROOT_DIR}/ChessKit"
TRAINING_DIR="${ROOT_DIR}/Training"
BIN_FILE="${TRAINING_DIR}/lichess_sf.bin"
NNUE_OUT="${CHESSKIT_DIR}/Sources/ChessEngine/Resources/chess.nnue"

COUNT="${COUNT:-5000000}"
EPOCHS="${EPOCHS:-20}"
BATCH_SIZE="${BATCH_SIZE:-4096}"
LR="${LR:-3e-3}"

# Chọn Python có torch + numpy
if [[ -x "${TRAINING_DIR}/.venv/bin/python3" ]]; then
    PYTHON_BIN="${TRAINING_DIR}/.venv/bin/python3"
else
    PYTHON_BIN="$(command -v python3)"
fi

if [[ ! -s "${BIN_FILE}" || "${FORCE_DOWNLOAD:-0}" == "1" ]]; then
    echo "=== Bước 1/3: Stream ${COUNT} thế cờ Stockfish cân bằng (Khai/Trung/Tàn cuộc) từ Lichess/fishnet-evals ==="
    "${PYTHON_BIN}" -c "import datasets" >/dev/null 2>&1 || \
        "${PYTHON_BIN}" -m pip install -q datasets
    "${PYTHON_BIN}" "${TRAINING_DIR}/import_lichess_evals.py" \
        --count "${COUNT}" \
        --out "${BIN_FILE}"
else
    echo "=== Bước 1/3: Đã có sẵn ${BIN_FILE} — bỏ qua bước tải (dùng FORCE_DOWNLOAD=1 để tải lại) ==="
fi

echo ""
echo "=== Bước 2/3: Train HalfKA NNUE trên Apple Silicon MPS (hybrid WDL + SmoothL1, Cosine LR) ==="
(cd "${ROOT_DIR}" && "${PYTHON_BIN}" "${TRAINING_DIR}/train_nnue.py" \
    --data "${BIN_FILE}" \
    --out "${NNUE_OUT}" \
    --epochs "${EPOCHS}" \
    --batch-size "${BATCH_SIZE}" \
    --lr "${LR}" \
    --wdl-lambda 1.0)

echo ""
echo "=== Bước 3/3: Kiểm chứng chesstool bench với chess.nnue mới ==="
(cd "${CHESSKIT_DIR}" && swift run -c release chesstool bench --time 1000)

echo ""
echo "HOÀN TẤT! Trọng số NNUE mới đã lưu tại: ${NNUE_OUT}"

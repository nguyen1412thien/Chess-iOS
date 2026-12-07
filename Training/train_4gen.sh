#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# ChessKit HalfKA NNUE Training Pipeline (4 Generations: Gen 1 -> Gen 4)
# Usage:
#   ./Training/train_4gen.sh          # Chạy full 4 thế hệ (Gen 1 -> Gen 4)
#   ./Training/train_4gen.sh smoke    # Chạy test nhanh pipeline (~1-2 phút)
#   THREADS=8 ./Training/train_4gen.sh
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CHESSKIT_DIR="${ROOT_DIR}/ChessKit"
TRAINING_DIR="${ROOT_DIR}/Training"
CHECKPOINT_DIR="${TRAINING_DIR}/checkpoints"
NNUE_OUT="${CHESSKIT_DIR}/Sources/ChessEngine/Resources/chess.nnue"

MODE="${1:-full}"
THREADS="${THREADS:-$(sysctl -n hw.ncpu 2>/dev/null || echo 8)}"
BATCH_SIZE="${BATCH_SIZE:-4096}"

mkdir -p "${CHECKPOINT_DIR}"

log() {
    echo ""
    echo "================================================================================"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "================================================================================"
}

# 1. Tìm Python có sẵn torch + numpy (ưu tiên Training/.venv nếu có)
PYTHON_BIN=""
if [[ -x "${TRAINING_DIR}/.venv/bin/python3" ]]; then
    PYTHON_BIN="${TRAINING_DIR}/.venv/bin/python3"
elif python3 -c "import torch, numpy" >/dev/null 2>&1; then
    PYTHON_BIN="$(command -v python3)"
else
    log "Chưa thấy torch/numpy — đang tạo venv tại Training/.venv và cài đặt..."
    python3 -m venv "${TRAINING_DIR}/.venv"
    PYTHON_BIN="${TRAINING_DIR}/.venv/bin/python3"
    "${PYTHON_BIN}" -m pip install --upgrade pip
    "${PYTHON_BIN}" -m pip install torch numpy
fi

log "Cấu hình môi trường huấn luyện"
echo "Workspace : ${ROOT_DIR}"
echo "Mode      : ${MODE}"
echo "Threads   : ${THREADS}"
echo "Python    : ${PYTHON_BIN}"
"${PYTHON_BIN}" -c "import torch; print('PyTorch   :', torch.__version__, '| MPS available:', torch.backends.mps.is_available())"

run_gen() {
    local gen="$1"
    local games="$2"
    local depth="$3"
    local epochs="$4"
    local lr="$5"
    local run_selfplay="$6"
    local bin_file="${TRAINING_DIR}/gen${gen}.bin"

    log "GEN ${gen}: Bắt đầu (games=${games}, depth=${depth}, epochs=${epochs}, lr=${lr})"

    if [[ "${run_selfplay}" == "1" ]]; then
        log "GEN ${gen}: Chạy selfplay kiểm chứng thế hệ trước..."
        (cd "${CHESSKIT_DIR}" && swift run -c release chesstool selfplay --games 40 --nodes 20000 --threads "${THREADS}")
    fi

    if [[ -s "${bin_file}" && "${FORCE_DATAGEN:-0}" != "1" ]]; then
        log "GEN ${gen}: Đã có sẵn ${bin_file} — bỏ qua bước datagen (dùng FORCE_DATAGEN=1 để sinh lại)"
    else
        log "GEN ${gen}: Sinh dữ liệu (${games} ván, depth ${depth}, ${THREADS} luồng) -> ${bin_file}"
        (cd "${CHESSKIT_DIR}" && swift run -c release chesstool datagen \
            --games "${games}" \
            --depth "${depth}" \
            --threads "${THREADS}" \
            --out "${bin_file}")
    fi

    log "GEN ${gen}: Huấn luyện NNUE (${epochs} epochs, lr=${lr}, batch=${BATCH_SIZE})"
    (cd "${ROOT_DIR}" && "${PYTHON_BIN}" "${TRAINING_DIR}/train_nnue.py" \
        --data "${bin_file}" \
        --out "${NNUE_OUT}" \
        --epochs "${epochs}" \
        --batch-size "${BATCH_SIZE}" \
        --lr "${lr}")

    cp "${NNUE_OUT}" "${CHECKPOINT_DIR}/chess_gen${gen}.nnue"
    echo "Đã lưu checkpoint: ${CHECKPOINT_DIR}/chess_gen${gen}.nnue"

    log "GEN ${gen}: Kiểm chứng chesstool bench với chess.nnue mới"
    (cd "${CHESSKIT_DIR}" && swift run -c release chesstool bench --time 1000)
}

if [[ "${MODE}" == "smoke" ]]; then
    log "CHẾ ĐỘ SMOKE TEST (kiểm tra nhanh toàn bộ pipeline)"
    run_gen 0 20 5 2 1e-3 0
    rm -f "${TRAINING_DIR}/gen0.bin" "${CHECKPOINT_DIR}/chess_gen0.nnue"
    log "SMOKE TEST THÀNH CÔNG! Bạn có thể chạy full 4 gen bằng: ./Training/train_4gen.sh"
    exit 0
fi

# Full 4 Generations: Gen 1 -> Gen 2 -> Gen 3 -> Gen 4
#         Gen  Games  Depth  Epochs  LR      Selfplay?
run_gen    1   2000    6      20     1e-3    0
run_gen    2   4000    8      25     7e-4    1
run_gen    3   5000   10      30     5e-4    1
run_gen    4   6000   12      35     3e-4    1

log "HOÀN TẤT 4 THẾ HỆ NNUE (GEN 1 -> GEN 4)!"
echo "Trọng số cuối cùng : ${NNUE_OUT}"
echo "Checkpoints        : ${CHECKPOINT_DIR}/chess_gen{1..4}.nnue"
echo "Chạy lại Xcode Release build để đóng gói chess.nnue mới lên iPhone 13."

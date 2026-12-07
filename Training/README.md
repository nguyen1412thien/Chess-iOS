# Huấn luyện NNUE cho ChessKit lên 3000+ Elo trên Mac

## Yêu cầu
- Xcode 16+ (Swift 6.0)
- Python 3.10+ với PyTorch (`pip install torch numpy`) hỗ trợ Apple Silicon GPU (`mps`).

## Vòng lặp 3 thế hệ (Gen 1 → Gen 2 → Gen 3)

### Gen 1: Sinh dữ liệu từ ClassicalEvaluator (depth 6) & Train
```bash
cd ChessKit
swift run -c release chesstool datagen --games 2000 --depth 6 --threads 8 --out ../Training/gen1.bin
cd ..
python3 Training/train_nnue.py --data Training/gen1.bin --out ChessKit/Sources/ChessEngine/Resources/chess.nnue --epochs 20
```

### Gen 2: Tự đấu kiểm chứng + Sinh dữ liệu sâu hơn bằng NNUE Gen 1 (depth 8)
```bash
cd ChessKit
swift run -c release chesstool selfplay --games 40 --nodes 20000 --threads 4
swift run -c release chesstool datagen --games 4000 --depth 8 --threads 8 --out ../Training/gen2.bin
cd ..
python3 Training/train_nnue.py --data Training/gen2.bin --out ChessKit/Sources/ChessEngine/Resources/chess.nnue --epochs 25 --lr 7e-4
```

### Gen 3: Tinh chỉnh sâu (depth 10) & Xuất trọng số vào Bundle
```bash
cd ChessKit
swift run -c release chesstool datagen --games 5000 --depth 10 --threads 8 --out ../Training/gen3.bin
cd ..
python3 Training/train_nnue.py --data Training/gen3.bin --out ChessKit/Sources/ChessEngine/Resources/chess.nnue --epochs 30 --lr 5e-4
```

Sau khi tạo `ChessKit/Sources/ChessEngine/Resources/chess.nnue`, `DefaultEvaluator` trong `ChessEngine` sẽ tự động nạp `chess.nnue` từ `Bundle.module` trên cả macOS lẫn iOS.

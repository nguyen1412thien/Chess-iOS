# Kiến trúc thư mục — Chess-iOS

Target dùng `PBXFileSystemSynchronizedRootGroup` trỏ vào `Chess-iOS/`: mọi file trong thư mục
này tự động vào target, **không cần sửa `project.pbxproj`** khi thêm/di chuyển file.

```
Chess-iOS/
├── App/                  Entry point (@main)
├── Core/                 Logic thuần, không phụ thuộc UI (chỉ Foundation)
│   ├── Models/           Piece, Side, Move, GameMode
│   ├── Rules/            ChessEngine (+MoveGen, +Notation, +FEN, +DrawRules)
│   └── AI/               ChessAI + ChessSearch (+FastBoard, +MoveGeneration,
│                         +Evaluation, +AlphaBeta, +OpeningBook, +RootSearch)
├── Features/             Mỗi tính năng một thư mục
│   ├── Match/
│   │   ├── Views/        MatchView (+MainMenu, +GameScreen, +Toolbar, +GameOver), PromotionPickerOverlay
│   │   ├── ViewModel/    GameViewModel (+Lifecycle, +Replay, +Coach, +Saves, +PvPRoom, +PvPSync)
│   │   ├── Components/   MatchClockView, MatchMenuView
│   │   └── Board/        Chess2DBoardView, Chess2DBoardScene (+...)
│   ├── Coach/            ChessCoach, CoachChatSheet, ChatMessage
│   ├── History/          MoveHistorySheet, ReplayControls
│   ├── PvP/              PvPService, PvPRoomModels, PvPLobbySheet
│   ├── Saves/            SavedGame, SavedGamesSheet
│   ├── Setup/            AISettings, AISetupSheet
│   └── Settings/         SettingsSheet
├── Shared/               Dùng chung giữa các feature
│   ├── Audio/            SoundManager, AudioPlayback, CheckVoice
│   ├── Theme/            WoodTheme, ThemeBackdropView
│   ├── Resources/        AssetLoader
│   └── UI/               ChessGlass, GlassModeSegmentedControl
└── Resources/            Assets.xcassets, Audio/ (bundle resources)

Config/                   Chess-Info.plist
Docs/                     Tài liệu kỹ thuật
```

## Quy tắc
- File Swift mục tiêu ≤ ~400 dòng. Type lớn tách bằng `extension` theo trách nhiệm,
  đặt tên `Type+Responsibility.swift`, cùng thư mục với type gốc.
- Stored properties chỉ nằm trong file gốc của type.
- Thành viên dùng chéo giữa các file extension để mức `internal` (không `private`).
- `Core/` chỉ import `Foundation` (không import SwiftUI/UIKit/SpriteKit).
- Thêm tài nguyên: đặt trong `Resources/`; tên file phải duy nhất trong toàn bundle
  (synchronized group copy phẳng vào bundle root).

# Multi-Agent System (Windows + WSL2)

**Claude Code + tmux によるマルチエージェント並列開発プラットフォーム — Windows + WSL2 最適化版**

コマンド1つで複数のAIエージェントが並列稼働し、タスクを分散処理します。

```
      あなた
        │
   [ MISSION CONTROL ]  ← 命令を受け、即座に委譲
        │
   [ COMMANDER ]         ← タスク分配・品質管理・ダッシュボード更新
     /  |  \  \
    C1  C2  C3  [NAV]   ← 3体のワーカー + 1体の参謀
```

---

## 特徴

- **並列実行**: 1つの命令で最大3体のクルーが同時作業
- **ノンブロッキング**: 司令室は即座に委譲し、次の命令をすぐ出せる
- **連携コストゼロ**: エージェント間通信はYAMLファイル。APIコール不要
- **完全な透明性**: 全エージェントがtmuxペインで動作。ブラックボックスなし
- **プロジェクト独立**: キュー/状態はプロジェクト側に保存。切り替え・同時稼働自由
- **既存ルール尊重**: プロジェクトの `CLAUDE.md`, `AGENTS.md`, `.cursorrules` 等を自動検知し最優先で適用

---

## アーキテクチャ

### 階層構造

| エージェント | 役割 | 数 |
|-------------|------|-----|
| Mission Control | 総司令 - あなたの命令を受ける | 1 |
| Commander | 管理者 - タスク分配・QC・ダッシュボード管理 | 1 |
| Crew | ワーカー - 実装タスクを並列実行 | 3 |
| Navigator | 参謀 - 分析・設計・評価など高度な思考タスク | 1 |

### 司令塔方式

このシステムは**司令塔**と**プロジェクト**を分離しています。

```
~/multi-agent/              ← 司令塔（1箇所に固定）
  ├── scripts/              ← ユーティリティ
  ├── instructions/         ← エージェント指示書
  ├── lib/                  ← 共有ライブラリ
  └── config/               ← デフォルト設定

~/my-app/                   ← プロジェクト（どこでもOK）
  ├── src/                  ← あなたのコード
  ├── CLAUDE.md             ← プロジェクトのコーディングルール（あれば）
  ├── package.json
  └── .multi-agent/         ← 自動生成されるキュー・状態管理
       ├── env.sh           ← パス・セッション名情報
       ├── CLAUDE.md        ← エージェント協調プロトコル（プロジェクト固有にカスタム可）
       ├── settings.yaml    ← Crew数・モデル設定（プロジェクト固有）
       ├── dashboard.md     ← リアルタイムダッシュボード
       ├── queue/inbox/     ← エージェント間メールボックス
       ├── queue/tasks/     ← タスク割当
       └── queue/reports/   ← 完了報告
```

**メリット**:
- プロジェクトごとにキューが独立
- プロジェクトを切り替えても前の状態が残る
- 複数プロジェクトの同時稼働が可能
- `.multi-agent/` は `.gitignore` に自動追加

### プロジェクトルールの自動検知

起動時に、プロジェクト内の以下のコーディングルールファイルを自動検知します:

| ファイル | 対応ツール |
|----------|-----------|
| `CLAUDE.md` | Claude Code |
| `AGENTS.md` / `AGENTS.yaml` | OpenAI Codex |
| `.cursorrules` / `.cursorignore` | Cursor |
| `.clinerules` | Cline |
| `.windsurfrules` | Windsurf |
| `copilot-instructions.md` | GitHub Copilot |
| `.github/copilot-instructions.md` | GitHub Copilot |
| `CONVENTIONS.md` / `CONTRIBUTING.md` | 汎用 |
| `.editorconfig` | エディタ共通 |
| `.aiexclude` | AI除外指定 |

検知されたルールは全エージェントに「最優先で従え」と伝達されます。
ルールの優先順位:

1. **プロジェクトのコーディングルール**（最優先）
2. タスク固有の指示（acceptance_criteria）
3. マルチエージェント協調プロトコル（`.multi-agent/CLAUDE.md`）

### 通信方式

エージェント間はYAMLファイルで通信します。APIコールは実際の作業にのみ使用。

```
Commander がタスクを書く → .multi-agent/queue/tasks/crew1.yaml
    ↓
inbox_write.sh で通知   → .multi-agent/queue/inbox/crew1.yaml
    ↓
inbox_watcher.sh が検知 → tmux send-keys でnudge
    ↓
Crew が自分のinboxを読んで作業開始
```

---

## クイックスタート

### 必要環境

| 要件 | 説明 |
|------|------|
| WSL2 + Ubuntu | 推奨ディストリビューション（`wsl --install -d Ubuntu`） |
| Windows Terminal | 推奨ターミナル（Microsoft Store からインストール） |
| tmux | `sudo apt-get install tmux` |
| Python 3.9+ | `sudo apt-get install python3 python3-venv` |
| Node.js | `sudo apt-get install nodejs npm`（または nvm 推奨） |
| Claude Code CLI | `npm install -g @anthropic-ai/claude-code` |

### 初回セットアップ

```bash
# 1. クローン（WSL2 内で実行）
git clone <repo-url> ~/multi-agent
cd ~/multi-agent

# 2. セットアップ（依存関係のインストール）
./setup.sh

# 3. Claude Code CLI の認証（初回のみ）
claude --dangerously-skip-permissions
#   → ブラウザでログイン → Bypass Permissions を承認 → /exit
```

> **WSL2 Tips**: `claude` の認証時にブラウザが自動で開かない場合は、
> 表示されたURLをWindows側ブラウザにコピー＆ペーストしてください。

### 起動

```bash
# プロジェクトを指定して起動
./start.sh ~/my-app

# クリーンスタート（キューをリセット）
./start.sh ~/my-app --clean

# セットアップのみ（Claude起動なし）
./start.sh ~/my-app --setup
```

起動時の出力例:

```
  Project:  my-app (/home/you/my-app)
  Base:     /home/you/multi-agent
  Work:     /home/you/my-app/.multi-agent
  Sessions: control-my-app / station-my-app

  Project rules found: CLAUDE.md .editorconfig
```

### 接続

```bash
# 司令室に接続（ここで命令を出す）
tmux attach -t control-myapp

# 全エージェントの作業を見る
tmux attach -t station-myapp

# アクティブなセッション一覧
tmux ls
```

セッション名はプロジェクト名から自動生成されます（`control-{project}` / `station-{project}`）。

### 停止

```bash
# 特定プロジェクトを停止
make stop PROJECT=~/my-app

# 全プロジェクトを一括停止
make stop-all
```

### 複数プロジェクトの同時稼働

```bash
# プロジェクトA を起動
./start.sh ~/app-a
# → control-app-a / station-app-a

# プロジェクトB も同時に起動（セッション名が異なるので共存）
./start.sh ~/app-b
# → control-app-b / station-app-b

# 一覧確認
make list
```

各プロジェクトの状態は `.multi-agent/` に独立保存。停止・再開しても前の状態が残ります。

### プロジェクトごとのカスタマイズ

初回起動時に `.multi-agent/settings.yaml` と `.multi-agent/CLAUDE.md` がコピーされます。
プロジェクトごとに Crew の数やモデルを変えたい場合は、そちらを編集してください。

```bash
# 例: プロジェクトBはCrew5体に増やす
vim ~/app-b/.multi-agent/settings.yaml
```

---

## 使い方

### Step 1: 司令室に接続

```bash
tmux attach -t control-myapp
```

### Step 2: 命令を出す

Mission Control に自然言語で命令を出すだけ：

```
JavaScriptフレームワーク上位3つを調査して比較表を作成せよ
```

Mission Control は：
1. 命令をYAMLに構造化
2. Commander に通知
3. あなたに即座に制御を返す

### Step 3: 進捗を確認

`.multi-agent/dashboard.md` を開いてリアルタイム状況を確認：

```markdown
## Task Progress
| Agent | Task | Status |
|-------|------|--------|
| crew1 | React調査 | 実行中 |
| crew2 | Vue調査 | 実行中 |
| crew3 | Angular調査 | 完了 |
```

---

## ディレクトリ構成

```
multi-agent/                    ← 司令塔（git管理）
├── CLAUDE.md                   # エージェント協調プロトコル（デフォルト）
├── Makefile                    # 便利コマンド
├── README.md                   # このファイル
├── setup.sh                    # 初回セットアップ
├── start.sh                    # 起動スクリプト
├── config/
│   └── settings.yaml           # エージェント設定（デフォルト）
├── instructions/               # 各エージェントの指示書
│   ├── mission-control.md
│   ├── commander.md
│   ├── crew.md
│   └── navigator.md
├── scripts/                    # ユーティリティスクリプト
│   ├── agent_status.sh
│   ├── inbox_write.sh
│   └── inbox_watcher.sh
├── lib/                        # 共有ライブラリ
│   ├── agent_status.sh
│   └── find_workdir.sh
└── templates/
    └── context_template.md

~/my-app/.multi-agent/          ← プロジェクト側（自動生成）
├── env.sh                      # パス・セッション名情報
├── CLAUDE.md                   # エージェント協調プロトコル（プロジェクト固有）
├── settings.yaml               # エージェント設定（プロジェクト固有）
├── dashboard.md                # リアルタイムダッシュボード
├── logs/                       # ログ
└── queue/
    ├── control_to_commander.yaml
    ├── inbox/                  # エージェント間メールボックス
    ├── tasks/                  # タスク割当
    └── reports/                # 完了報告
```

---

## ファイルの流れ

```
あなた → Mission Control に命令

Mission Control:
  .multi-agent/queue/control_to_commander.yaml ← 命令を書く
  inbox_write.sh commander                      ← Commander に通知

Commander:
  .multi-agent/queue/tasks/crew1.yaml ← タスク割当
  .multi-agent/queue/tasks/crew2.yaml ← タスク割当
  inbox_write.sh crew1                ← 通知
  inbox_write.sh crew2                ← 通知

Crew:
  (プロジェクトのコーディングルールに従ってタスク実行)
  .multi-agent/queue/reports/crew1_report.yaml ← 結果報告
  inbox_write.sh commander                      ← Commander に通知

Commander:
  .multi-agent/dashboard.md ← 進捗更新
```

---

## カスタマイズ

### Crew の数を変更

`.multi-agent/settings.yaml` の `agents` セクションを編集して増減できます。
`start.sh` は settings.yaml からエージェント構成を動的に読み取ります。

### タスクルーティング（Bloom's Taxonomy）

| レベル | 内容 | ルーティング先 |
|--------|------|---------------|
| L1-L3 | 記憶・理解・応用 | Crew（並列） |
| L4-L6 | 分析・評価・創造 | Navigator |

---

## Makeコマンド

| コマンド | 説明 |
|----------|------|
| `make setup` | 初回セットアップ |
| `make start PROJECT=~/my-app` | エージェント起動 |
| `make start-clean PROJECT=~/my-app` | キューリセット + 起動 |
| `make stop PROJECT=~/my-app` | 特定プロジェクト停止 |
| `make stop-all` | 全プロジェクト一括停止 |
| `make status` | エージェント状態確認 |
| `make list` | アクティブセッション一覧 |

---

## トラブルシューティング

| 症状 | 対処 |
|------|------|
| `tmux: command not found` | `sudo apt-get install tmux` |
| Claude CLIが見つからない | `npm install -g @anthropic-ai/claude-code` |
| エージェントが反応しない | `tmux attach -t station-{project}` で状態確認 |
| inbox_watcherが動かない | `sudo apt-get install inotify-tools` |
| inotify watch数の上限エラー | `echo 'fs.inotify.max_user_watches=524288' \| sudo tee -a /etc/sysctl.conf && sudo sysctl -p` |
| セッションが残っている | `make stop-all` で全停止 |
| `.multi-agent/` が見つからない | `./start.sh <project>` で自動生成される |
| プロジェクトルールが無視される | `CLAUDE.md` 等がプロジェクトルートにあるか確認 |
| WSL2でブラウザが開かない | `claude` 認証時に表示されるURLをWindows側ブラウザにコピー |
| Windows Terminal でフォントが崩れる | 設定 → プロファイル → フォントで等幅フォント（Cascadia Code等）を指定 |

---

## 設計思想

### なぜ司令塔方式なのか

- **プロジェクト独立**: キュー/状態がプロジェクトに紐づくので切り替え自由
- **同時稼働**: セッション名にプロジェクト名を含めるので複数プロジェクト共存可能
- **司令塔は不変**: スクリプトや指示書を一元管理。アップデートが楽
- **状態保全**: `make stop` してもプロジェクトの `.multi-agent/` は残る

### なぜプロジェクトルールを最優先にするのか

マルチエージェントシステムは**コードの書き方を決めるべきではない**。
プロジェクトには既にコーディング規約やアーキテクチャの方針があり、
他のAIコーディングツール（Cursor, Copilot, Cline等）のルールファイルも含め、
それらを尊重するのが正しい。このシステムが定義するのは
エージェント間の「協調の仕方」だけ。

### なぜYAMLファイル通信なのか

| 直接メッセージの問題 | YAMLの解決策 |
|---------------------|-------------|
| クラッシュでメッセージ消失 | ファイルは再起動後も残る |
| ポーリングでAPI浪費 | inotifywait はイベント駆動 |
| デバッグが困難 | YAMLファイルを開けば履歴が見える |

---

## クレジット

[multi-agent-shogun](https://github.com/yohey-w/multi-agent-shogun) にインスパイアされたボイラープレートです。

## ライセンス

MIT License

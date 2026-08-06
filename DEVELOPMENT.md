# Conductor Oracle 開發與發布流程

本 fork 將 Oracle 作為 Conductor Server 的資料庫實作，並固定以 Conductor OSS
`v3.21.3` 為上游基線。日常開發與發布均以長期分支 `v3.21.3-oracle` 為準。

## 版本基線

| 項目 | 固定值 |
| --- | --- |
| Upstream repository | `https://github.com/conductor-oss/conductor.git` |
| Upstream tag | `v3.21.3` |
| Upstream commit | `9da6a4ebdbd76f0b095aed2c26dad5a02b4ae795` |
| 長期基底分支 | `v3.21.3-oracle` |
| 開發版本 | `3.21.3-oracle-SNAPSHOT` |
| Release tag | `v3.21.3-oracle.N`，其中 `N` 為遞增整數 |

官方 `v3.21.3` commit 已由遠端 tag 核對。以下指令可再次驗證本分支確實包含該基線：

```bash
git merge-base --is-ancestor \
  9da6a4ebdbd76f0b095aed2c26dad5a02b4ae795 \
  v3.21.3-oracle
git log --oneline \
  9da6a4ebdbd76f0b095aed2c26dad5a02b4ae795..v3.21.3-oracle
```

`v3.21.3-oracle` 是固定在 3.21.3 系列上的 Oracle 維護線，不直接 merge
upstream `main`。若要引用上游修正，應逐筆 cherry-pick、補測試並記錄於
`CHANGELOG.md`；若未來升級 Conductor 基線，另開如 `v3.22.0-oracle` 的新維護線。

## 分支與 Pull Request

1. 從最新的 `v3.21.3-oracle` 建立短期分支，例如 `feature/...`、`fix/...` 或
   `chore/...`。
2. 開發期間只提交與該需求相關的變更；Oracle schema 已發布的 migration 不得修改，
   後續 schema 變更須新增下一個 Flyway migration（目前下一版為 `V9__...sql`）。
3. 執行下方的本機檢查後，以 Pull Request 合併回 `v3.21.3-oracle`。
4. CI 的 `Oracle server` job 必須成功才能合併。
5. 建議使用 squash merge，讓 Oracle patch stack 容易稽核或移植到下一個上游基線。

GitHub repository 應將 `v3.21.3-oracle` 設為 default branch，並對它啟用 branch
protection：禁止 force push、要求 Pull Request、至少一位 reviewer，以及要求
`Oracle server` status check。

## 本機環境

- JDK 17
- Docker（執行 Oracle Testcontainers 與完整本機環境時需要）
- Gradle 8.5 不需另行安裝，使用 repository 內的 Gradle Wrapper

第一次執行會下載 Gradle、Maven dependencies 與 Oracle container image。
Oracle tests 目前使用 `conductorboot/oracle:11g-xe`（Linux AMD64）；GitHub-hosted
Ubuntu runner 可直接執行，Apple Silicon 本機則需要 Docker 的 AMD64 emulation。
完整開發環境使用 Oracle XE 21.3，因此升級或替換 test image 時，必須特別驗證兩個
Oracle 版本的 schema migration 與 DAO 行為。

```bash
# 格式化程式碼
./gradlew spotlessApply

# 合併前的主要檢查；Oracle 測試可能需要數分鐘啟動 container
./gradlew spotlessCheck \
  :conductor-oracle-persistence:test \
  :conductor-server:bootJar \
  --no-daemon
```

只修改文件時可不執行 Oracle integration tests；所有 Java、SQL migration、資料存取、
queue、archive 或 Elasticsearch 行為變更都必須執行完整主要檢查。

## 啟動 Oracle 開發環境

```bash
docker compose -f docker/docker-compose-oracle.yaml up --build
```

服務啟動後：

- UI：<http://localhost:5000>
- API：<http://localhost:8080>
- Health check：<http://localhost:8080/health>
- Elasticsearch（host port）：<http://localhost:9201>
- Oracle（host port）：`localhost:1521/CONDUCTOR`

停止服務使用：

```bash
docker compose -f docker/docker-compose-oracle.yaml down
```

只有在確定要刪除本機 Oracle 與 Elasticsearch 開發資料時，才加上 `--volumes`。

## 建立 Release

既有 release tags 為 `v3.21.3-oracle.1`、`.2`、`.3`，因此下一版應由
`v3.21.3-oracle.4` 開始。已發布的 tag 不得移動或覆寫；若發布失敗且 source commit
有變更，使用下一個遞增編號。

1. 確認預定 commit 已合併到 `v3.21.3-oracle` 且 CI 成功。
2. 更新 `CHANGELOG.md`，把 `Unreleased` 內容整理到新版本。
3. 在乾淨的 working tree 本機重建一次 release assets：

   ```bash
   bash scripts/build-release.sh v3.21.3-oracle.4
   ```

4. 建立 annotated tag，並只推送該 tag：

   ```bash
   git tag -a v3.21.3-oracle.4 -m "Conductor v3.21.3 Oracle release 4"
   git push origin v3.21.3-oracle.4
   ```

5. `.github/workflows/release.yml` 會重新執行格式、Oracle tests 與 server packaging，
   然後建立 GitHub Release 並附上：

   - `conductor-server-3.21.3-oracle.4-boot.jar`
   - 同名 `.sha256` checksum
   - `release-manifest.txt`（release、上游基線與 source commit）

Release workflow 只使用 repository 內建的 `GITHUB_TOKEN`，不需要 Sonatype 或簽章密鑰。
CI run 中的 JAR 只供短期驗證；正式交付一律以 GitHub Release 上的 immutable tag asset
與 SHA-256 為準。

## 維護上游來源

若本機尚未設定 upstream remote：

```bash
git remote add upstream https://github.com/conductor-oss/conductor.git
git fetch upstream tag v3.21.3
```

評估上游修正時，先建立獨立分支並明確指定 commit：

```bash
git switch v3.21.3-oracle
git switch -c fix/backport-<topic>
git cherry-pick -x <upstream-commit>
```

`-x` 會在 commit message 留下來源 SHA，方便後續追蹤。若修正與 Oracle patch 衝突，
應在 Pull Request 說明取捨及回歸測試，不要用整體 merge 掩蓋差異。

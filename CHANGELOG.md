# Changelog

本檔記錄 `v3.21.3-oracle` 維護線相對於 Conductor OSS `v3.21.3` 的變更。

## Unreleased

- 建立 Oracle 維護線的開發、CI 與 GitHub Release 流程。
- 將預設開發版本設為 `3.21.3-oracle-SNAPSHOT`。
- 修正 Oracle tests 與 Flyway 10.x 不相容的初始化 API、migration 路徑及
  Testcontainers image 相容性宣告。

## v3.21.3-oracle.3 - 2024-09-19

- 新增 archive listener 的第二階段延遲設定。
- 修正程式碼格式檢查。

## v3.21.3-oracle.2 - 2024-08-15

- Elasticsearch 停用 index management 時仍指定 index 名稱。

## v3.21.3-oracle.1 - 2024-08-14

- 新增 Oracle persistence module、Flyway migrations 與 DAO tests。
- 新增 Oracle、Redis 與 Elasticsearch 的 Docker Compose 開發環境。
- 將 Oracle persistence 納入 server runtime。
- 新增 workflow archive 行為及設定。
- 升級 Redisson 並調整 Redis lock 設定。

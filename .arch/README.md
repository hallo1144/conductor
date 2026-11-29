# Conductor（Oracle fork）架構文件

依據 commit `4fe7863a0e338ec4fecc98b155cc7b1556676eb4` 的原始碼產生；設定以 `docker/server/config/config-oracle.properties` 為準。
所有 HTML 都是單檔、可離線開啟；節點可點開看說明與對應原始碼行號。

## 圖表索引

| 圖 | 用途 |
| --- | --- |
| [系統架構總覽](./architecture.html) | 高層次元件與 Oracle / Redis / ES 的關係 |
| [C4 Level 2：容器圖](./c4-l2-containers.html) | Conductor 系統的容器、外部使用者與資料庫 |
| [C4 Level 3：Conductor Server 元件圖](./c4-l3-components.html) | sub workflow 啟動路徑上的元件（Reconciler、Executor、Decider、SubWorkflow、DAO） |
| [Sub workflow 重複啟動流程圖](./subworkflow-duplicate-flow.html) | 重複啟動的兩條路徑與缺口位置 |
| [Workflow 生命週期說明頁](./workflow-lifecycle.html) | 狀態轉換、各狀態的資料寫入、成功執行的時序、時間參數 |
| [Workflow 狀態圖（單張）](./workflow-status.html) | 只有狀態機的獨立版本 |

---

## Sub workflow 重複觸發分析

### 結論

**Reconciler（WorkflowReconciler / WorkflowSweeper）的 decide 邏輯本身沒有錯**。它和 API、Worker 回報走同一個 `WorkflowExecutorOps.decide(id)`，沒有另外啟動 sub workflow 的程式碼。

真正的缺口在 `WorkflowExecutorOps.scheduleTask`：
它呼叫 `createTasks` 後**沒有使用回傳值**，對清單內所有 SUB_WORKFLOW task 都呼叫 `SubWorkflow.start()`。
Oracle 的 `task_scheduled` 唯一鍵雖然擋下了重複的 task 列，但擋不住第二個 sub workflow 被啟動。

這個缺口只在**兩個 parent decide 同時執行**時觸發，Reconciler 是最常見的「第二個觸發者」。
另有一條**重試路徑**（同名 TaskDef 的 timeout / retry）也會產生看起來像重複的 sub workflow。

詳見 [流程圖](./subworkflow-duplicate-flow.html) 與 [C4 Level 3](./c4-l3-components.html)。

### SUB_WORKFLOW 在這個版本怎麼被啟動

1. `DeciderService.decide` 透過 `SubWorkflowTaskMapper` 產生一個 `SCHEDULED` 的 SUB_WORKFLOW task（`DeciderService.java:217-255`、`SubWorkflowTaskMapper.java:55-88`）。
2. `WorkflowExecutorOps.decide` 用 `dedupAndAddTasks` 去重，但只比對**記憶體中**已載入的 task（`WorkflowExecutorOps.java:1221-1240`）。
3. `scheduleTask` 呼叫 `executionDAOFacade.createTasks(tasks)`，接著對 `tasks`（不是 createTasks 的回傳值）裡的同步系統任務呼叫 `start()`，再 `updateTask(task)`（`WorkflowExecutorOps.java:1491-1531`）。
4. SubWorkflow 是**同步**系統任務（`isAsync()` 沒有覆寫，預設 false；commit `3d287a44f` "Make sub workflow task sync"），所以 `start()` 在 parent 的 decide 內、持有 parent 鎖時執行；它直接呼叫 `startWorkflow`，並在同一執行緒跑 sub 的第一次 decide（`SubWorkflow.java:47-111`）。
5. 之後每次 parent decide，DeciderService 會把未完成的 SUB_WORKFLOW 放回清單（`DeciderService.java:168-174`），但因 task 已在記憶體中，只會呼叫 `execute()` 檢查 sub 狀態，不會再 `start()`（`WorkflowExecutorOps.java:1075-1087`）。

### 路徑 A：並發 decide（主要懷疑）

| 步驟 | 執行緒 1 | 執行緒 2（常是 Sweeper） |
| --- | --- | --- |
| 1 | 取得 parent 鎖，載入 parent（沒有 SUB task） | 鎖失效，也進入 decide，載入同一份舊狀態 |
| 2 | Decider 產生 SUB task（taskId = T1） | Decider 產生 SUB task（taskId = T2，同 ref、同 retryCount） |
| 3 | `createTasks`：寫入 `task_scheduled` 成功 | `createTasks`：`task_scheduled` 已存在 → 跳過，不寫 task |
| 4 | `start()` → 啟動 sub S1（parentWorkflowTaskId = T1） | **仍然 `start()`** → 啟動 sub S2（parentWorkflowTaskId = T2） |
| 5 | `updateTask(T1)` | `updateTask(T2)`：UPDATE 0 列 → **INSERT**，並寫 `workflow_to_task` |

結果：parent 有兩個同 `referenceTaskName`、同 `retryCount` 的 SUB_WORKFLOW task，兩個 sub 都在跑。
相關程式：`OracleExecutionDAO.java:117-152`（createTasks 去重）、`:831-862`（task_scheduled）、`:613-629` 與 `:725-752`（updateTask 的 UPSERT）。

**什麼情況下兩個 decide 會同時進入？**

- **鎖沒開**：server 預設 `application.properties` 是 `conductor.app.workflow-execution-lock-enabled=false`、`noop_lock`。`config-oracle.properties` 直到 commit `600849d57` 才加上 Redis 鎖。只要有任一實例用了沒開鎖的設定，就會並發。
- **鎖租期到期**：`lockLeaseTime` 預設 60s（`ConductorProperties.java:64`）。`RedisLock` 用 `tryLock(timeToTry, leaseTime)`，指定 leaseTime 時 Redisson 不會自動續約（`RedisLock.java:66-74`）。parent decide 內會同步跑 sub 的第一次 decide（巢狀 sub 會一路遞迴），加上 Oracle 連線池等待，超過 60s 時鎖會在 decide 進行中失效，`releaseLock` 的 `IllegalMonitorStateException` 也被吞掉（`RedisLock.java:76-84`），不會留下錯誤訊息。
- **Redis 錯誤且 `conductor.redis-lock.ignoreLockingExceptions=true`**：取鎖例外會被當成成功（`RedisLock.java:98-107`，預設 false）。

**Reconciler 為什麼常是第二個觸發者？**

- sub 若在 parent decide 內就同步完成，`completeWorkflow` 會呼叫 `expediteLazyWorkflowEvaluation(parent)`，以優先級 0、延遲 0 把 parent 推回 `_deciderQueue`（`WorkflowExecutorOps.java:556-564`、`:1808-1816`）。Reconciler 每 500ms pop 一次，會在 parent 的 decide 還沒結束時就去搶 parent 鎖。
- `WorkflowRepairService.verifyAndRepairWorkflowTasks` 處理 sub 時也會把 parent 補回 `_deciderQueue`（`WorkflowRepairService.java:116-120`）。
- 鎖有效時，這些搶鎖只會在 500ms `tryLock` 後失敗並延後 30s，不會出錯。所以問題的根源是「鎖失效 + scheduleTask 的缺口」，不是 Reconciler 本身。

### 路徑 B：重試語意（看起來像重複）

只有在**替 SUB_WORKFLOW task 的名稱註冊了同名 TaskDef** 時才會發生（沒有 TaskDef 時 `expectedRetryCount = 0`，也不做 timeout 檢查）：

- `TaskDef.retryCount` 預設 3（`TaskDef.java:65`）。sub FAILED / TIMED_OUT 時，parent 會依 retryCount 產生新的 SUB task（retryCount+1），再啟動新的 sub（`DeciderService.java:540-650`）。這是設計行為。
- `checkTaskTimeout` **不排除** asyncComplete 任務（`DeciderService.java:695-729`）。若 TaskDef 設了 `timeoutSeconds > 0` 且 `timeoutPolicy = RETRY`，sub 還在跑時 SUB task 就被標成 TIMED_OUT，然後重試開出新的 sub；**舊 sub 不會被取消**，兩個同時在跑。

### 附帶問題：TransientException 被吞掉

`SubWorkflow.start` 捕捉 `TransientException` 後只記 log，task 留在 `SCHEDULED` 且沒有 `subWorkflowId`（`SubWorkflow.java:95-100`）。之後 `execute()` 看到沒有 `subWorkflowId` 就直接返回，`WorkflowRepairService` 也不會修同步任務，parent 會**卡住**而不是重複。
若 `startWorkflow` 失敗後的 `removeWorkflow` 也失敗（`WorkflowExecutorOps.java:1883-1896`），會留下一個沒被 parent 記錄的孤兒 sub。

### 如何確認是哪一條路徑

1. 找出同一個 parent 底下的所有 sub：

   ```sql
   SELECT w.workflow_id,
          JSON_VALUE(w.json_data, '$.parentWorkflowTaskId') AS parent_task_id,
          JSON_VALUE(w.json_data, '$.status')               AS status,
          w.created_on
     FROM workflow w
    WHERE JSON_VALUE(w.json_data, '$.parentWorkflowId') = :parent_id
    ORDER BY w.created_on;
   ```

2. 比對這些 `parent_task_id` 的 task 內容與 `task_scheduled`：

   ```sql
   SELECT t.task_id,
          JSON_VALUE(t.json_data, '$.referenceTaskName') AS ref,
          JSON_VALUE(t.json_data, '$.retryCount')        AS retry_count,
          JSON_VALUE(t.json_data, '$.status')            AS status,
          s.task_key                                     AS scheduled_key
     FROM workflow_to_task wt
     JOIN task t ON t.task_id = wt.task_id
     LEFT JOIN task_scheduled s ON s.workflow_id = wt.workflow_id AND s.task_id = t.task_id
    WHERE wt.workflow_id = :parent_id
      AND JSON_VALUE(t.json_data, '$.taskType') = 'SUB_WORKFLOW';
   ```

3. 判讀：

| 觀察 | 判斷 |
| --- | --- |
| 兩個 SUB task 的 `ref` 與 `retry_count` 相同，其中一個 `scheduled_key` 為 NULL | **路徑 A**（並發 decide） |
| `retry_count` 不同，舊的是 TIMED_OUT 或 FAILED | **路徑 B**（重試） |
| 有 sub 的 `parent_task_id` 在 parent 的 task 中找不到 | 孤兒 sub（TransientException 路徑） |

4. 日誌：
   - 兩個 sub 的 `createTime` 相差幾毫秒到數秒、且來自不同執行緒（如 `sweeper-*` 與 `http-nio-*`）→ 路徑 A。
   - 搜尋 `Pushed workflow <parentId> to _deciderQueue for expedited evaluation`，看它是否落在第一個 sub 啟動之後、parent decide 結束之前。
   - 若有開 TRACE：`OracleExecutionDAO` 的 `Task already scheduled, skipping the run` 直接證明路徑 A 的第 3 步。
   - 確認每個 server 實例實際載入的設定：`conductor.app.workflow-execution-lock-enabled`、`conductor.workflow-execution-lock.type`。

### 修正建議（依優先順序）

1. **讓 scheduleTask 只啟動真正建立的 task**（根本修正，關掉路徑 A）：

   ```diff
   -            executionDAOFacade.createTasks(tasks);
   +            List<TaskModel> created = executionDAOFacade.createTasks(tasks);
   +            Set<String> createdIds =
   +                    created.stream().map(TaskModel::getTaskId).collect(Collectors.toSet());
   +            tasks = tasks.stream()
   +                    .filter(t -> createdIds.contains(t.getTaskId()))
   +                    .collect(Collectors.toList());
   ```

   位置：`WorkflowExecutorOps.java:1491-1492`。注意 `decide` 已把 `tasksToBeScheduled` 加進 `workflow.getTasks()`，被過濾掉的 task 也要從記憶體中的 workflow 移除，避免後續 `updateTasks` 把它寫回。修改前請先在 `WorkflowExecutorOps` 的單元測試中重現並發情境。

2. **確保所有實例都開 Redis 鎖**，並視 decide 耗時調高 `conductor.app.lock-lease-time`（預設 60s）。

3. **檢查 SUB_WORKFLOW 是否有同名 TaskDef**：若不需要重試，設 `retryCount: 0`；不要對 sub workflow task 設 `timeoutSeconds` 搭配 `RETRY`，改在 sub workflow 定義上設 `timeoutSeconds`。

4. （可選）在 `SubWorkflow.start` 前檢查同一 `parentWorkflowTaskId` 是否已有 sub，作為冪等保護。

### 未驗證的部分

- 以上是靜態程式分析，沒有實際重現；路徑 A 需要並發才會發生，請用上方 SQL 與日誌確認。
- 沒有檢查 UI 或外部系統是否重複呼叫 start API；若兩個 sub 的 `parent_task_id` 指向不同 parent，代表 parent 本身被重複啟動，與本分析無關。

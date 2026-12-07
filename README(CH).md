# 🧬 病毒檢測自動化分析管線 (Viral Detection Automated Workflow)

本專案是一套專為 **Illumina 短讀長定序資料（自動支援雙端 Paired-end 與單端 Single-end）**設計的自動化病毒檢測與物種分類分析管線（Pipeline）。透過整合環境依賴檢查、原始序列品質評估（FastQC）、低品質與接頭過濾（fastp）、清洗後品質複檢以及 Kraken2 病毒專用資料庫物種辨識，協助研究人員從原始 FASTQ 檔案一鍵產出完整的物種分類報告與結構化執行紀錄。

## 📋 目錄

* [分析流程架構](#-分析流程架構)
* [專案目錄結構](#-專案目錄結構)
* [環境需求與前置準備](#-環境需求與前置準備)
* [參數設定說明 (`config.sh`)](#-參數設定說明-configsh)
* [快速開始與執行方式](#-快速開始與執行方式)
* [輸出結果說明](#-輸出結果說明)
* [模組腳本總覽](#-模組腳本總覽)

## 🔄 分析流程架構

當執行主控腳本 `main.sh` 時，管線會自動建立標準目錄結構、啟動全程日誌紀錄，並針對 `01_Data_FASTQ/` 中的每個樣本依序執行以下五個核心步驟：

```mermaid
graph TD
    A[01_Data_FASTQ 原始序列] --> B(Step 1: check_env.sh 環境、資料庫與輸入資料檢查)
    B --> C{自動辨識單端 SE / 雙端 PE}
    C --> D(Step 2: qc_analysis.sh 原始資料 FastQC 品質評估)
    D --> E(Step 3: clean_data.sh fastp 品質過濾與接頭切除)
    E --> F(Step 4: qc_analysis.sh 清洗後資料 FastQC 複檢)
    F --> G(Step 5: kraken2.sh 病毒專用資料庫物種辨識)
    G --> H[產出 Kraken2 分類報告、樣本路徑清單與執行日誌]
```

1. **環境與資料庫檢查 (`check_env.sh`)**：確認 `fastp`、`fastqc`、`kraken2`、`unzip` 指令皆已安裝並加入系統 `PATH`，同時驗證 Kraken2 病毒資料庫索引檔（`taxo.k2d`）與 `01_Data_FASTQ/` 原始檔案是否就緒。
2. **單雙端智慧識別 (`main.sh`)**：自動掃描 `.fastq` 與 `.fq.gz` 檔案，依據檔名規則（如 `_R1_001`、`_R1` 與對應的 `_R2`）自動判斷為雙端（Paired-end）或單端（Single-end）樣本並分流處理。
3. **原始資料品質評估 (`qc_analysis.sh`)**：呼叫 `FastQC` 分析未處理前的原始序列品質，並自動解壓縮檢視 `summary.txt` 中的 `FAIL` 項目數量。
4. **品質過濾與接頭修剪 (`clean_data.sh`)**：使用 `fastp` 依據 `config.sh` 設定的品質門檻（`QUAL_PHRED=20`）與最短讀長（`MIN_LEN=50`）進行過濾；雙端模式會自動啟用 `--detect_adapter_for_pe` 偵測並切除接頭，同步輸出 HTML 過濾報告。
5. **清洗後品質複檢與 Kraken2 物種分類 (`qc_analysis.sh` & `kraken2.sh`)**：對清洗後的序列再次執行 `FastQC` 確認品質提升，隨後交由 `Kraken2` 比對病毒專用資料庫，輸出完整物種分類報表（`.txt`）。

## 📁 專案目錄結構

執行 `main.sh` 後，系統會自動初始化並維護以下標準化資料夾架構（所有核心程式碼統一存放於 `06_Code/` 目錄下）：

```text
Project_Root/
├── 01_Data_FASTQ/                        # [輸入] 放置原始 Illumina 定序檔 (.fastq / .fq.gz)
├── 02_QC/
│   ├── 02-1_raw/                         # [輸出] 原始序列的 FastQC 品質評估報告 (.html / .zip)
│   └── 02-2_clean/                       # [輸出] 清洗後序列的 FastQC 報告與 fastp HTML 統計報告
├── 03_Clean_FASTQ/                       # [輸出] 經 fastp 過濾後的乾淨序列 (*_cleaned.fastq)
├── 04_Kraken2_result/                    # [輸出] 各樣本的 Kraken2 病毒物種辨識報告 (*_report.txt)
├── 05_Report/
│   ├── 05-1_All_sample_location/         # [紀錄] 樣本名稱、單雙端類型與輸入/輸出路徑總表 (sample_inventory.txt)
│   ├── 05-2_Version_History/             # [紀錄] 執行當下的工具版本、資料庫路徑與核心數紀錄 (pipeline_version.txt)
│   └── 05-3_Logs/                        # [紀錄] 完整終端機執行過程日誌 (pipeline_execution_*.log)
└── 06_Code/                              # [程式] 核心自動化管線腳本
    ├── main.sh                           #        主控執行腳本（管線唯一入口）
    ├── config.sh                         #        全域參數與 Kraken2 資料庫路徑設定檔
    ├── check_env.sh                      #        執行環境、工具、資料庫與輸入資料檢查腳本
    ├── qc_analysis.sh                    #        FastQC 品質評估與異常項目統計模組
    ├── clean_data.sh                     #        fastp 單/雙端品質過濾與接頭切除模組
    └── kraken2.sh                        #        Kraken2 單/雙端病毒物種分類模組
```

## 🛠 環境需求與前置準備

### 1. 命令列工具依賴

請確保系統已安裝以下工具（建議透過 Conda / Mamba 建立獨立環境）並加入系統 `PATH`：

* `fastp`：高速 FASTQ 品質過濾與接頭修剪工具。
* `fastqc`：定序資料品質視覺化評估工具。
* `kraken2`：基於 k-mer 的超高速微生物/病毒分類學辨識工具。
* `unzip`：用於解壓縮 FastQC 報告以自動統計 `FAIL` 項目數。

### 2. Kraken2 病毒資料庫

* 需事先下載或建置 Kraken2 病毒專用資料庫（目錄內必須包含 `hash.k2d`、`opts.k2d` 與 `taxo.k2d` 等索引檔案），並於 `06_Code/config.sh` 中正確設定 `DB_VIRAL` 路徑。

## ⚙️ 參數設定說明 (`config.sh`)

所有運算資源、過濾門檻與資料庫路徑皆集中於 `06_Code/config.sh`，執行前請依實際環境修改：

| 參數名稱 | 預設值 | 說明 |
| :--- | :--- | :--- |
| `THREADS` | `4` | 分配給 `FastQC`、`fastp` 與 `Kraken2` 的 CPU 執行緒數量。 |
| `QUAL_PHRED` | `20` | `fastp` 最低鹼基品質分數門檻（Phred Quality Score，預設 $Q \ge 20$）。 |
| `MIN_LEN` | `50` | `fastp` 過濾後保留的最低序列長度（單位：bp，低於此長度的 Reads 將被捨棄）。 |
| `DB_VIRAL` | `"/mnt/c/Bioinformation_Apps/Kraken2/Kraken2 viral"` | Kraken2 病毒專用資料庫的資料夾絕對路徑。 |

## 🚀 快速開始與執行方式

### 步驟 1：放入原始定序資料

將待分析的 `.fastq` 或 `.fq.gz` 檔案放入 `01_Data_FASTQ/` 資料夾中：
* **雙端定序（Paired-end）**：支援 `<樣本名>_R1_001.fastq` / `<樣本名>_R2_001.fastq`、`<樣本名>_R1.fastq` / `<樣本名>_R2.fastq` 以及對應的 `.fq.gz` 命名格式。
* **單端定序（Single-end）**：直接放入 `<樣本名>.fastq` 或 `<樣本名>.fq.gz` 即可。

### 步驟 2：啟動自動化分析主程式 (`main.sh`)

在專案根目錄下直接執行主控腳本 `main.sh`：

```bash
bash 06_Code/main.sh
```

> **💡 自動化紀錄**：`main.sh` 啟動後會自動執行 `check_env.sh` 進行預檢；若環境或資料庫有誤將立即中止並提示錯誤項目。執行期間的所有終端機訊息皆會即時寫入 `05_Report/05-3_Logs/pipeline_execution_<時間戳記>.log`。

## 📊 輸出結果說明

分析全數完成後，您可至以下路徑取得各項成果與追蹤紀錄：

1. **Kraken2 病毒物種辨識報告 (`04_Kraken2_result/<樣本名稱>_report.txt`)**：
   * 標準 Kraken2 分類學報表，包含各病毒物種/屬/科的序列佔比（`%`）、累計分配 Reads 數、直接分配 Reads 數、分類層級代碼（Rank code）與 NCBI Taxonomy ID。
2. **品質評估與過濾報告 (`02_QC/`)**：
   * `02-1_raw/`：原始序列的 FastQC HTML 網頁報告。
   * `02-2_clean/`：清洗後序列的 FastQC HTML 報告，以及 `<樣本名稱>_fastp.html` 過濾前後統計對照表。
3. **清洗後乾淨序列 (`03_Clean_FASTQ/`)**：
   * 雙端樣本輸出為 `<樣本名稱>_R1_cleaned.fastq` 與 `<樣本名稱>_R2_cleaned.fastq`；單端樣本輸出為 `<樣本名稱>_cleaned.fastq`。
4. **管線稽核與清單紀錄 (`05_Report/`)**：
   * `05-1_All_sample_location/sample_inventory.txt`：彙整所有已處理樣本的名稱、單雙端類型、原始輸入路徑與 Kraken2 報告輸出路徑。
   * `05-2_Version_History/pipeline_version.txt`：記錄分析當下的 `fastp`、`FastQC`、`Kraken2` 版本號、資料庫路徑與執行緒設定。

## 🧩 模組腳本總覽

| 腳本名稱 | 功能定位 | 單獨呼叫語法範例 |
| :--- | :--- | :--- |
| `main.sh` | 主控管線，自動辨識單雙端樣本並串接完整分析流程 | `bash 06_Code/main.sh` |
| `config.sh` | 全域參數設定檔（執行緒數、品質/長度門檻、資料庫路徑） | 由其他腳本透過 `source` 載入 |
| `check_env.sh` | 檢查核心命令列工具、Kraken2 資料庫索引與輸入資料 | `bash 06_Code/check_env.sh` |
| `qc_analysis.sh` | 執行 `FastQC` 並解析 `summary.txt` 檢查 `FAIL` 項目數 | `bash 06_Code/qc_analysis.sh <input.fq> <out_dir>` |
| `clean_data.sh` | 呼叫 `fastp` 執行單端或雙端序列品質過濾與接頭修剪 | `bash 06_Code/clean_data.sh <R1> "<R2_or_empty>" <out_dir> <html_out>` |
| `kraken2.sh` | 呼叫 `Kraken2` 執行單端或雙端病毒物種辨識並輸出報告 | `bash 06_Code/kraken2.sh <clean_R1> "<clean_R2_or_empty>" <db_path> <report_out>` |

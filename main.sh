#!/bin/bash
# ==========================================
# 主控腳本 main.sh：病毒檢測自動化 Workflow
# ==========================================

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")"/.. && pwd)"
cd "$BASE_DIR"

source "06_Code/config.sh"

# 1. 確保所有報告資料夾完整建立
mkdir -p 01_Data_FASTQ \
         02_QC/02-1_raw \
         02_QC/02-2_clean \
         03_Clean_FASTQ \
         04_Kraken2_result \
         05_Report/05-1_All_sample_location \
         05_Report/05-2_Version_History \
         05_Report/05-3_Logs \
         06_Code

# 2. 啟動完整過程日誌記錄 (將所有終端機輸出同步寫入 05-3_Logs)
LOG_FILE="05_Report/05-3_Logs/pipeline_execution_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "=========================================="
echo " 🔍 開始檢查病毒分析管線環境與輸入資料..."
echo "=========================================="

# 執行環境檢查
bash 06_Code/check_env.sh
if [ $? -ne 0 ]; then
    echo "❌ 終止執行：環境與資料庫檢查未通過。"
    exit 1
fi

DB_PATH="$DB_VIRAL"

# 3. 自動初始化並生成 05-2_Version_History 的版本紀錄 .txt 檔案
VERSION_TXT="05_Report/05-2_Version_History/pipeline_version.txt"
cat << EOF > "$VERSION_TXT"
==================================================
 🧬 病毒檢測自動化 Workflow - 版本與環境紀錄
==================================================
- 建立日期: $(date)
- 管線架構: 模組化單雙端自動識別檢測
- 核心工具版本:
  * fastp: $(fastp --version 2>&1 | head -n 1)
  * FastQC: $(fastqc --version 2>&1)
  * Kraken2: $(kraken2 --version 2>&1 | head -n 1)
- 資料庫路徑: $DB_VIRAL
- 執行緒設定: $THREADS 核心
EOF
echo "✅ 已成功生成版本紀錄檔: $VERSION_TXT"

# 4. 初始化並生成 05-1_All_sample_location 的樣本路徑 .txt 檔案
INVENTORY_TXT="05_Report/05-1_All_sample_location/sample_inventory.txt"
cat << EOF > "$INVENTORY_TXT"
==========================================================================================================
 🧬 病毒檢測管線 - 樣本路徑與架構清單紀錄表 ($(date))
==========================================================================================================
EOF
printf "%-25s | %-10s | %-40s | %-40s\n" "Sample_Name" "Type" "Raw_Input" "Kraken2_Report" >> "$INVENTORY_TXT"
echo "----------------------------------------------------------------------------------------------------------" >> "$INVENTORY_TXT"

echo "=========================================="
echo " 🚀 開始執行病毒自動化分析管線..."
echo "=========================================="

# 迴圈掃描樣本
for fq1 in 01_Data_FASTQ/*.fastq 01_Data_FASTQ/*.fq.gz; do
    [ -e "$fq1" ] || continue
    
    # 略過單獨的 R2 檔案
    [[ "$fq1" == *_R2_* ]] && continue
    
    FILENAME=$(basename "$fq1")
    
    # 智慧判斷單雙端
    if [[ "$FILENAME" == *_R1_001.fastq ]]; then
        SAMPLE_NAME="${FILENAME%_R1_001.fastq}"
        fq2="01_Data_FASTQ/${SAMPLE_NAME}_R2_001.fastq"
        IS_PAIRED=true
    elif [[ "$FILENAME" == *_R1_001.fq.gz ]]; then
        SAMPLE_NAME="${FILENAME%_R1_001.fq.gz}"
        fq2="01_Data_FASTQ/${SAMPLE_NAME}_R2_001.fq.gz"
        IS_PAIRED=true
    elif [[ "$FILENAME" == *_R1.fastq ]]; then
        SAMPLE_NAME="${FILENAME%_R1.fastq}"
        fq2="01_Data_FASTQ/${SAMPLE_NAME}_R2.fastq"
        IS_PAIRED=true
    elif [[ "$FILENAME" == *_R1.fq.gz ]]; then
        SAMPLE_NAME="${FILENAME%_R1.fq.gz}"
        fq2="01_Data_FASTQ/${SAMPLE_NAME}_R2.fq.gz"
        IS_PAIRED=true
    else
        SAMPLE_NAME="${FILENAME%.fastq}"
        SAMPLE_NAME="${SAMPLE_NAME%.fq.gz}"
        IS_PAIRED=false
    fi
    
    echo "----------------------------------------------------------"
    echo " 🧬 正在處理樣本: $SAMPLE_NAME [類型: $( [ "$IS_PAIRED" = true ] && echo "雙端 Paired-end" || echo "單端 Single-end" )]"
    echo "----------------------------------------------------------"
    
    REPORT_PATH="04_Kraken2_result/${SAMPLE_NAME}_report.txt"

    if [ "$IS_PAIRED" = true ] && [ -f "$fq2" ]; then
        # --- 雙端流程 ---
        bash 06_Code/qc_analysis.sh "$fq1" "02_QC/02-1_raw"
        bash 06_Code/qc_analysis.sh "$fq2" "02_QC/02-1_raw"
        
        bash 06_Code/clean_data.sh "$fq1" "$fq2" "03_Clean_FASTQ" "02_QC/02-2_clean/${SAMPLE_NAME}_fastp.html"
        
        CLEAN_R1="03_Clean_FASTQ/${SAMPLE_NAME}_R1_cleaned.fastq"
        CLEAN_R2="03_Clean_FASTQ/${SAMPLE_NAME}_R2_cleaned.fastq"
        
        bash 06_Code/qc_analysis.sh "$CLEAN_R1" "02_QC/02-2_clean"
        bash 06_Code/qc_analysis.sh "$CLEAN_R2" "02_QC/02-2_clean"
        
        bash 06_Code/kraken2.sh "$CLEAN_R1" "$CLEAN_R2" "$DB_PATH" "$REPORT_PATH"
        
        # 記錄至 05-1 清單文字檔
        printf "%-25s | %-10s | %-40s | %-40s\n" "$SAMPLE_NAME" "Paired" "$fq1" "$REPORT_PATH" >> "$INVENTORY_TXT"
    else
        # --- 單端流程 ---
        bash 06_Code/qc_analysis.sh "$fq1" "02_QC/02-1_raw"
        
        bash 06_Code/clean_data.sh "$fq1" "" "03_Clean_FASTQ" "02_QC/02-2_clean/${SAMPLE_NAME}_fastp.html"
        
        CLEAN_SE="03_Clean_FASTQ/${SAMPLE_NAME}_cleaned.fastq"
        
        bash 06_Code/qc_analysis.sh "$CLEAN_SE" "02_QC/02-2_clean"
        
        bash 06_Code/kraken2.sh "$CLEAN_SE" "" "$DB_PATH" "$REPORT_PATH"
        
        # 記錄至 05-1 清單文字檔
        printf "%-25s | %-10s | %-40s | %-40s\n" "$SAMPLE_NAME" "Single" "$fq1" "$REPORT_PATH" >> "$INVENTORY_TXT"
    fi
    
    echo "✅ 樣本 $SAMPLE_NAME 病毒分析管線執行完畢。\n"
done

echo "=========================================="
echo " 🎉 所有病毒樣本已全數分析完畢！"
echo " 📁 完整執行過程日誌已記錄至: $LOG_FILE"
echo " 📁 樣本路徑清單已生成於: $INVENTORY_TXT"
echo " 📁 版本與環境紀錄已生成於: $VERSION_TXT"
echo "=========================================="
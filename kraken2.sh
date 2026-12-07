#!/bin/bash
# ==========================================
# kraken2.sh: 病毒物種辨識模組（僅輸出完整 .txt 報告）
# ==========================================

# 載入全域參數設定檔
source "$(dirname "$0")/config.sh"

CLEAN_INPUT_1="$1" # 單端檔案 或 雙端的 R1 檔案
CLEAN_INPUT_2="$2" # 雙端的 R2 檔案（選填）
DB_PATH="$3"       # Kraken2 病毒資料庫路徑
REPORT_OUT="$4"    # 輸出報告路徑 (會存至 04_Kraken2_result/)

# 確保輸出目標資料夾存在
mkdir -p "$(dirname "$REPORT_OUT")"

echo "🧬 正在執行 Kraken2 病毒物種辨識，並將完整細節寫入 .txt 檔案..."

if [ -z "$CLEAN_INPUT_2" ]; then
    # --- 單端 (Single-end) 模式 ---
    kraken2 --db "$DB_PATH" \
            --threads "$THREADS" \
            --report "$REPORT_OUT" \
            --output /dev/null \
            "$CLEAN_INPUT_1"
else
    # --- 雙端 (Paired-end) 模式 ---
    kraken2 --db "$DB_PATH" \
            --threads "$THREADS" \
            --paired \
            --report "$REPORT_OUT" \
            --output /dev/null \
            "$CLEAN_INPUT_1" "$CLEAN_INPUT_2"
fi

echo "✅ 完整的 Kraken2 報告已成功儲存至: $REPORT_OUT"
#!/bin/bash
set -e

source "$(dirname "$0")/config.sh"

FASTQ_IN="$1"
QC_OUT="$2"

[ ! -f "$FASTQ_IN" ] && { echo "❌ 錯誤：找不到輸入檔案！ ($FASTQ_IN)"; exit 1; }
mkdir -p "$QC_OUT"

fastqc --quiet "$FASTQ_IN" --outdir="$QC_OUT" --threads "$THREADS"

BASE_NAME=$(basename "$FASTQ_IN" .fastq)
BASE_NAME="${BASE_NAME%.fq}"
BASE_NAME="${BASE_NAME%.gz}"

REPORT_ZIP="$QC_OUT/${BASE_NAME}_fastqc.zip"

if [ -f "$REPORT_ZIP" ]; then
    unzip -q "$REPORT_ZIP" -d "$QC_OUT"
    SUMMARY_FILE="$QC_OUT/${BASE_NAME}_fastqc/summary.txt"
    
    if [ -f "$SUMMARY_FILE" ]; then
        FAIL_COUNT=$(grep -c "FAIL" "$SUMMARY_FILE" || true)
        if [ "$FAIL_COUNT" -gt 0 ]; then
            echo " ⚠️ 樣本 $BASE_NAME 檢測到 $FAIL_COUNT 個 QC 項目未達標 (FAIL)。"
        else
            echo " 🎉 樣本 $BASE_NAME 品質良好 (PASS/WARN)。"
        fi
    fi
    rm -rf "$QC_OUT/${BASE_NAME}_fastqc"
fi
#!/bin/bash
source "$(dirname "$0")/config.sh"

RAW_R1="$1"
RAW_R2="$2"
CLEAN_OUT_DIR="$3"
HTML_OUT_PATH="$4"

mkdir -p "$CLEAN_OUT_DIR"
mkdir -p "$(dirname "$HTML_OUT_PATH")"

if [ -z "$RAW_R2" ]; then
    # 單端清洗
    BASE_NAME=$(basename "$RAW_R1" .fastq)
    BASE_NAME="${BASE_NAME%.fq}"
    BASE_NAME="${BASE_NAME%.gz}"
    CLEANED_OUT="$CLEAN_OUT_DIR/${BASE_NAME}_cleaned.fastq"
    
    fastp -i "$RAW_R1" -o "$CLEANED_OUT" \
          --qualified_quality_phred "$QUAL_PHRED" \
          --length_required "$MIN_LEN" \
          --thread "$THREADS" \
          --html "$HTML_OUT_PATH"
else
    # 雙端清洗 (完美相容 _R1 / _R1_001 檔名格式)
    BASE_NAME=$(basename "$RAW_R1")
    BASE_NAME="${BASE_NAME%_R1_001.fastq}"
    BASE_NAME="${BASE_NAME%_R1.fastq}"
    BASE_NAME="${BASE_NAME%_R1_001.fq.gz}"
    BASE_NAME="${BASE_NAME%_R1.fq.gz}"
    
    CLEANED_R1="$CLEAN_OUT_DIR/${BASE_NAME}_R1_cleaned.fastq"
    CLEANED_R2="$CLEAN_OUT_DIR/${BASE_NAME}_R2_cleaned.fastq"
    
    fastp -i "$RAW_R1" -I "$RAW_R2" \
          -o "$CLEANED_R1" -O "$CLEANED_R2" \
          --detect_adapter_for_pe \
          --qualified_quality_phred "$QUAL_PHRED" \
          --length_required "$MIN_LEN" \
          --thread "$THREADS" \
          --html "$HTML_OUT_PATH"
fi
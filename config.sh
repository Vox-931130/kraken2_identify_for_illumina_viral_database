#!/bin/bash
# ==========================================
# Workflow 全域參數與路徑設定檔 (config.sh)
# ==========================================

THREADS=4                        
QUAL_PHRED=20                    
MIN_LEN=50                       

# ⚠️ 請確保此路徑下包含 Kraken2 的 .k2d 索引檔案
DB_VIRAL="/mnt/c/Bioinformation_Apps/Kraken2/Kraken2 viral"
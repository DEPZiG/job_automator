#!/bin/bash

# 1. Define backup name with current date
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M")
BACKUP_DIR="backups/savepoint_$TIMESTAMP"

echo "💾 Starting Save Point: $TIMESTAMP"

# 2. Create backup directories
mkdir -p "$BACKUP_DIR"

# 3. Copy your project files
# We exclude 'venv' because it's too large (we can always recreate it)
cp brain.py test_db.py .env "$BACKUP_DIR/" 2>/dev/null || echo "⚠️ Some files were missing, skipping them."

# 4. Save a list of installed Python packages
source venv/bin/activate
pip freeze > "$BACKUP_DIR/requirements.txt"

# 5. Create a Readme of your current DB state
echo "Project Save Point: Phase 1 & 2 Complete" > "$BACKUP_DIR/README.txt"
echo "Status: Supabase Connected, Gemini Key Configured." >> "$BACKUP_DIR/README.txt"

# 6. Compress into a single file
tar -czf "savepoint_$TIMESTAMP.tar.gz" "$BACKUP_DIR"

echo "✅ Backup Complete! Created: savepoint_$TIMESTAMP.tar.gz"
echo "📂 Files saved in: $BACKUP_DIR"

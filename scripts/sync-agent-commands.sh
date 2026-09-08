#!/bin/bash
set -e

SOURCE_DIR="$HOME/.dotfiles/stow-files/opencode/command"
OPENCODE_DIR="$HOME/.config/opencode/command"
CLAUDE_DIR="$HOME/.claude/commands"

echo "Syncing agent commands from $SOURCE_DIR"

mkdir -p "$OPENCODE_DIR" "$CLAUDE_DIR"

sync_link() {
    local target_dir="$1"
    local filename="$2"
    local source_path="$SOURCE_DIR/$filename"
    local target_path="$target_dir/$filename"
    
    if [ ! -f "$source_path" ]; then
        echo "  Warning: Source file not found: $source_path"
        return 1
    fi
    
    local source_abs
    source_abs=$(readlink -f "$source_path")
    local target_abs
    target_abs=$(readlink -f "$target_dir")
    
    local rel_path
    rel_path=$(realpath --relative-to="$target_abs" "$source_abs")
    
    if [ -e "$target_path" ] || [ -L "$target_path" ]; then
        rm "$target_path"
    fi
    
    ln -s "$rel_path" "$target_path"
    echo "  Linked: $target_path -> $rel_path"
}

for file in "$SOURCE_DIR"/*.md; do
    if [ -f "$file" ]; then
        filename=$(basename "$file")
        echo "Syncing: $filename"
        sync_link "$OPENCODE_DIR" "$filename"
        sync_link "$CLAUDE_DIR" "$filename"
    fi
done

echo ""
echo "Sync complete! Verifying..."

echo ""
echo "OpenCode commands:"
ls -la "$OPENCODE_DIR" | grep -E "\.md$" | head -5

echo ""
echo "Claude commands:"
ls -la "$CLAUDE_DIR" | grep -E "\.md$" | head -5

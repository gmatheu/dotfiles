#!/bin/bash
set -e

COMMAND_SOURCE="$HOME/.dotfiles/stow-files/opencode/command"
SKILLS_SOURCE="$HOME/.dotfiles/stow-files/opencode/skills"
OPENCODE_DIR="$HOME/.config/opencode/command"
CLAUDE_DIR="$HOME/.claude/commands"
PI_SKILLS_DIR="$HOME/.pi/agent/skills"

echo "Syncing agent commands from $COMMAND_SOURCE"
mkdir -p "$OPENCODE_DIR" "$CLAUDE_DIR"

sync_link() {
    local target_dir="$1"
    local filename="$2"
    local source_path="$COMMAND_SOURCE/$filename"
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

for file in "$COMMAND_SOURCE"/*.md; do
    if [ -f "$file" ]; then
        filename=$(basename "$file")
        echo "Syncing command: $filename"
        sync_link "$OPENCODE_DIR" "$filename"
        sync_link "$CLAUDE_DIR" "$filename"
    fi
done

echo ""
echo "Syncing pi skills from $SKILLS_SOURCE"
mkdir -p "$PI_SKILLS_DIR"

for skill_dir in "$SKILLS_SOURCE"/*/; do
    if [ -d "$skill_dir" ]; then
        skill_name=$(basename "$skill_dir")
        target_path="$PI_SKILLS_DIR/$skill_name"
        source_abs=$(readlink -f "$skill_dir")
        target_abs=$(readlink -f "$PI_SKILLS_DIR")
        rel_path=$(realpath --relative-to="$target_abs" "$source_abs")
        
        if [ -e "$target_path" ] || [ -L "$target_path" ]; then
            rm "$target_path"
        fi
        
        ln -s "$rel_path" "$target_path"
        echo "  Linked: $target_path -> $rel_path"
    fi
done

echo ""
echo "Sync complete! Verifying..."

echo ""
echo "OpenCode commands:"
ls -la "$OPENCODE_DIR" | grep -E "ai-spec" | head -5

echo ""
echo "Claude commands:"
ls -la "$CLAUDE_DIR" | grep -E "ai-spec" | head -5

echo ""
echo "Pi skills:"
ls -la "$PI_SKILLS_DIR" | grep -E "ai-spec" | head -5

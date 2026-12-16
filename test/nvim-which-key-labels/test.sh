#!/usr/bin/env bash
#
# Starts nvim headless with the repo's .vim.init.lua (-V1, so maparg()
# knows the file of Lua maps) and walks which-key's tree in every mode.
# Each entry under a prefix (two or more keys) must have a label: the map's
# `desc` or a which-key spec. Without one, which-key shows the rhs (`1gt`,
# `<Plug>Csurround`). A built-in key's preset label counts only for plugin
# maps, which replace that key with the same action (EnhancedJumps `g;`);
# the config's own maps change the key (`gn` is `gj`, the preset says
# "Search forwards and select"). Config maps: the file itself, its
# lazy.nvim `keys` specs, its which-key specs with a rhs.
#
# Global maps only: buffer-local ones (LSP, gitsigns, nvim-tree) need their
# buffers. Maps of an unknown file (no script ID) are skipped. Needs the
# plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-which-key-labels/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INIT="$(cd "$HERE/../.." && pwd)/.vim.init.lua"
readonly INIT
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CHECK="$TMP/check.lua"
# VeryLazy plugins and lazy.nvim's key stubs are set after VimEnter.
readonly SETTLE_MS=4000

write_check() {
    cat > "$CHECK" <<EOF
local init = vim.fn.resolve("$INIT")
-- Files that set maps for the config.
local function from_config(file)
  return vim.fn.resolve(file) == init
    or file:find("/lazy.nvim/lua/lazy/core/handler/keys.lua", 1, true)
    or file:find("/which-key.nvim/lua/which-key/mappings.lua", 1, true)
end

local function source(mode, lhs)
  local info = vim.fn.maparg(lhs, mode, false, true)
  if not info.sid or info.sid <= 0 then return nil end
  local script = vim.fn.getscriptinfo({ sid = info.sid })[1]
  return script and script.name
end

local missing = {}
for _, mode in ipairs({ "n", "x", "o", "i", "t", "c", "s" }) do
  local m = require("which-key.buf").get({ mode = mode })
  if m then
    m.tree:walk(function(node)
      local km = node.keymap
      if not km or #node.path < 2 or (km.buffer and km.buffer ~= 0) then return end
      local file = source(mode, km.lhs)
      if not file then return end
      local spec = rawget(node, "mapping")
      local preset_ok = not from_config(file)
      local labelled = (km.desc and km.desc ~= "") or (spec and spec.desc and (preset_ok or not spec.preset))
      if not labelled then
        missing[#missing + 1] = mode .. " " .. node.keys .. " -> " .. tostring(km.rhs or "<lua>")
          .. " (" .. vim.fn.fnamemodify(file, ":t") .. ")"
      end
    end)
  end
end
table.sort(missing)
vim.fn.writefile(missing, "$OUT")
vim.cmd("qa!")
EOF
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    write_check

    printf 'x = 1\n' > "$TMP/a.lua"
    (cd "$TMP" && timeout 90 nvim -V1 --headless -u "$INIT" a.lua \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, $SETTLE_MS)" \
        > /dev/null 2>&1) || true

    if [[ ! -f "$OUT" ]]; then
        echo "FAIL: no result (nvim did not finish)"
        exit 1
    fi
    if [[ -s "$OUT" ]]; then
        echo "FAIL: $(wc -l < "$OUT") which-key entries without a label:"
        sed 's/^/  /' "$OUT"
        exit 1
    fi
    echo "ok:   every which-key entry has a label"
}

main "$@"

-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- GUI-style copy: select text, then Ctrl+C copies to the system clipboard
-- and drops out of visual mode. kitty's copy_or_interrupt forwards Ctrl+C
-- to Neovim when there is no mouse selection, so this still fires.
vim.keymap.set("v", "<C-c>", '"+y', { desc = "Copy selection to system clipboard" })

-- GUI-style paste in insert mode
vim.keymap.set("i", "<C-v>", '<C-r>+', { desc = "Paste from system clipboard" })

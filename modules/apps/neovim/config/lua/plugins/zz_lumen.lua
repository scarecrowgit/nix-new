-- Plugin settings of the Lumen look (lua/lumen). The name sorts last on purpose: lazy.nvim
-- merges the specs of one plugin in file order, so these are laid over the other files.
if not require("lumen").active() then
  return {}
end

local BLOCK = { "─", "│", "─", "│", "┌", "┐", "┘", "└" }

return {
  -- The start screen is lua/lumen/start.lua, and the board draws no indent lines
  { "goolord/alpha-nvim", cond = false },
  { "lukas-reineke/indent-blankline.nvim", cond = false },

  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      local pad = { left = 2, right = 2 }
      local function counts(status, keys)
        local out = {}
        for _, key in ipairs(keys) do
          local n = status[key[2]]
          if n and n > 0 then
            out[#out + 1] = key[1] .. n
          end
        end
        return table.concat(out, " ")
      end
      local function start()
        return vim.bo.filetype == "lumenstart"
      end

      opts.options.component_separators = ""
      opts.options.section_separators = ""
      opts.extensions = { "lazy" }
      opts.sections = {
        lualine_a = { { "mode", padding = pad } },
        lualine_b = { { "branch", icons_enabled = false, padding = pad } },
        lualine_c = {
          {
            function()
              local n = vim.diagnostic.count(0)
              return counts({ E = n[1], W = n[2] }, { { "E", "E" }, { "W", "W" } })
            end,
            padding = pad,
          },
          {
            function()
              if start() or vim.bo.filetype == "neo-tree" then
                return vim.fn.fnamemodify(vim.fn.getcwd(), ":~")
              end
              -- both sides of a diff are the same file
              local name = vim.api.nvim_buf_get_name(0)
              name = name:match("^gitsigns://.*:([^:]*)$") or vim.fn.fnamemodify(name, ":~:.")
              return (name:gsub("%%", "%%%%"))
            end,
            padding = pad,
          },
        },
        lualine_x = {
          -- shown while a macro is recorded
          {
            function()
              return "recording @" .. vim.fn.reg_recording()
            end,
            cond = function()
              return vim.fn.reg_recording() ~= ""
            end,
            padding = pad,
          },
          {
            function()
              return counts(vim.b.gitsigns_status_dict or {}, { { "+", "added" }, { "~", "changed" }, { "-", "removed" } })
            end,
            padding = pad,
          },
        },
        lualine_y = {},
        lualine_z = {
          {
            function()
              if start() then
                return "0:1"
              end
              local line = vim.fn.line(".")
              local percent = math.floor(line * 100 / math.max(1, vim.fn.line("$")))
              return string.format("%d%%%%   %d:%d", percent, line, vim.fn.charcol("."))
            end,
            padding = pad,
          },
        },
      }
    end,
  },

  {
    "akinsho/bufferline.nvim",
    opts = {
      options = {
        -- The tab row also carries the explorer's heading, so it stays with one buffer
        always_show_bufferline = true,
        auto_toggle_bufferline = false,
        diagnostics = false,
        show_buffer_icons = false,
        show_buffer_close_icons = false,
        show_close_icon = false,
        modified_icon = "●",
        indicator = { style = "none" },
        separator_style = { "", "" },
        tab_size = 0,
        -- the other side of a diff is not a file to switch to
        custom_filter = function(buf)
          return not vim.api.nvim_buf_get_name(buf):find("^gitsigns://")
        end,
        name_formatter = function(buf)
          return " " .. buf.name .. " "
        end,
        offsets = {
          {
            filetype = "neo-tree",
            text = " EXPLORER",
            highlight = "LumenExplorerTitle",
            text_align = "left",
            separator = true,
          },
        },
      },
    },
  },

  {
    "nvim-neo-tree/neo-tree.nvim",
    opts = function(_, opts)
      -- One dot per changed file; the tree itself stays grey
      local function dot(_, node, state)
        if node.type == "directory" and node:is_expanded() then
          return {}
        end
        local status = require("neo-tree.git").find_existing_status_code(node.path, state.git_base_by_worktree)
        if type(status) == "table" then
          status = status[1]
        end
        if not status or status == "!" then
          return {}
        end
        local x, y = status:sub(1, 1), status:sub(2, 2)
        local hl = x == "?" and "LumenDotUntracked"
          or (x == "U" or y == "U") and "LumenDotConflict"
          or (y ~= "." and y ~= "") and "LumenDotChanged"
          or "LumenDotStaged"
        return { text = "● ", highlight = hl }
      end

      local function name(config, node, state)
        local item = require("neo-tree.sources.common.components").name(config, node, state)
        if node.type == "file" then
          local win = vim.fn.win_getid(vim.fn.winnr("#"))
          local shown = vim.bo.filetype == "neo-tree" and win ~= 0 and vim.api.nvim_win_get_buf(win) or 0
          item.highlight = vim.api.nvim_buf_get_name(shown) == node.path and "LumenExplorerCurrent" or "NeoTreeFileName"
        end
        return item
      end

      local content = { "container", content = {
        { "name", zindex = 10 },
        { "clipboard", zindex = 10 },
        { "lumen_dot", zindex = 20, align = "right" },
      } }

      return vim.tbl_deep_extend("force", opts, {
        window = { width = 32 },
        enable_diagnostics = false,
        hide_root_node = true,
        retain_hidden_root_indent = true,
        default_component_configs = {
          indent = {
            padding = 1,
            indent_size = 2,
            with_markers = false,
            with_expanders = true,
            expander_collapsed = "▸",
            expander_expanded = "▾",
            expander_highlight = "NeoTreeDirectoryName",
          },
          name = { use_git_status_colors = false },
        },
        filesystem = {
          components = { lumen_dot = dot, name = name },
          filtered_items = { show_hidden_count = false },
          renderers = {
            directory = { { "indent" }, { "current_filter" }, content },
            file = { { "indent" }, content },
          },
        },
      })
    end,
  },

  {
    "nvim-telescope/telescope.nvim",
    opts = function(_, opts)
      local picker = require("lumen.picker")
      opts.defaults = vim.tbl_deep_extend("force", opts.defaults or {}, {
        prompt_prefix = "❯ ",
        selection_caret = "  ",
        entry_prefix = "  ",
        multi_icon = "+ ",
        borderchars = BLOCK,
        results_title = false,
        prompt_title = false,
        dynamic_preview_title = true,
        path_display = picker.path_display,
        get_status_text = picker.status_text,
      })
      -- The one-window layout is for the full pickers; small menus (vim.ui.select) keep theirs
      opts.pickers = opts.pickers or {}
      for _, name in ipairs({ "find_files", "git_files", "live_grep", "grep_string", "oldfiles", "buffers", "help_tags", "colorscheme" }) do
        opts.pickers[name] = vim.tbl_extend("force", opts.pickers[name] or {}, {
          create_layout = picker.create_layout,
          disable_devicons = true,
        })
      end
      vim.api.nvim_create_autocmd("User", {
        pattern = "TelescopePreviewerLoaded",
        callback = function()
          vim.wo.number = true
          vim.wo.statuscolumn = "%#LineNr#%l  "
        end,
      })
    end,
  },

  {
    "hrsh7th/nvim-cmp",
    opts = function(_, opts)
      local hl = "Normal:LumenMenu,FloatBorder:FloatBorder,CursorLine:LumenMenuSelected,Search:None"
      opts.window = {
        completion = { border = "single", winhighlight = hl, side_padding = 1, scrollbar = false },
        documentation = { border = "single", winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder,Search:None" },
      }
      opts.formatting = {
        fields = { "abbr", "kind" },
        format = function(_, item)
          -- the kind ends at the right edge
          item.kind = string.format("%14s", item.kind)
          item.menu = nil
          return item
        end,
      }
      opts.experimental = { ghost_text = false }
    end,
  },
}

-- Rex keybindings modeled on tmux/tmux.conf.symlink
-- Docs: https://www.superlogical.com/rex/docs/customize/keyboard-shortcuts
-- List available actions: rex -C <client> actions
-- Apply changes: rex config reload

local prefix = "ctrl+a"

local function bind(key, action, args)
  rex.bind(prefix .. ">" .. key, action, args)
end

-- behave like screen: C-a prefix, C-a C-a sends a literal C-a
bind("ctrl+a", "pane.send_key", { key = "ctrl+a" })

-- vim-command-t -like shortcuts for new panes
bind("ctrl+v", "pane.split", { direction = "right" })
bind("ctrl+s", "pane.split", { direction = "down" })

-- vim-like movement between panes
bind("h", "pane.focus.left")
bind("j", "pane.focus.down")
bind("k", "pane.focus.up")
bind("l", "pane.focus.right")

-- Set left/right splits to 70/30 without changing top/bottom split ratios.
rex.action{
  name = "split_70_30",
  title = "Set Horizontal Splits to 70/30",
  run = function(ctx)
    local function resize_horizontal(node)
      if not node then return end
      if node.block_id then return node.block_id end
      local split = node.split
      if not split then return end
      local before = resize_horizontal(split.before)
      local after = resize_horizontal(split.after)
      if split.direction == "horizontal" then
        local result, err = rex.session.resize_pane{
          direction = "horizontal",
          before_block_id = before,
          after_block_id = after,
          ratio = 0.7,
        }
        assert(result, err)
      end
      return before or after
    end

    local view, err = rex.session.view{}
    assert(view, err)
    for _, window in ipairs(view.windows or {}) do
      for _, layer in ipairs(window.layers or {}) do
        if layer.kind == "tiled" then
          for _, block in ipairs(layer.blocks or {}) do
            if block.block_id == ctx.block_id then
              resize_horizontal(layer.layout)
              return
            end
          end
        end
      end
    end
    error("Select a tiled pane.")
  end,
}
bind("-", "split_70_30")

-- vim-like pane resize, repeatable like `bind -r`: the first press resizes
-- and enters resize mode, where H/J/K/L keep resizing until Escape or Enter
local resize_amount = 5
local directions = { h = "left", j = "down", k = "up", l = "right" }

rex.mode("resize", {})
rex.bind("resize/enter", "client.mode.exit")

for key, direction in pairs(directions) do
  local name = "resize_" .. direction
  rex.action{
    name  = name,
    title = "Resize Pane " .. direction .. " (repeatable)",
    run   = function(ctx, args)
      rex.client.queue("pane.resize", { direction = direction, amount = resize_amount })
      rex.client.queue("client.mode.enter", { name = "resize" })
    end,
  }
  bind("shift+" .. key, name)
  rex.bind("resize/shift+" .. key, "pane.resize", {
    direction = direction,
    amount = resize_amount,
  })
end

-- popups
bind("u", "pane.new_floating")
bind("s", "session.switch")
bind("f", "pane.insert_path")

-- closest match to `switch-client -l`
bind("space", "session.previous")

-- tmux defaults
bind("c", "client.tab.new")
bind("n", "client.tab.next")
bind("p", "client.tab.previous")
bind(",", "client.tab.rename")
bind("shift+7", "client.tab.close")       -- &
bind("shift+4", "session.rename")         -- $
bind("w", "session.switch")
bind("shift+9", "session.previous")       -- (
bind("shift+0", "session.next")           -- )
bind("shift+5", "pane.split", { direction = "right" }) -- %
bind("shift+'", "pane.split", { direction = "down" })  -- "
bind("x", "pane.close")
bind("z", "pane.zoom")
bind("=", "pane.balance")                 -- like tmux `select-layout -E`
bind("o", "pane.focus_next")
bind("shift+1", "pane.move_to_new_tab")   -- !
bind("]", "pane.paste")
bind("shift+;", "client.palette.toggle")  -- :
bind("shift+/", "client.palette.toggle")  -- ?
bind("left", "pane.focus.left")
bind("down", "pane.focus.down")
bind("up", "pane.focus.up")
bind("right", "pane.focus.right")

for i = 0, 9 do
  bind(tostring(i), "client.tab.goto", { index = i })
end

-- built-in copy mode: vim motions, v/V/ctrl+v select, y copies, q/esc exits
bind("ctrl+c", "pane.copy_mode.enter")

-- >>> leaf >>>
-- Managed by `leaf rex install`; `leaf rex uninstall` removes it.
-- plugin: 8d26e84d39d7848a
dofile("/Users/rohrer/.config/rex/plugins/leaf/init.lua").setup({ bin = { "/opt/homebrew/bin/leaf" } })
-- open: idle classic
-- <<< leaf <<<

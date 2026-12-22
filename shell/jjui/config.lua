local range_revset
local full_diff_key

local function show_diff(revset, file, full)
  local args = { "diff", "-r", revset, "--color", "always", "--ignore-working-copy" }
  if full then
    table.insert(args, "--tool")
    table.insert(args, "delta-full")
  end
  if file then table.insert(args, file) end
  local out, err = jj(args)
  if err then
    flash({ text = err, error = true })
    return false
  end
  full_diff_key = full and (revset .. "|" .. (file or "")) or nil
  if full then
    out = string.char(27) .. "[1;7m FULL CONTEXT " .. string.char(27) .. "[0m  D: normal diff\n\n" .. out
  end
  diff.show(out)
  return true
end

local function show_tip_diff(whole_branch)
  local selected = context.commit_id()
  if not selected or selected == "" then return end
  local template = [[commit_id ++ "\t" ++ change_id.short(8) ++ " " ++ if(description, description.first_line(), "(no description)") ++ "\n"]]
  local out, err = jj({ "log", "-r", "heads(" .. selected .. "::)", "--no-graph", "--color", "never",
    "--ignore-working-copy", "-T", template })
  if err then
    flash({ text = err, error = true })
    return
  end

  local options, tips = {}, {}
  for _, line in ipairs(split_lines(out)) do
    local id, description = line:match("^(%x+)\t(.+)$")
    local label = id:sub(1, 12) .. " " .. description
    table.insert(options, label)
    tips[label] = id
  end
  local choice = options[1]
  if #options > 1 then
    choice = choose({ title = "Select branch tip", options = options })
  end
  local tip = tips[choice]
  if not tip then return end

  local revset = whole_branch and ("trunk().." .. tip) or (selected .. "::" .. tip)
  if show_diff(revset, nil, false) then range_revset = revset end
end

function setup(config)
  config.action("diff_to_tip", function() show_tip_diff(false) end,
    { key = "alt+u", scope = "revisions", desc = "diff through branch tip" })
  config.action("diff_branch", function() show_tip_diff(true) end,
    { key = "alt+b", scope = "revisions", desc = "diff branch from trunk" })

  config.action("diff_full", function()
    range_revset = nil
    show_diff(context.change_id(), context.file(), true)
  end, { key = "D", scope = "revisions.details", desc = "diff with full context" })

  config.action("diff_full_toggle", function()
    local revset, file = range_revset, nil
    if not revset then
      revset, file = context.change_id(), context.file()
    end
    if not revset or revset == "" then return end
    local key = revset .. "|" .. (file or "")
    show_diff(revset, file, full_diff_key ~= key)
  end, { key = "D", scope = "diff", desc = "toggle full context" })

  config.action("close_diff", function()
    range_revset = nil
    jjui.builtin.ui.cancel()
  end, { key = "esc", scope = "diff", desc = "cancel" })

  config.action("revisions.details.diff", function()
    range_revset = nil
    full_diff_key = nil
    jjui.builtin.revisions.details.diff()
  end)

  config.action("revisions.diff", function()
    range_revset = nil
    full_diff_key = nil
    jjui.builtin.revisions.diff()
  end)
end

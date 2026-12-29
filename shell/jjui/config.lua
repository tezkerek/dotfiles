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

local function rebase_onto_trunk(mode)
  local change_id = context.change_id()
  local _, err = jj({ "rebase", mode, change_id, "-d", "trunk()" })
  if err then
    flash({ text = err, error = true })
    return
  end
  revisions.refresh({ selected_revision = change_id })
end

local function manage_workspaces()
  local current, err = jj({ "root", "--ignore-working-copy" })
  if err then
    flash({ text = err, error = true })
    return
  end
  local out, err = jj({ "workspace", "list", "--ignore-working-copy", "-T",
    [[if(self.root(), name.remove_prefix("") ++ "\0" ++ self.root() ++ "\0")]] })
  if err then
    flash({ text = err, error = true })
    return
  end
  local delete_empty = "delete empty workspaces along trunk"
  local rebase_empty = "rebase empty workspaces onto trunk"
  local delete_all = "delete all workspaces"
  local update_stale = "update current working copy if stale"
  local options = { delete_empty, rebase_empty, delete_all, update_stale }
  local registered, workspaces, by_label = {}, {}, {}
  local forget = { "workspace", "forget", "--ignore-working-copy", "--" }
  local function shell_quote(path)
    return "'" .. path:gsub("'", "'\\''") .. "'"
  end
  for name, root in out:gmatch("([^%z]+)%z([^%z]+)%z") do
    if root ~= current then
      local repo = io.open(root .. "/.jj/repo")
      local has_repo_pointer = repo and repo:read(1)
      local missing = false
      if repo then
        repo:close()
      else
        local status = os.execute([[perl -e 'exit(lstat($ARGV[0]) || !$!{ENOENT} ? 1 : 0)' -- ]] .. shell_quote(root))
        missing = status == 0 or status == true
      end
      if missing then
        table.insert(forget, name)
      else
        table.insert(registered, { name = name, root = root, has_repo_pointer = has_repo_pointer })
      end
    end
  end
  if #forget > 4 then
    local _, err = jj(forget)
    revisions.refresh()
    if err then
      flash({ text = err, error = true })
      return
    end
  end
  local function contains_workspace(ws)
    local prefix = ws.root .. "/"
    if current:sub(1, #prefix) == prefix then return true end
    for _, other in ipairs(registered) do
      if other ~= ws and (other.root == ws.root or other.root:sub(1, #prefix) == prefix) then
        return true
      end
    end
    return false
  end
  for _, ws in ipairs(registered) do
    if ws.has_repo_pointer and not contains_workspace(ws) then
      local label = "delete " .. ws.name .. "  " .. ws.root
      table.insert(options, label)
      table.insert(workspaces, ws)
      by_label[label] = ws
    end
  end
  local choice = choose({ title = "workspaces", options = options })
  if choice == update_stale then
    local _, err = jj({ "workspace", "update-stale" })
    if err then
      flash({ text = err, error = true })
      return
    end
    flash("updated stale working copy")
    revisions.refresh()
    return
  end
  local ws = by_label[choice]
  local rebase = choice == rebase_empty
  local empty_only = choice == delete_empty or rebase
  if not ws and not empty_only and choice ~= delete_all then return end
  local title = ws and ("delete " .. ws.root) or choice
  if choose({ title = title .. "?", options = { "no", "yes" } }) ~= "yes" then return end

  local empty_workspace_revset
  if empty_only then
    local commit_id, err = jj({ "log", "--ignore-working-copy", "--no-graph", "-T", "commit_id", "-r", "@" })
    if err then
      flash({ text = err, error = true })
      return
    end
    empty_workspace_revset = "@ & children(trunk_line(" .. commit_id .. [[)) & empty() & description(exact:"") & ~merges()]]
    if rebase then empty_workspace_revset = empty_workspace_revset .. " & ~children(trunk())" end
  end

  local function run_workspace_action(ws)
    local args = { "-R", ws.root, "util", "snapshot", "--config", "snapshot.auto-update-stale=false" }
    if empty_only then
      args = { "-R", ws.root, "log", "--config", "snapshot.auto-update-stale=false",
        "--config", "snapshot.max-new-file-size=0", "--no-graph", "-T", "commit_id", "-r", empty_workspace_revset }
    end
    local out, err = jj(args)
    if err and (err:find("workspace update-stale", 1, true) or err:lower():find("working copy is stale", 1, true)) then
      local status = os.execute("test -e " .. shell_quote(ws.root .. "/.git") ..
        " && changes=$(git --no-optional-locks -C " .. shell_quote(ws.root) ..
        [[ status --porcelain --untracked-files=normal --ignore-submodules=none) && test -z "$changes"]])
      if status ~= 0 and status ~= true then return false, nil, true end
      local _, update_err = jj({ "-R", ws.root, "workspace", "update-stale" })
      if update_err then return false, update_err end
      out, err = jj(args)
    end
    if err then return false, err end
    if empty_only and out == "" then return false end

    if rebase then
      local _, err = jj({ "-R", ws.root, "rebase", "--config", "snapshot.auto-update-stale=false",
        "--config", "snapshot.max-new-file-size=0", "-r", "@ & " .. out, "-d", "trunk()" })
      return not err, err
    end

    local _, err = jj({ "workspace", "forget", "--", ws.name })
    if err then return false, err end
    local status = os.execute("rm -rf " .. shell_quote(ws.root))
    if status ~= 0 and status ~= true then return false, "could not delete " .. ws.root end
    return true
  end

  local count, skipped, failure = 0, {}
  for _, target in ipairs(ws and { ws } or workspaces) do
    local success, err, skipped_stale = run_workspace_action(target)
    if err then
      failure = target.name .. ": " .. err
      break
    end
    if success then count = count + 1 end
    if skipped_stale then table.insert(skipped, target.name) end
  end
  local result = rebase and "workspaces processed: " or "workspaces deleted: "
  local summary = failure or (ws and ("deleted " .. ws.root) or (result .. count))
  if #skipped > 0 then
    local details = "Skipped stale workspaces with local changes or unavailable Git status: " .. table.concat(skipped, ", ")
    summary = ws and details or (summary .. ". " .. details)
  end
  if failure or #skipped > 0 then
    flash({ text = summary, error = true })
  else
    flash(summary)
  end
  revisions.refresh()
end

function setup(config)
  config.action("revisions.half_page_up", function() revisions.navigate({ by = -15 }) end,
    { key = "pgup", scope = "revisions", desc = "half page up" })
  config.action("revisions.half_page_down", function() revisions.navigate({ by = 15 }) end,
    { key = "pgdown", scope = "revisions", desc = "half page down" })
  config.action("revisions.move_top", function() revisions.navigate({ by = -999999 }) end,
    { key = "home", scope = "revisions", desc = "go to top" })
  config.action("revisions.move_bottom", function() revisions.navigate({ by = 999999, allowStream = false }) end,
    { key = "end", scope = "revisions", desc = "go to bottom" })

  config.action("rebase_branch_onto_trunk", function() rebase_onto_trunk("-b") end,
    { key = "t", scope = "revisions", desc = "rebase branch onto trunk" })
  config.action("rebase_source_onto_trunk", function() rebase_onto_trunk("-s") end,
    { key = "T", scope = "revisions", desc = "rebase revision and descendants onto trunk" })

  config.action("workspaces", manage_workspaces,
    { key = "w", scope = "revisions", desc = "workspaces" })

  config.action("hide_or_quit", function()
    if os.getenv("JJUI_DTACH") then
      os.execute("tmux display-popup -C")
    else
      jjui.builtin.ui.quit()
    end
  end, { key = "q", scope = "ui", desc = "hide popup or quit" })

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

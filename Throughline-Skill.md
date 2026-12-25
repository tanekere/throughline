---
description: "Tasks and projects in this space, kept by Throughline. Read before creating, editing, moving, renaming or deleting a task, task page or project, setting a state, due date or blocker, posting a project update, or logging time. Not needed for only reading pages, or for notes without tasks."
tags: meta/skill
---
Throughline draws boards, a projects overview and a Focus list from plain Markdown. A line that breaks these rules is still saved, without an error, but the task goes missing or lands in the wrong place. Prefer the functions below to writing the lines yourself, and check your work (last section).

# First: this space's settings
The user can change folders, states and statuses. Run this with the `lua` tool, and use what it returns wherever this page says `Tasks/`, `Projects/`, `DOING` or `active`:

```lua
return {
  today = os.date("%Y-%m-%d"),
  taskFolder = throughline.taskFolder(), projectFolder = throughline.projectFolder(),
  states = throughline.states(), projectStatuses = throughline.projectStatuses(),
  projects = query[[from p = index.pages("project") select {page = p.name, status = p.status}]],
}
```

# How it fits together
* **Project**: a page tagged `project`. Its board shows the task pages that link to it.
* **Task page**: a page in the task folder. The first top-level task line on it is the task; lines indented under it are subtasks, the rest is notes.
* **Projection**: how any other page lists a task page: a link without a checkbox, `- [[Tasks/fix-the-footer|Fix the footer]]`. Its state is read from the task page. To change the task, change the task page.
* **Plain task**: a task line on any other page. It shows in Focus, never on a board.

# Create and change
These functions ask nothing. They return the page name or the old value (`false`: there was none), or null and the reason when nothing was written. Keep the `{ }`, or the reason is lost.

```lua
return { throughline.newProject("Website relaunch", "active") }
```

```lua
return { throughline.newTask("Fix the footer [due: 2027-01-15]", "Projects/Website relaunch", "DOING") }
```

`newTask` makes the task page and lists it on the project. Project and state can be left out: `newTask("Call the printer")`. Add notes and subtasks to the page with `edit`.

```lua
return { throughline.setTaskPageState("Tasks/fix-the-footer", "x") }
```

```lua
return { throughline.setTaskAttr("Tasks/fix-the-footer", "blockedBy", "[[Tasks/call-the-printer]]") }
```

```lua
return { throughline.setProjectStatus("Projects/Website relaunch", "paused") }
```

```lua
return { throughline.postUpdate("Projects/Website relaunch", "at-risk", "The footer waits on the logo.") }
```

The three `set…` functions do not check the value. `nil` as the value removes an attribute. An update's health is `on-track`, `at-risk` or `off-track`: ask the user, or say what you based it on.

Use `edit` for titles, notes, subtasks and plain tasks, and to reorder a board: it follows the order of the projections on the project page.

# The task line
`- [DOING] Fix the footer [[Projects/Website relaunch]] [due: 2027-01-15] [blockedBy: [[Tasks/call-the-printer]]]`

| Wrong | Right |
| --- | --- |
| `[doing]`, `[IN PROGRESS]` | a `state` from the settings, exactly: `[DOING]`. Its `category` says what it means; one space, `[ ]`, is a state too |
| `project:` or `due:` in a task page's frontmatter | on the task line, as above |
| `[due: tomorrow]`, `[due: Jan 15]` | `[due: 2027-01-15]`; the same for `scheduled` |
| `[blockedBy: call-the-printer]`, or two links | one full link. It does not change the state: also set one of category held |
| `[progress: 60%]` | `[progress: 60]`; leave it out to use the share of subtasks done |
| `- [ ] Fix the footer` on the project page | a task page, with `newTask` |
| `- [ ] [[Tasks/fix-the-footer]]` | a projection, without `[ ]` |
| a second top-level task on a task page | a subtask, or a page of its own |
| the tag `task` on a page, paragraph or plain item | any other tag: `task` breaks the lists |
| `type: project` | `tags: project` |
| `status: in progress` on a project | a `status` from the settings |

An update is a heading under `## Updates` on the project page, newest first: `### 2027-01-10 [health: at-risk]`, with the text below it. A heading without the health is not an update.

Time is a list item that links the project, usually on a journal page: `- sketches [[Projects/Website relaunch]] [time: 1h30m]`. Write `1h30m`, `1.5h` or `45m`, not `1:30`. The day is the date in the page's name, else add `[date: 2027-01-10]`.

# Rename or delete
Never rename by writing a new page and deleting the old one: that leaves dead links. This updates them:

```lua
local old, new = "Tasks/fix-the-footer", "Tasks/repair-the-footer"
if not space.pageExists(old) or space.pageExists(new) then return "no such page, or the new name is taken" end
system.invokeFunction("index.renamePageCommand", { oldPage = old, page = new })
return space.pageExists(new) and not space.pageExists(old)
```

Prefer a state of category cancelled to deleting. When the user wants the page gone, this deletes it with its projections, and cannot be undone. `"keep"` turns its subtasks into tasks of their own, `"delete"` deletes them too:

```lua
return { throughline.deleteTaskPage("Tasks/repair-the-footer", "keep") }
```

Other links to it stay. Clear a `blockedBy` that named it.

# Do not
* Run the `Throughline: …` commands, or call the functions above without their values: they ask the user, and nobody can answer here.
* Call `createDemoProject` unless asked: it adds four projects.
* Edit `Library/tanekere/Throughline` or this page. Settings go in `Library/Config`, when asked.

# Check your work
Wait a second for the index, then list the project's tasks as its board sees them. Fix the line of a task that is missing or has `known` false. The column `closed` is Done.

```lua
local known, out = {}, {}
for _, s in ipairs(throughline.states()) do known[s.state] = true end
for _, t in ipairs(throughline.sources("Projects/Website relaunch")) do
  table.insert(out, { page = t.page, title = throughline.plainText(t.name), state = t.state,
    known = known[t.state] or false, column = throughline.columnOf(t.state), due = t.due, blockedBy = t.blockedBy })
end
return out
```

A rendered `read` of the project page shows its board. Focus shows only in a `screenshot`.

# Without the `lua` tool
The space's runtime API is off. Settings that were changed are in `Library/Config`, as `throughline.taskFolder`, `projectFolder`, `states` and `projectStatuses`. The defaults are `Tasks/`, `Projects/`, the states ` `, `BACKLOG`, `DOING`, `WAITING`, `BLOCKED`, `x` and `CANCELLED`, and the statuses `active`, `planned`, `paused`, `idea`, `done` and `dropped`. Write the task page, then its projection under `## Tasks` on the project page. A project page is:

```markdown
---
tags: project
status: active
---
${throughline.board()}

## Tasks

## Updates
```

SilverBullet's MCP and its runtime API are switches in the Dashboard, under Settings, APIs. MCP is off by default.

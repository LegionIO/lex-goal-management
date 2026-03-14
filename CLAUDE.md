# lex-goal-management

**Level 3 Leaf Documentation**
- **Parent**: `/Users/miverso2/rubymine/legion/extensions-agentic/CLAUDE.md`
- **Gem**: `lex-goal-management`
- **Version**: `0.1.0`
- **Namespace**: `Legion::Extensions::GoalManagement`

## Purpose

Hierarchical goal lifecycle management for LegionIO agents. Maintains a tree of goals with status state machines, priority scores, progress tracking, deadline monitoring, and conflict detection between goals in the same domain.

## Gem Info

- **Require path**: `legion/extensions/goal_management`
- **Ruby**: >= 3.4
- **License**: MIT
- **Registers with**: `Legion::Extensions::Core` (auto-discovered via LEX mechanism)

## File Structure

```
lib/legion/extensions/goal_management/
  version.rb                    # VERSION = '0.1.0'
  helpers/
    constants.rb                # Limits, defaults, label tables
    goal.rb                     # Goal value object with state machine
    goal_engine.rb              # In-memory store and business logic
  runners/
    goal_management.rb          # Runner module with all public methods
  client.rb                     # Client class wrapping the runner

spec/
  legion/extensions/goal_management/
    helpers/
      constants_spec.rb
      goal_spec.rb
      goal_engine_spec.rb
    runners/goal_management_spec.rb
    client_spec.rb
  legion/extensions/goal_management_spec.rb
  spec_helper.rb
```

## Key Constants

```ruby
MAX_GOALS          = 500         # total goal cap; oldest completed/abandoned pruned first
MAX_DEPTH          = 10          # maximum sub-goal tree depth
DEFAULT_PRIORITY   = 0.5
PRIORITY_BOOST     = 0.1         # per boost_priority! call
PRIORITY_DECAY     = 0.02        # per decay_priority! call (inactive goals only)
PROGRESS_THRESHOLD = 0.9
CONFLICT_THRESHOLD = 0.6

GOAL_STATUSES      = %i[proposed active blocked completed abandoned]
PRIORITY_LABELS    # :trivial / :low / :moderate / :high / :critical
PROGRESS_LABELS    # :not_started / :started / :in_progress / :nearly_done / :complete
CONFLICT_LABELS    # :none / :minor / :moderate / :significant / :severe
```

## Helpers

### `Helpers::Goal` (class)

Value object representing a single goal node.

| Method | Description |
|---|---|
| `activate!` | proposed -> active or blocked -> active; returns bool |
| `complete!` | active/blocked -> completed, sets progress=1.0 |
| `abandon!` | any non-terminal -> abandoned |
| `block!` | active -> blocked |
| `unblock!` | blocked -> active |
| `advance_progress!(amount)` | adds amount to progress (0..1), clamps |
| `boost_priority!` | += PRIORITY_BOOST, clamped |
| `decay_priority!` | -= PRIORITY_DECAY, clamped |
| `add_sub_goal(goal_id)` | appends to sub_goal_ids if not already present |
| `root?` | parent_id.nil? |
| `leaf?` | sub_goal_ids.empty? |
| `overdue?` | deadline present and Time.now > deadline |
| `priority_label` | :trivial..:critical via PRIORITY_LABELS ranges |
| `progress_label` | :not_started..:complete via PROGRESS_LABELS ranges |
| `to_h` | full hash serialization |

### `Helpers::GoalEngine` (class)

In-memory store and orchestration logic for the full goal tree.

| Method | Description |
|---|---|
| `add_goal(content:, parent_id:, domain:, priority:, deadline:)` | creates and stores new goal; enforces MAX_GOALS and MAX_DEPTH |
| `decompose(goal_id:, sub_goals:)` | batch-creates sub-goals under parent |
| `activate_goal(goal_id:)` | delegates to Goal#activate! |
| `complete_goal(goal_id:)` | delegates to Goal#complete! |
| `abandon_goal(goal_id:)` | delegates to Goal#abandon! |
| `block_goal(goal_id:)` | delegates to Goal#block! |
| `unblock_goal(goal_id:)` | delegates to Goal#unblock! |
| `advance_progress(goal_id:, amount:)` | advances progress and propagates average upward to parent |
| `detect_conflicts(goal_id:)` | finds same-domain non-terminal goals, scores by priority similarity x combined priority |
| `active_goals` | goals with status :active |
| `blocked_goals` | goals with status :blocked |
| `overdue_goals` | goals where overdue? is true |
| `completed_goals` | goals with status :completed |
| `goal_tree(goal_id:)` | recursive tree hash from given root |
| `highest_priority(limit:)` | top N non-terminal goals by priority |
| `decay_all_priorities!` | decays priority on all inactive goals |
| `goal_report` | status counts, overdue count, high-priority count |

**Progress propagation**: `advance_progress` recursively averages child progress up to all ancestors via `propagate_progress_to_parent`.

**Pruning**: when goal count reaches MAX_GOALS, the engine removes the oldest completed/abandoned goals (up to 10 at a time) before adding.

## Runners

Module: `Legion::Extensions::GoalManagement::Runners::GoalManagement`

All methods delegate to a private `engine` (`GoalEngine` instance, memoized as `@engine`).

| Runner Method | Parameters | Description |
|---|---|---|
| `add_goal` | `content:, parent_id:, domain:, priority:, deadline:` | Add a new goal |
| `decompose_goal` | `goal_id:, sub_goals:` | Break goal into sub-goals |
| `activate_goal` | `goal_id:` | Transition to active |
| `complete_goal` | `goal_id:` | Mark completed |
| `abandon_goal` | `goal_id:` | Mark abandoned |
| `block_goal` | `goal_id:` | Mark blocked |
| `unblock_goal` | `goal_id:` | Resume from blocked |
| `advance_goal_progress` | `goal_id:, amount:` | Increment progress |
| `detect_goal_conflicts` | `goal_id:` | Find competing goals in same domain |
| `list_active_goals` | (none) | All active goals |
| `list_blocked_goals` | (none) | All blocked goals |
| `list_overdue_goals` | (none) | All overdue goals |
| `list_completed_goals` | (none) | All completed goals |
| `get_goal_tree` | `goal_id:` | Recursive tree from goal |
| `highest_priority_goals` | `limit: 5` | Top N by priority |
| `decay_priorities` | (none) | Decay inactive goal priorities |
| `goal_status` | (none) | Status report |

## Integration Points

- **lex-tick**: `goal_status` and `highest_priority_goals` can be used in the `action_selection` phase to bias which tasks the agent pursues next.
- **lex-motivation**: goal commitment in `lex-motivation` mirrors goal lifecycle here; motivation energy tracks which goals have drive backing.
- **lex-dream**: the `agenda_formation` phase in `lex-dream` reads goal state to set the next-tick agenda.
- **lex-conditioner / lex-transformer**: goal IDs can be passed as task payload fields to connect goal progress to task chains.
- **lex-metacognition**: `GoalManagement` is listed under `:motivation` capability category in `EXTENSION_CAPABILITIES`.

## Development Notes

- All state is held in-memory in `GoalEngine#@goals` and `@root_goal_ids` hashes. Process restart clears all goals.
- Progress propagation uses `instance_variable_set` directly on parent `Goal` objects to avoid adding a public setter.
- The conflict score formula (`priority_similarity * combined_priority`) is a heuristic, not a domain-aware measure. Two goals in different semantic domains but with similar priorities will still show a conflict score.
- `decay_all_priorities!` only decays non-active goals. Active goals are not decayed, so active high-priority goals remain stable.
- `prune_if_needed` is called inside `add_goal`, not as a separate background task.
- `MAX_DEPTH` is enforced by walking `depth_of` recursively — this is O(depth) per add, not O(total goals).
- No actor defined; decay is triggered manually via `decay_priorities` runner.

/**
 * Selection rules for the module tick-box in the role editor.
 *
 * The module tick-box governs a module's ORDINARY actions. Sensitive
 * privileges are never granted implicitly: they are only added by ticking
 * them one by one. Clearing a module removes every action of that module
 * (ordinary and sensitive) and nothing from any other module.
 */
export type ModuleTickState = boolean | 'indeterminate';

export interface ModuleSelectionInput {
  /** Ordinary action ids shown for the module. */
  regularIds: readonly string[];
  /** Sensitive privilege ids shown for the module. */
  sensitiveIds: readonly string[];
  /** Every permission id currently selected on the role. */
  selectedIds: readonly string[];
}

export function moduleTickState({ regularIds, sensitiveIds, selectedIds }: ModuleSelectionInput): ModuleTickState {
  const selected = new Set(selectedIds);
  const regularSelected = regularIds.filter((id) => selected.has(id)).length;
  const sensitiveSelected = sensitiveIds.filter((id) => selected.has(id)).length;
  if (regularSelected + sensitiveSelected === 0) return false;
  if (regularIds.length > 0) {
    return regularSelected === regularIds.length ? true : 'indeterminate';
  }
  return sensitiveSelected === sensitiveIds.length ? true : 'indeterminate';
}

/** Ticking the module: add its ordinary actions; keep everything else as it is. */
export function selectModuleIds(selectedIds: readonly string[], regularIds: readonly string[]): string[] {
  return [...new Set([...selectedIds, ...regularIds])];
}

/** Clearing the module: remove only this module's actions. */
export function clearModuleIds(selectedIds: readonly string[], moduleIds: readonly string[]): string[] {
  const remove = new Set(moduleIds);
  return selectedIds.filter((id) => !remove.has(id));
}

/** What a click on the module tick-box does in the given state. */
export function moduleTickAction(state: ModuleTickState): 'select' | 'clear' {
  return state === true ? 'clear' : 'select';
}

/** A module with only sensitive privileges and nothing selected has nothing to tick as a whole. */
export function moduleTickDisabled(input: ModuleSelectionInput): boolean {
  return input.regularIds.length === 0 && moduleTickState(input) === false;
}

import { describe, expect, it } from 'vitest';
import {
  clearModuleIds, moduleTickAction, moduleTickDisabled, moduleTickState, selectModuleIds,
} from '@/lib/rbac/moduleSelection';

const regularIds = ['view', 'create', 'edit'];
const sensitiveIds = ['delete', 'assign_permissions'];
const other = ['other-view', 'legacy-direct'];

describe('role editor module tick-box', () => {
  it('ticking a module selects every ordinary action and no sensitive privilege', () => {
    const next = selectModuleIds(other, regularIds);
    expect(next).toEqual([...other, ...regularIds]);
    expect(next).not.toContain('delete');
    expect(moduleTickState({ regularIds, sensitiveIds, selectedIds: next })).toBe(true);
  });

  it('a module with sensitive privileges shows ticked once its ordinary actions are all selected', () => {
    expect(moduleTickState({ regularIds, sensitiveIds, selectedIds: regularIds })).toBe(true);
    expect(moduleTickAction(true)).toBe('clear');
  });

  it('partial selection is shown as partial and a click completes it', () => {
    expect(moduleTickState({ regularIds, sensitiveIds, selectedIds: ['view'] })).toBe('indeterminate');
    expect(moduleTickState({ regularIds, sensitiveIds, selectedIds: ['delete'] })).toBe('indeterminate');
    expect(moduleTickAction('indeterminate')).toBe('select');
  });

  it('nothing selected is shown as empty', () => {
    expect(moduleTickState({ regularIds, sensitiveIds, selectedIds: other })).toBe(false);
    expect(moduleTickAction(false)).toBe('select');
  });

  it('clearing a module removes only that module, including its sensitive privileges', () => {
    const selected = [...other, ...regularIds, 'delete'];
    expect(clearModuleIds(selected, [...regularIds, ...sensitiveIds])).toEqual(other);
  });

  it('ticking a module keeps permissions that are already on the role', () => {
    const next = selectModuleIds(['legacy-direct', 'delete', 'view'], regularIds);
    expect(next).toEqual(['legacy-direct', 'delete', 'view', 'create', 'edit']);
  });

  it('a module with only sensitive privileges cannot be ticked as a whole', () => {
    const input = { regularIds: [], sensitiveIds, selectedIds: [] as string[] };
    expect(moduleTickDisabled(input)).toBe(true);
    expect(moduleTickDisabled({ ...input, selectedIds: ['delete'] })).toBe(false);
    expect(moduleTickState({ ...input, selectedIds: sensitiveIds })).toBe(true);
  });
});

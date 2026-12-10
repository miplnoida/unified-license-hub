import { act, renderHook } from '@testing-library/react';
import { beforeEach, describe, expect, it } from 'vitest';
import { useRegistrationForm } from '@/hooks/useRegistrationForm';

describe('fresh applicant registration', () => {
  beforeEach(() => sessionStorage.clear());

  it('starts with all three taxonomy selections blank despite a previous unsaved visit', () => {
    sessionStorage.setItem('pre-licensee-registration-form', JSON.stringify({
      sectorId: 'old-sector', subSectorId: 'old-sub-sector', categoryId: 'old-category',
    }));
    const { result } = renderHook(() => useRegistrationForm());
    expect(result.current.form.sectorId).toBe('');
    expect(result.current.form.subSectorId).toBe('');
    expect(result.current.form.categoryId).toBe('');
  });

  it('keeps selections in the current journey but does not restore them on a new visit', () => {
    const first = renderHook(() => useRegistrationForm());
    act(() => {
      first.result.current.setSectorId('sector');
      first.result.current.setSubSectorId('sub-sector');
      first.result.current.setField('categoryId', 'category');
    });
    expect(first.result.current.form.categoryId).toBe('category');
    expect(sessionStorage.getItem('pre-licensee-registration-form')).toBeNull();
    first.unmount();
    const next = renderHook(() => useRegistrationForm());
    expect([next.result.current.form.sectorId, next.result.current.form.subSectorId,
      next.result.current.form.categoryId]).toEqual(['', '', '']);
  });

  it('preserves selections explicitly hydrated from an existing registration', () => {
    const { result } = renderHook(() => useRegistrationForm({ updateMode: true }));
    act(() => result.current.hydrate({
      sectorId: 'saved-sector', subSectorId: 'saved-sub-sector', categoryId: 'saved-category',
    }));
    expect([result.current.form.sectorId, result.current.form.subSectorId,
      result.current.form.categoryId]).toEqual(['saved-sector', 'saved-sub-sector', 'saved-category']);
  });
});
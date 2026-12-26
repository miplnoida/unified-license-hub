import { renderHook, act } from '@testing-library/react';
import { describe, expect, it } from 'vitest';
import { forgetPrivateSearches, usePrivateSearch } from '@/hooks/usePrivateSearch';

describe('search words typed on a register', () => {
  it('stay out of the address, survive leaving the screen and are gone after sign-out', () => {
    const first = renderHook(() => usePrivateSearch('complaints'));
    act(() => first.result.current[1]('ann.lee@example.com'));
    expect(first.result.current[0]).toBe('ann.lee@example.com');
    expect(window.location.href).not.toContain('ann');
    first.unmount();
    expect(renderHook(() => usePrivateSearch('complaints')).result.current[0]).toBe('ann.lee@example.com');
    expect(renderHook(() => usePrivateSearch('fit-and-proper')).result.current[0]).toBe('');
    forgetPrivateSearches();
    expect(renderHook(() => usePrivateSearch('complaints')).result.current[0]).toBe('');
  });
});

import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { Entity360TabBoundary } from '@/components/entity-detail/Entity360TabBoundary';

let fail = true;
function Tab() {
  if (fail) throw new Error('missing detail');
  return <p>Tab content</p>;
}

describe('Entity 360 tab safety net', () => {
  it('keeps a failing tab contained and recovers on Retry', () => {
    const spy = vi.spyOn(console, 'error').mockImplementation(() => {});
    fail = true;
    render(
      <div>
        <button>Overview</button>
        <Entity360TabBoundary tab="reporting_currency"><Tab /></Entity360TabBoundary>
      </div>,
    );
    expect(screen.getByText('This section could not be displayed')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Overview' })).toBeInTheDocument();
    fail = false;
    fireEvent.click(screen.getByRole('button', { name: /Retry/ }));
    expect(screen.getByText('Tab content')).toBeInTheDocument();
    spy.mockRestore();
  });
});

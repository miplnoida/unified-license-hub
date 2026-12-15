import { afterEach, describe, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { createRef } from 'react';
import { PasswordInput } from '@/components/ui/password-input';

afterEach(cleanup);

describe('password visibility', () => {
  it('starts hidden and toggles only the chosen field without changing values or submitting', () => {
    const submit = vi.fn();
    const change = vi.fn();
    render(<form onSubmit={submit}>
      <label htmlFor="new">New Password</label>
      <PasswordInput id="new" defaultValue="A meaningful password!" onChange={change} />
      <label htmlFor="confirm">Confirm Password</label>
      <PasswordInput id="confirm" defaultValue="A meaningful password!" />
    </form>);
    const password = screen.getByLabelText('New Password');
    const confirmation = screen.getByLabelText('Confirm Password');
    expect(password).toHaveAttribute('type', 'password');
    password.focus();
    const toggle = screen.getAllByRole('button', { name: 'Show password' }).find(button => button.getAttribute('aria-controls') === 'new')!;
    fireEvent.mouseDown(toggle);
    fireEvent.click(toggle);
    expect(password).toHaveAttribute('type', 'text');
    expect(password).toHaveValue('A meaningful password!');
    expect(password).toHaveFocus();
    expect(confirmation).toHaveAttribute('type', 'password');
    expect(screen.getByRole('button', { name: 'Hide password' })).toHaveAttribute('aria-pressed', 'true');
    fireEvent.click(screen.getByRole('button', { name: 'Hide password' }));
    expect(password).toHaveAttribute('type', 'password');
    expect(change).not.toHaveBeenCalled();
    expect(submit).not.toHaveBeenCalled();
  });

  it('preserves the input ref, validation attributes and controlled edits', () => {
    const ref = createRef<HTMLInputElement>();
    const change = vi.fn();
    render(<><PasswordInput ref={ref} aria-label="New Password" value="original" onChange={change} aria-invalid="true" aria-describedby="error" className="border-destructive pl-10" /><p id="error">New Password is required.</p></>);
    const input = screen.getByLabelText('New Password');
    expect(ref.current).toBe(input);
    expect(input).toHaveAccessibleDescription('New Password is required.');
    expect(input).toHaveAttribute('aria-invalid', 'true');
    expect(input).toHaveClass('border-destructive', 'pl-10', 'pr-12');
    fireEvent.change(input, { target: { value: 'edited' } });
    expect(change).toHaveBeenCalledOnce();
  });

  it('disables visibility when the field is disabled', () => {
    render(<PasswordInput aria-label="Password" disabled />);
    const toggle = screen.getByRole('button', { name: 'Show password' });
    expect(toggle).toBeDisabled();
    fireEvent.click(toggle);
    expect(screen.getByLabelText('Password')).toHaveAttribute('type', 'password');
  });
});
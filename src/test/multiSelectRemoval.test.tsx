import { useState } from 'react';
import { render, screen, cleanup } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it } from 'vitest';
import { MultiSelect } from '@/components/ui/multi-select';

afterEach(cleanup);

function FeeTypes() {
  const [selected, setSelected] = useState(['application', 'licence']);
  return <form onSubmit={e => { e.preventDefault(); throw new Error('Removal must not submit'); }}>
    <MultiSelect
      options={[{ value: 'application', label: 'Application Fee' }, { value: 'licence', label: 'Licence Fee' }]}
      selected={selected}
      onChange={setSelected}
      placeholder="Select types..."
    />
  </form>;
}

describe('Fee Type selection removal', () => {
  it('removes only the clicked selection, leaves the dropdown closed, and permits clearing the last item', async () => {
    const user = userEvent.setup();
    render(<FeeTypes />);
    await user.click(screen.getByRole('button', { name: 'Remove Application Fee' }));
    expect(screen.queryByRole('button', { name: 'Remove Application Fee' })).not.toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Remove Licence Fee' })).toBeInTheDocument();
    expect(screen.getByRole('combobox')).toHaveAttribute('aria-expanded', 'false');
    await user.click(screen.getByRole('button', { name: 'Remove Licence Fee' }));
    expect(screen.getByText('Select types...')).toBeInTheDocument();
  });

  it.each(['{Enter}', ' '])('removes a selected fee with the %s key without opening the dropdown', async key => {
    const user = userEvent.setup();
    render(<FeeTypes />);
    screen.getByRole('button', { name: 'Remove Application Fee' }).focus();
    await user.keyboard(key);
    expect(screen.queryByRole('button', { name: 'Remove Application Fee' })).not.toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Remove Licence Fee' })).toBeInTheDocument();
    expect(screen.getByRole('combobox')).toHaveAttribute('aria-expanded', 'false');
  });
});
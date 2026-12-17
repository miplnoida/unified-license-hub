import { describe, it, expect } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { DataTableShell, type Column } from '@/components/shared/DataTableShell';

type Row = { id: string; full_name: string; email: string; app_role: string; roleNames: string[] };

const rows: Row[] = [
  { id: '1', full_name: 'Certification - Licensing Officer', email: 'licensing_officer@mishainfotech.com', app_role: 'licensing_officer', roleNames: ['Licensing Officer'] },
  { id: '2', full_name: 'Manjeet kumar', email: 'nandni786@yopmail.com', app_role: 'super_admin', roleNames: ['Executive Supervisor'] },
];

const columns: Column<Row>[] = [
  { key: 'full_name', label: 'Employee', sortAccessor: (r) => `${r.full_name} ${r.email}`, render: (r) => <span>{r.full_name}</span> },
  { key: 'app_role', label: 'Roles', sortAccessor: (r) => r.roleNames.join(', '), render: (r) => <span>{r.roleNames.join(', ')}</span> },
];

function search(term: string) {
  render(<MemoryRouter><DataTableShell columns={columns} data={rows} searchPlaceholder="Search by name, email or role..." /></MemoryRouter>);
  fireEvent.change(screen.getByPlaceholderText('Search by name, email or role...'), { target: { value: term } });
}

describe('employee list search', () => {
  it('finds an employee by full email address', () => {
    search('licensing_officer@mishainfotech.com');
    expect(screen.getByText('Certification - Licensing Officer')).toBeInTheDocument();
    expect(screen.queryByText('Manjeet kumar')).not.toBeInTheDocument();
  });
  it('finds an employee by first name', () => {
    search('manjeet');
    expect(screen.getByText('Manjeet kumar')).toBeInTheDocument();
    expect(screen.queryByText('Certification - Licensing Officer')).not.toBeInTheDocument();
  });
  it('finds an employee by displayed role name', () => {
    search('executive supervisor');
    expect(screen.getByText('Manjeet kumar')).toBeInTheDocument();
    expect(screen.queryByText('Certification - Licensing Officer')).not.toBeInTheDocument();
  });
});

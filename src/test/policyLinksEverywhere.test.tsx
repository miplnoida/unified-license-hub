import { describe, expect, it } from 'vitest';
import { render, screen } from '@testing-library/react';
import { RichLabel } from '@/components/shared/RichLabel';
import { policyLinksInLabel, withPolicyFooterLinks } from '@/lib/policyPages';

describe('published policy pages are linked wherever they are named', () => {
  it('links the Terms & Conditions named in a form label to the managed page', () => {
    expect(policyLinksInLabel('I agree to the Terms & Conditions')).toEqual([
      { text: 'Terms & Conditions', url: '/terms-and-conditions', newTab: true },
    ]);
    expect(policyLinksInLabel('I accept the terms and conditions')[0].url).toBe('/terms-and-conditions');
    expect(policyLinksInLabel('I accept the Terms of Service')[0].url).toBe('/terms-and-conditions');
  });

  it('links the Privacy Policy named in a form label to the managed page', () => {
    expect(policyLinksInLabel('I agree to the Privacy Policy')).toEqual([
      { text: 'Privacy Policy', url: '/privacy-policy', newTab: true },
    ]);
  });

  it('links both pages when one label names both', () => {
    const links = policyLinksInLabel('I accept the Privacy Policy and Terms & Conditions');
    expect(links.map((l) => l.url)).toEqual(['/privacy-policy', '/terms-and-conditions']);
  });

  it('leaves other labels alone', () => {
    expect(policyLinksInLabel('I agree to the Data Protection Notice')).toEqual([]);
    expect(policyLinksInLabel('Payment terms')).toEqual([]);
    expect(policyLinksInLabel(undefined)).toEqual([]);
  });

  it('renders the named page as a link inside the label', () => {
    const label = 'I agree to the Terms & Conditions';
    render(<RichLabel label={label} links={policyLinksInLabel(label)} />);
    expect(screen.getByRole('link', { name: /Terms & Conditions/ })).toHaveAttribute('href', '/terms-and-conditions');
  });

  it('footer always offers both managed pages, without duplicating configured ones', () => {
    expect(withPolicyFooterLinks([{ label: 'Privacy Policy', href: '#' }, { label: 'Contact', href: '/help' }])).toEqual([
      { label: 'Privacy Policy', href: '/privacy-policy' },
      { label: 'Contact', href: '/help' },
      { label: 'Terms & Conditions', href: '/terms-and-conditions' },
    ]);
    expect(withPolicyFooterLinks([])).toHaveLength(2);
    expect(
      withPolicyFooterLinks([{ label: 'Privacy Policy', href: '#' }, { label: 'Terms of Service', href: '#' }]),
    ).toHaveLength(2);
  });
});

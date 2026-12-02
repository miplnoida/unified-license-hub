import { describe, it, expect } from 'vitest';
import { deliveryEvidenceView } from '@/hooks/useCorrespondenceQueue';

// DEF-E3-46b: a received message must not be described as sent / delivery unconfirmed.
describe('deliveryEvidenceView', () => {
  it('describes a received message as received, with no delivery warning', () => {
    const v = deliveryEvidenceView({ direction: 'inbound', evidence_state: 'recorded', delivery_confirmed: false });
    expect(v.inbound).toBe(true);
    expect(v.label).toBe('Received');
    expect(v.timeLabel).toBe('Received');
    expect(v.showUnconfirmedNotice).toBe(false);
    expect(v.failed).toBe(false);
  });

  it('keeps the unconfirmed warning for a sent message without provider confirmation', () => {
    const v = deliveryEvidenceView({ direction: 'outbound', evidence_state: 'recorded', delivery_confirmed: false });
    expect(v.inbound).toBe(false);
    expect(v.timeLabel).toBe('Sent');
    expect(v.label).toBe('Recorded — delivery unconfirmed');
    expect(v.showUnconfirmedNotice).toBe(true);
  });

  it('treats an item without a direction as sent (behaviour before the routine change)', () => {
    const v = deliveryEvidenceView({ evidence_state: 'bounced' });
    expect(v.inbound).toBe(false);
    expect(v.failed).toBe(true);
    expect(v.showUnconfirmedNotice).toBe(false);
  });

  it('never presents a received message as failed or confirmed delivery', () => {
    const v = deliveryEvidenceView({ direction: 'inbound', evidence_state: 'failed', delivery_confirmed: true });
    expect(v.failed).toBe(false);
    expect(v.confirmed).toBe(false);
  });
});

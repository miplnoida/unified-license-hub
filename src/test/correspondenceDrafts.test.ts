import { describe, expect, it } from 'vitest';
import { ownDrafts, readableMessages } from '@/lib/correspondenceDrafts';

const sent = { id: 's', is_draft: false, author_id: 'officer' };
const officerDraft = { id: 'd1', is_draft: true, author_id: 'officer' };
const myDraft = { id: 'd2', is_draft: true, author_id: 'institution-user' };

describe('DEF-E4-31: unsent correspondence drafts stay with their author', () => {
  it("never lists another person's draft as one of the reader's drafts", () => {
    expect(ownDrafts([sent, officerDraft, myDraft], 'institution-user').map((m) => m.id)).toEqual(['d2']);
  });
  it('lists no drafts when the reader is unknown', () => {
    expect(ownDrafts([officerDraft, myDraft], null)).toEqual([]);
  });
  it("keeps sent messages and the reader's own drafts, and drops everyone else's drafts", () => {
    expect(readableMessages([sent, officerDraft, myDraft], 'institution-user').map((m) => m.id)).toEqual(['s', 'd2']);
    expect(readableMessages([sent, officerDraft], undefined).map((m) => m.id)).toEqual(['s']);
  });
});

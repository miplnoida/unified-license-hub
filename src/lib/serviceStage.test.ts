import { describe, it, expect } from 'vitest';
import { isPostLicenceRequestable, serviceStagePayload, serviceStageValue, serviceStageLabel } from './serviceStage';

describe('service stage', () => {
  it('only post-licence and renewal services can be requested by a licensed institution', () => {
    expect(isPostLicenceRequestable('post_license')).toBe(true);
    expect(isPostLicenceRequestable('Renewal')).toBe(true);
    expect(isPostLicenceRequestable(null)).toBe(false);
    expect(isPostLicenceRequestable('')).toBe(false);
    expect(isPostLicenceRequestable('pre_license')).toBe(false);
  });
  it('a new-licence service is saved with no stage', () => {
    expect(serviceStagePayload('none')).toBeNull();
    expect(serviceStagePayload('post_license')).toBe('post_license');
  });
  it('keeps a stored stage on edit', () => {
    expect(serviceStageValue('renewal')).toBe('renewal');
    expect(serviceStageValue(null)).toBe('none');
    expect(serviceStageLabel('post_license')).toBe('Post-licence request');
  });
});

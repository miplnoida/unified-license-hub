/**
 * Canonical User Manual & Demo Playbook registry (documentation only).
 *
 * Consumed by:
 *   - the in-app manual at /help/user-manual,
 *   - scripts/generate-user-manual.ts (portable markdown),
 *   - scripts/verify-user-manual.mjs (permanent coverage gate).
 */
export * from './types';
export * from './meta';
export * from './screenshotManifest';
export * from './helpLinks';
// Manual chapters are not part of the app bundle: they are served by the `user-manual`
// backend function, which returns staff-only chapters to staff only (see manualContent.ts).
export * from './manualContent';

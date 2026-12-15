# Context rules

- AuthProvider checks remote-session validity through `watchRemoteSession` (server `getUser`, visible polling and focus); only definite authentication errors clear the local session, and stale profile hydration cannot restore a revoked session — so other-device sign-out is detected without treating outages as logout.
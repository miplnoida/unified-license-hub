// Returns a stored file's bytes in the response itself, so every download passes through the
// calling function's own access check. No link that outlives a revoked permission is handed out.
type StorageReader = { storage: { from(bucket: string): { download(path: string): PromiseLike<{ data: Blob | null; error: unknown }> } } };
export async function fileResponse(admin: StorageReader, bucket: string, path: string, headers: Record<string, string>, filename: string): Promise<Response | null> {
  const { data, error } = await admin.storage.from(bucket).download(path);
  if (error || !data) return null;
  const safeName = filename.replace(/[^A-Za-z0-9._-]+/g, "_").slice(0, 150) || "file";
  return new Response(data, {
    status: 200,
    headers: {
      ...headers,
      "Content-Type": "application/octet-stream",
      "Content-Disposition": `attachment; filename="${safeName}"`,
      "Cache-Control": "no-store",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

/** Lifetime of the link still issued to screens that have not been republished yet. */
export const LEGACY_LINK_SECONDS = 30;

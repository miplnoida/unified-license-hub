// Wording of the tracking access code email. The code is the only variable part besides the reference.
function esc(v: string): string {
  return v.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

export function buildAccessCodeEmail(reference: string, code: string): { subject: string; text: string; html: string } {
  const subject = `Your tracking access code for complaint ${reference}`;
  const text = [
    `A tracking access code was requested for complaint ${reference}.`,
    "",
    `Access code: ${code}`,
    "",
    "Enter this code with your complaint reference on the Track your complaint page.",
    "Any earlier code keeps working until you use this one.",
    "If you did not ask for a code, you can ignore this message.",
  ].join("\n");
  const html = `<p>A tracking access code was requested for complaint <strong>${esc(reference)}</strong>.</p>`
    + `<p style="font-size:20px;font-family:monospace;letter-spacing:2px"><strong>${esc(code)}</strong></p>`
    + `<p>Enter this code with your complaint reference on the Track your complaint page. `
    + `Any earlier code keeps working until you use this one.</p>`
    + `<p>If you did not ask for a code, you can ignore this message.</p>`;
  return { subject, text, html };
}

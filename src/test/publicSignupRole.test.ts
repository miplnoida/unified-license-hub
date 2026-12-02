import { describe, expect, it } from "vitest";
import { publicSignupRole } from "@/lib/auth/publicSignupRole";

describe("public sign-up role", () => {
  it("keeps the two roles a visitor may register as", () => {
    expect(publicSignupRole("applicant")).toBe("applicant");
    expect(publicSignupRole("pre_licensee")).toBe("pre_licensee");
  });

  it("defaults to pre-licence registrant when nothing is asked for", () => {
    expect(publicSignupRole()).toBe("pre_licensee");
    expect(publicSignupRole(null)).toBe("pre_licensee");
    expect(publicSignupRole("")).toBe("pre_licensee");
  });

  it.each(["super_admin", "admin", "developer", "supervisor", "licensing_officer", "analyst", "legal_compliance", "licensee_primary", "licensee_secondary", "SUPER_ADMIN", " admin "])(
    "never passes on a staff or institution role (%s)",
    (role) => {
      expect(publicSignupRole(role)).toBe("pre_licensee");
    },
  );
});

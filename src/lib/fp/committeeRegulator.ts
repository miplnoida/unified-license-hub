// Which regulator a new Fit & Proper committee belongs to.
// The page header's working regulator is only a preference: it is used when it
// is one of the creator's authorised regulators, never otherwise.

export interface CommitteeRegulatorOption { id: string; name: string }

/** Default choice: the working regulator when authorised, else the only authorised one, else none. */
export function pickCommitteeRegulator(
  options: CommitteeRegulatorOption[],
  workingRegulatorId: string | null | undefined,
): string {
  if (workingRegulatorId && options.some((o) => o.id === workingRegulatorId)) return workingRegulatorId;
  if (options.length === 1) return options[0].id;
  return '';
}

/** Message shown instead of creating when no authorised regulator is chosen. */
export function committeeRegulatorProblem(
  options: CommitteeRegulatorOption[],
  chosenId: string,
): string | null {
  if (options.length === 0) return 'You are not authorised for any regulator, so a committee cannot be created.';
  if (!chosenId || !options.some((o) => o.id === chosenId)) return 'Choose the regulator this committee belongs to.';
  return null;
}

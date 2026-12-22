/** The governed migration command's two field-binding decisions. */
export function fieldConceptDecision(conceptId: string | null): 'CONCEPT_BOUND' | 'CONCEPT_CAPTURE_ONLY' {
  return conceptId ? 'CONCEPT_BOUND' : 'CONCEPT_CAPTURE_ONLY';
}
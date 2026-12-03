import type {
  AiDemoScenario, AiSurfaceDoc, DemoScript, Entity360SectionDoc, JourneyDoc,
  NarrativeSection, PersonaDoc, ProcessSection,
} from './types';

/**
 * Manual chapters as returned by the `user-manual` backend function. The server
 * decides the audience: an external account never receives staff-only entries,
 * so nothing staff-only is shipped in the app bundle.
 */
export interface ManualContent {
  internal: boolean;
  PERSONAS: PersonaDoc[];
  PROCESS_SECTIONS: ProcessSection[];
  NARRATIVE_SECTIONS: NarrativeSection[];
  JOURNEYS: JourneyDoc[];
  ENTITY_360_SECTIONS: Entity360SectionDoc[];
  E360_GROUP_DOCS: { key: string; label: string; whyRegulatorsUseIt: string; typicalQuestions: string[] }[];
  AI_SURFACES: AiSurfaceDoc[];
  AI_SURFACE_CENSUS: {
    governedSurfaces: number | string;
    activeSurfaces: number | string;
    advisoryClassification: string;
    authoritativeWritePath: string;
    recordedAt: string;
  };
  AUTOMATION_CLASSIFICATION: { kind: string; meaning: string; examples: string[] }[];
  AI_MUST_NOT_CLAIM: string[];
  AI_DEMO_SCENARIOS: AiDemoScenario[];
  DEMO_SCRIPTS: DemoScript[];
}

export const EMPTY_MANUAL_CONTENT: ManualContent = {
  internal: false,
  PERSONAS: [],
  PROCESS_SECTIONS: [],
  NARRATIVE_SECTIONS: [],
  JOURNEYS: [],
  ENTITY_360_SECTIONS: [],
  E360_GROUP_DOCS: [],
  AI_SURFACES: [],
  AI_SURFACE_CENSUS: {
    governedSurfaces: '-', activeSurfaces: '-', advisoryClassification: '-', authoritativeWritePath: '-', recordedAt: '-',
  },
  AUTOMATION_CLASSIFICATION: [],
  AI_MUST_NOT_CLAIM: [],
  AI_DEMO_SCENARIOS: [],
  DEMO_SCRIPTS: [],
};

interface StepSla {
  id: string;
  sla_hours: number | null;
}

interface StageSla {
  step_id: string | null;
  sla_hours: number | null;
  started_at: string;
}

/** Persisted stage durations win; never present a partial budget as a total. */
export function configuredWorkflowSla(steps: StepSla[], stages: StageSla[]) {
  const latest = new Map<string, StageSla>();
  for (const stage of stages) {
    if (!stage.step_id) continue;
    const previous = latest.get(stage.step_id);
    if (!previous || stage.started_at > previous.started_at) latest.set(stage.step_id, stage);
  }
  let hours = 0;
  for (const step of steps) {
    const duration = latest.get(step.id)?.sla_hours ?? step.sla_hours;
    if (duration == null || !Number.isFinite(duration) || duration <= 0) {
      return { hours: null, stepCount: steps.length, hasMissingSla: true };
    }
    hours += duration;
  }
  return { hours: steps.length ? hours : null, stepCount: steps.length, hasMissingSla: steps.length === 0 };
}
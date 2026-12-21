import { useEffect, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { useRegulator } from '@/contexts/RegulatorContext';
import {
  committeeRegulatorProblem, pickCommitteeRegulator, type CommitteeRegulatorOption,
} from '@/lib/fp/committeeRegulator';

/** Regulators the signed-in user may create a Fit & Proper committee for, and the chosen one. */
export function useFpCommitteeRegulator() {
  const { activeRegulatorId } = useRegulator();
  const [regulatorId, setRegulatorId] = useState('');

  const query = useQuery({
    queryKey: ['fp_my_regulators'],
    queryFn: async (): Promise<CommitteeRegulatorOption[]> => {
      const { data, error } = await (supabase.rpc as any)('fp_my_regulators');
      if (error) throw error;
      return (data ?? []) as CommitteeRegulatorOption[];
    },
  });
  const options = query.data ?? [];

  useEffect(() => {
    if (!query.data) return;
    setRegulatorId((cur) => (cur && query.data.some((o) => o.id === cur) ? cur : pickCommitteeRegulator(query.data, activeRegulatorId)));
  }, [query.data, activeRegulatorId]);

  return {
    options,
    regulatorId,
    setRegulatorId,
    isLoading: query.isLoading,
    isError: query.isError,
    problem: query.isLoading ? 'Loading your regulators…' : query.isError ? 'Your regulators could not be loaded.' : committeeRegulatorProblem(options, regulatorId),
  };
}

import { useCallback, useEffect, useMemo, useRef } from 'react';
import { toast } from 'sonner';
import { createAnswerAutosave, type AnswerTarget } from '@/lib/formAnswerAutosave';

type Answers = Record<string, any>;

/**
 * Keeps the answers typed into the open application form: written shortly after
 * typing stops, when the form is left and when the tab is closed. Answers that
 * are already stored (`storedAnswers`) are never written again.
 */
export function useFormAnswerAutosave(options: {
  applicationId: string | null | undefined;
  templateId: string | null | undefined;
  storedAnswers: Answers | undefined;
  write: (target: AnswerTarget, answers: Answers) => Promise<void>;
  /** The form was left with typed answers: keep them on screen for reopening. */
  onLeft?: (templateId: string, answers: Answers) => void;
}) {
  const { applicationId, templateId, storedAnswers } = options;
  const writeRef = useRef(options.write);
  writeRef.current = options.write;
  const onLeftRef = useRef(options.onLeft);
  onLeftRef.current = options.onLeft;
  const typedRef = useRef<Record<string, Answers>>({});
  const errorShownRef = useRef(false);

  const autosave = useMemo(() => createAnswerAutosave({
    save: (target, answers) => writeRef.current(target, answers),
    onError: (error) => {
      console.warn('[form auto-save] failed:', error);
      if (errorShownRef.current) return;
      errorShownRef.current = true;
      toast.error('Your latest answers could not be saved. Press Save Draft to try again.');
    },
  }), []);

  const typed = useCallback((answers: Answers, versionId: string | null) => {
    if (!applicationId || !templateId) return;
    typedRef.current[templateId] = answers;
    autosave.change({ applicationId, templateId, versionId }, answers);
  }, [applicationId, templateId, autosave]);

  useEffect(() => {
    if (!applicationId || !templateId) return;
    autosave.settled({ applicationId, templateId }, storedAnswers || {});
  }, [applicationId, templateId, storedAnswers, autosave]);

  useEffect(() => {
    if (!applicationId || !templateId) return;
    return () => {
      const answers = typedRef.current[templateId];
      delete typedRef.current[templateId];
      void autosave.flush();
      if (answers) onLeftRef.current?.(templateId, answers);
    };
  }, [applicationId, templateId, autosave]);

  useEffect(() => {
    const flushNow = () => { void autosave.flush(); };
    const onHidden = () => { if (document.visibilityState === 'hidden') flushNow(); };
    window.addEventListener('pagehide', flushNow);
    document.addEventListener('visibilitychange', onHidden);
    return () => {
      window.removeEventListener('pagehide', flushNow);
      document.removeEventListener('visibilitychange', onHidden);
    };
  }, [autosave]);

  /** Forget what is waiting (the page is saving the same answers itself). */
  const forget = useCallback(() => {
    if (templateId) delete typedRef.current[templateId];
    autosave.cancel();
  }, [templateId, autosave]);

  return { typed, forget };
}

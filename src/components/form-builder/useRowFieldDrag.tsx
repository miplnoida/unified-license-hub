import { useCallback, useEffect, useRef, useState } from 'react';
import type { ReactNode, PointerEvent as ReactPointerEvent, MouseEvent as ReactMouseEvent, RefObject } from 'react';
import { createPortal } from 'react-dom';
import { GripVertical } from 'lucide-react';
import type { FormSection } from '@/types/formBuilder';
import { moveFieldInSection, moveRowInSection } from '@/lib/formRowDnd';

export type DragSource =
  | { kind: 'row'; sectionId: string; rowId: string }
  | { kind: 'field'; sectionId: string; rowId: string; slot: number };

export type DropTarget =
  | { kind: 'row'; sectionId: string; index: number }
  | { kind: 'field'; sectionId: string; rowId: string; slot: number };

interface Session {
  source: DragSource;
  label: string;
  startX: number;
  startY: number;
  x: number;
  y: number;
  offsetX: number;
  offsetY: number;
  width: number;
  height: number;
  active: boolean;
  scroller: HTMLElement | null;
  raf: number;
  target: DropTarget | null;
}

interface ActiveDrag {
  source: DragSource;
  label: string;
  width: number;
  height: number;
}

const THRESHOLD = 5; // px of movement before a press on the grip becomes a drag
const EDGE = 56; // px from the panel edge where auto-scroll starts
const MAX_SPEED = 14; // px per frame at the very edge

const sameTarget = (a: DropTarget | null, b: DropTarget | null) =>
  a === b || (!!a && !!b && JSON.stringify(a) === JSON.stringify(b));

interface Options {
  sections: FormSection[];
  onSectionsChange: (sections: FormSection[]) => void;
  rootRef: RefObject<HTMLElement>;
}

/**
 * Pointer-driven drag and drop for rows and fields inside one section.
 * The layout is changed once, on drop; Escape, a lost pointer or a drop outside
 * the section leaves it exactly as it was.
 */
export function useRowFieldDrag({ sections, onSectionsChange, rootRef }: Options) {
  const [drag, setDrag] = useState<ActiveDrag | null>(null);
  const [target, setTarget] = useState<DropTarget | null>(null);
  const sessionRef = useRef<Session | null>(null);
  const overlayRef = useRef<HTMLDivElement | null>(null);
  /** True from grip press to release; lets the section's own drag stand down. */
  const pressedRef = useRef(false);
  const sectionsRef = useRef(sections);
  sectionsRef.current = sections;
  const changeRef = useRef(onSectionsChange);
  changeRef.current = onSectionsChange;
  const listenersRef = useRef<(() => void) | null>(null);

  const computeTarget = useCallback((s: Session): DropTarget | null => {
    const root = rootRef.current;
    if (!root) return null;
    const sectionEl = Array.from(root.querySelectorAll<HTMLElement>('[data-dnd-section]'))
      .find((el) => el.dataset.dndSection === s.source.sectionId);
    if (!sectionEl) return null;
    const box = sectionEl.getBoundingClientRect();
    if (s.x < box.left || s.x > box.right || s.y < box.top || s.y > box.bottom) return null;

    if (s.source.kind === 'row') {
      const rowEls = Array.from(sectionEl.querySelectorAll<HTMLElement>('[data-dnd-row]'));
      const from = rowEls.findIndex((el) => el.dataset.dndRow === s.source.rowId);
      let index = rowEls.length;
      for (let i = 0; i < rowEls.length; i++) {
        const r = rowEls[i].getBoundingClientRect();
        if (s.y < r.top + r.height / 2) { index = i; break; }
      }
      if (from < 0 || index === from || index === from + 1) return null;
      return { kind: 'row', sectionId: s.source.sectionId, index };
    }

    const hit = document.elementFromPoint(s.x, s.y)?.closest<HTMLElement>('[data-dnd-slot]');
    if (!hit || !sectionEl.contains(hit)) return null;
    const rowId = hit.dataset.dndSlotRow || '';
    const slot = Number(hit.dataset.dndSlot);
    if (!rowId || Number.isNaN(slot)) return null;
    if (rowId === s.source.rowId && slot === s.source.slot) return null;
    return { kind: 'field', sectionId: s.source.sectionId, rowId, slot };
  }, [rootRef]);

  const finish = useCallback((apply: boolean) => {
    const s = sessionRef.current;
    sessionRef.current = null;
    pressedRef.current = false;
    listenersRef.current?.();
    listenersRef.current = null;
    if (!s) return;
    cancelAnimationFrame(s.raf);
    if (!s.active) return;
    document.body.style.userSelect = '';
    document.body.style.cursor = '';
    // The click that follows a finished drag must not select or open anything.
    const swallow = (e: MouseEvent) => { e.stopPropagation(); e.preventDefault(); };
    window.addEventListener('click', swallow, true);
    window.setTimeout(() => window.removeEventListener('click', swallow, true), 0);

    const dest = apply ? computeTarget(s) : null;
    setDrag(null);
    setTarget(null);
    if (!dest) return;
    const current = sectionsRef.current;
    const next = current.map((section) => {
      if (section.id !== s.source.sectionId) return section;
      if (s.source.kind === 'row' && dest.kind === 'row') {
        return moveRowInSection(section, s.source.rowId, dest.index);
      }
      if (s.source.kind === 'field' && dest.kind === 'field') {
        return moveFieldInSection(
          section,
          { rowId: s.source.rowId, slot: s.source.slot },
          { rowId: dest.rowId, slot: dest.slot },
        );
      }
      return section;
    });
    if (next.some((sec, i) => sec !== current[i])) changeRef.current(next);
  }, [computeTarget]);

  const frame = useCallback(() => {
    const s = sessionRef.current;
    if (!s || !s.active) return;
    const sc = s.scroller;
    if (sc) {
      const isPage = sc === document.scrollingElement;
      const r = sc.getBoundingClientRect();
      const top = isPage ? 0 : Math.max(r.top, 0);
      const bottom = isPage ? window.innerHeight : Math.min(r.bottom, window.innerHeight);
      let delta = 0;
      if (s.y < top + EDGE) delta = -MAX_SPEED * Math.min(1, (top + EDGE - s.y) / EDGE);
      else if (s.y > bottom - EDGE) delta = MAX_SPEED * Math.min(1, (s.y - (bottom - EDGE)) / EDGE);
      if (delta) sc.scrollTop += delta;
    }
    if (overlayRef.current) {
      overlayRef.current.style.transform = `translate3d(${s.x - s.offsetX}px, ${s.y - s.offsetY}px, 0)`;
    }
    const next = computeTarget(s);
    if (!sameTarget(next, s.target)) {
      s.target = next;
      setTarget(next);
    }
    s.raf = requestAnimationFrame(frame);
  }, [computeTarget]);

  const start = useCallback((e: ReactPointerEvent<HTMLElement>, source: DragSource, label: string) => {
    if (e.pointerType === 'mouse' && e.button !== 0) return;
    if (sessionRef.current) return;
    const item = e.currentTarget.closest<HTMLElement>('[data-dnd-item]');
    if (!item) return;
    const rect = item.getBoundingClientRect();
    const root = rootRef.current;
    const scroller = (root?.closest<HTMLElement>('[data-radix-scroll-area-viewport]'))
      || (document.scrollingElement as HTMLElement | null);
    const isRow = source.kind === 'row';
    const height = isRow ? Math.min(rect.height, 40) : rect.height;
    sessionRef.current = {
      source, label,
      startX: e.clientX, startY: e.clientY, x: e.clientX, y: e.clientY,
      offsetX: e.clientX - rect.left,
      offsetY: Math.min(e.clientY - rect.top, height - 8),
      width: rect.width, height,
      active: false, scroller, raf: 0, target: null,
    };
    pressedRef.current = true;

    const onMove = (ev: PointerEvent) => {
      const s = sessionRef.current;
      if (!s) return;
      s.x = ev.clientX;
      s.y = ev.clientY;
      if (!s.active) {
        if (Math.hypot(s.x - s.startX, s.y - s.startY) < THRESHOLD) return;
        s.active = true;
        document.body.style.userSelect = 'none';
        document.body.style.cursor = 'grabbing';
        setDrag({ source: s.source, label: s.label, width: s.width, height: s.height });
        s.raf = requestAnimationFrame(frame);
      }
      ev.preventDefault();
    };
    const onUp = () => finish(true);
    const onCancel = () => finish(false);
    const onKey = (ev: KeyboardEvent) => {
      if (ev.key !== 'Escape' || !sessionRef.current?.active) return;
      ev.preventDefault();
      ev.stopPropagation();
      finish(false);
    };
    window.addEventListener('pointermove', onMove, { passive: false });
    window.addEventListener('pointerup', onUp);
    window.addEventListener('pointercancel', onCancel);
    window.addEventListener('blur', onCancel);
    window.addEventListener('keydown', onKey, true);
    listenersRef.current = () => {
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      window.removeEventListener('pointercancel', onCancel);
      window.removeEventListener('blur', onCancel);
      window.removeEventListener('keydown', onKey, true);
    };
  }, [finish, frame, rootRef]);

  useEffect(() => () => finish(false), [finish]);

  /** Props for a grip handle. A plain click passes through untouched. */
  const grip = useCallback((source: DragSource, label: string) => ({
    onPointerDown: (e: ReactPointerEvent<HTMLElement>) => start(e, source, label),
    // Stops text selection and the section's own drag from starting on the grip.
    onMouseDown: (e: ReactMouseEvent<HTMLElement>) => e.preventDefault(),
  }), [start]);

  const s = sessionRef.current;
  const overlay: ReactNode = drag && typeof document !== 'undefined'
    ? createPortal(
        <div
          ref={overlayRef}
          data-testid="builder-drag-overlay"
          className="flex items-center gap-2 rounded-lg border border-primary bg-background px-2 text-xs font-medium text-foreground shadow-lg"
          style={{
            position: 'fixed', left: 0, top: 0, zIndex: 80, pointerEvents: 'none',
            width: drag.width, height: drag.height, willChange: 'transform',
            transform: s ? `translate3d(${s.x - s.offsetX}px, ${s.y - s.offsetY}px, 0)` : undefined,
          }}
        >
          <GripVertical className="h-3.5 w-3.5 shrink-0 text-muted-foreground" />
          <span className="truncate">{drag.label}</span>
        </div>,
        document.body,
      )
    : null;

  return { drag, target, grip, overlay, pressedRef };
}
